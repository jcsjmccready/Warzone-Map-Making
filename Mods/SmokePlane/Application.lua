require("Utilities");
require("Interface");
require("CommonUtils");
require("Flight.Flight");
require("Flight.Path");
require("Flight.Progress");
require("Flight.Territory");

SmokePlaneApplication = {};

local SMOKE_PLANE_SHADOW_STRUCTURE_NAME = "Smoke Plane Shadow";

---@class SmokePlaneActiveFlight # A Distance-based Steps Smoke Plane flight still in progress, carried over between turns
---@field Progress FlightProgress # Mutated turn over turn by Flight.Advance
---@field PlayerID PlayerID # The player who played the Smoke Plane card
---@field EndTerritoryID TerritoryID # The territory the player originally selected as the flight's destination, annotated on every step

---@class PendingFlakGunShot # One Flak Gun shot recorded this turn, checked against a flight's prospective movement before it's revealed
---@field ShooterPlayerID PlayerID
---@field TerritoryID TerritoryID
---@field AreaOfEffect integer
---@field IncludeFriendlyFire boolean

---@class SmokePlanePrivateGameData
---@field ActiveSmokePlaneFlights SmokePlaneActiveFlight[] | nil # Distance-based Steps flights still in progress, cleared per-flight once each one reaches its end
---@field PendingSmokePlaneConcealmentFogModIDs GUID[] | nil # FogMod IDs granted last turn, cleared once RemoveExpiredSmokePlaneConcealmentFogMods removes them
---@field PendingFlakGunShotsThisTurn PendingFlakGunShot[] | nil # Reset to empty at the start of every turn
---@field AdvanceActiveFlightsDeferredAction PhaseDeferredAction | nil # Set fresh every turn in Server_AdvanceTurn_Start; AdvanceActiveSmokePlaneFlights runs once it's due
---@field PendingSmokePlaneShadowTerritoryIDs TerritoryID[] | nil # Territories a Smoke Plane Shadow structure was placed on last turn, cleared once RemoveExpiredSmokePlaneShadows removes them

---Clears every pending Flak Gun shot from last turn. Must run before any flight is advanced or started this turn.
function SmokePlaneApplication.ResetPendingFlakGunShots()
	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	priv.PendingFlakGunShotsThisTurn = {};
	Mod.PrivateGameData = priv;
end

---Records a Flak Gun shot for this turn, checked against every flight's prospective movement before it's
---revealed - see FindSmokePlaneFlakGunHit.
---@param shooterPlayerID PlayerID
---@param territoryID TerritoryID
---@param areaOfEffect integer
---@param includeFriendlyFire boolean
function SmokePlaneApplication.RecordFlakGunShot(shooterPlayerID, territoryID, areaOfEffect, includeFriendlyFire)
	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	local shots = priv.PendingFlakGunShotsThisTurn or {};
	table.insert(shots, {
		ShooterPlayerID = shooterPlayerID,
		TerritoryID = territoryID,
		AreaOfEffect = areaOfEffect,
		IncludeFriendlyFire = includeFriendlyFire,
	});
	priv.PendingFlakGunShotsThisTurn = shots;
	Mod.PrivateGameData = priv;
end

local SMOKE_PLANE_HIT_SAMPLE_SPACING = 20; -- map units between checks of which territory the plane is over

---Earliest distance along points at which the plane flies over a pending Flak Gun shot's area of effect, and that
---shot, or nil, nil. Friendly shots are ignored unless recorded with IncludeFriendlyFire.
---@param game GameServerHook
---@param points Coordinate[]
---@param flightPlayerID PlayerID
---@return number | nil hitDistance
---@return PendingFlakGunShot | nil hitByShot
local function FindSmokePlaneFlakGunHit(game, points, flightPlayerID)
	local shots = (Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]]).PendingFlakGunShotsThisTurn or {};

	local crossings = nil;
	local earliestHitDistance = nil;
	local earliestHitShot = nil;
	for _, shot in ipairs(shots) do
		local isFriendly = not shot.IncludeFriendlyFire and ArePlayersFriendly(game, shot.ShooterPlayerID, flightPlayerID);
		if (not isFriendly) then
			local areaTerritoryIDs = {};
			for _, areaTerritoryID in ipairs(GetTerritoriesWithinDistance(game, shot.TerritoryID, shot.AreaOfEffect)) do
				areaTerritoryIDs[areaTerritoryID] = true;
			end

			if (crossings == nil) then
				crossings = Flight.GetTerritoryCrossings(game, points, SMOKE_PLANE_HIT_SAMPLE_SPACING);
			end

			local hitDistance = Flight.FindEarliestDistanceOverTerritories(crossings, areaTerritoryIDs);
			if (hitDistance ~= nil and (earliestHitDistance == nil or hitDistance < earliestHitDistance)) then
				earliestHitDistance = hitDistance;
				earliestHitShot = shot;
			end
		end
	end

	return earliestHitDistance, earliestHitShot;
end

---@param game GameServerHook
---@param coveredTerritories TerritoryID[]
---@param flightPlayerID PlayerID # Excluded from the concealment - the plane's own pilot still sees the territories it flies over
---@return FogMod
local function GrantSmokePlaneConcealmentForTurn(game, coveredTerritories, flightPlayerID)
	local concealedFromPlayerIDs = {};
	for playerID in pairs(game.Game.PlayingPlayers) do
		if (playerID ~= flightPlayerID) then table.insert(concealedFromPlayerIDs, playerID); end
	end

	local fogLevel = GetSmokePlaneStandingFogLevel(Mod.Settings.SmokePlaneFogLevel or DEFAULT_SMOKE_PLANE_FOG_LEVEL);
	local fogMod = WL.FogMod.Create("Smoke Plane concealment", fogLevel, 8000, coveredTerritories, concealedFromPlayerIDs);

	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	if (priv.PendingSmokePlaneConcealmentFogModIDs == nil) then priv.PendingSmokePlaneConcealmentFogModIDs = {}; end;
	table.insert(priv.PendingSmokePlaneConcealmentFogModIDs, fogMod.ID);
	Mod.PrivateGameData = priv;

	return fogMod;
end

---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
---@param flightPlayerID PlayerID
---@param coveredTerritories TerritoryID[]
local function PlaceSmokePlaneShadows(game, addNewOrder, flightPlayerID, coveredTerritories)
	local shadowChance = Mod.Settings.SmokePlaneShadowChance or 0.5;
	if (shadowChance <= 0) then return; end

	local structureID = WL.StructureType.Custom(SMOKE_PLANE_SHADOW_STRUCTURE_NAME);
	local standing = game.ServerGame.LatestTurnStanding;

	local territoryModifications = {};
	local placedTerritoryIDs = {};
	for _, territoryID in ipairs(coveredTerritories) do
		local territory = standing.Territories[territoryID];
		local alreadyHasShadow = territory.Structures ~= nil and (territory.Structures[structureID] or 0) > 0;
		if (not alreadyHasShadow and not ArePlayersFriendly(game, territory.OwnerPlayerID, flightPlayerID) and math.random() < shadowChance) then
			local territoryModification = WL.TerritoryModification.Create(territoryID);
			territoryModification.AddStructuresOpt = { [structureID] = 1 };
			table.insert(territoryModifications, territoryModification);
			table.insert(placedTerritoryIDs, territoryID);
		end
	end

	if (#territoryModifications == 0) then return; end

	local event = WL.GameOrderEvent.Create(WL.PlayerID.Neutral, "Smoke Plane Shadow sighted", {}, territoryModifications);
	addNewOrder(event);

	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	local pendingTerritoryIDs = priv.PendingSmokePlaneShadowTerritoryIDs or {};
	for _, territoryID in ipairs(placedTerritoryIDs) do table.insert(pendingTerritoryIDs, territoryID); end
	priv.PendingSmokePlaneShadowTerritoryIDs = pendingTerritoryIDs;
	Mod.PrivateGameData = priv;
end

local ORDER_PAYLOAD_MAX_CHARS = 1000;

---Evenly thins points down to at most maxCount entries, always keeping the first and last point.
---@param points Coordinate[]
---@param maxCount integer
---@return Coordinate[]
local function ThinSmokePlanePoints(points, maxCount)
	if (#points <= maxCount) then return points; end

	local thinned = {};
	for i = 1, maxCount do
		local sourceIndex = math.floor((i - 1) * (#points - 1) / (maxCount - 1)) + 1;
		table.insert(thinned, points[sourceIndex]);
	end
	return thinned;
end

---Thins points, if needed, so EncodeSmokePlanePoints's result fits within SMOKE_PLANE_PAYLOAD_MAX_CHARS. Re-checks
---after thinning since dropped points don't shrink the encoded length perfectly proportionally.
---@param points Coordinate[]
---@return Coordinate[] thinnedPoints
---@return string payload
local function FitSmokePlanePointsToPayloadLimit(points)
	local payload = EncodeSmokePlanePoints(points);
	while (#payload > ORDER_PAYLOAD_MAX_CHARS and #points > 2) do
		local targetCount = math.max(2, math.floor(#points * ORDER_PAYLOAD_MAX_CHARS / #payload) - 1);
		points = ThinSmokePlanePoints(points, targetCount);
		payload = EncodeSmokePlanePoints(points);
	end
	return points, payload;
end

---@param game GameServerHook
---@param flightPlayerID PlayerID
---@param extraViewerPlayerID PlayerID | nil
---@param message string
---@param points Coordinate[]
---@param annotations table<TerritoryID, TerritoryAnnotation>
---@param coveredTerritories TerritoryID[]
---@param addNewOrder fun(order: GameOrder)
local function RevealSmokePlaneMovement(game, flightPlayerID, extraViewerPlayerID, message, points, annotations, coveredTerritories, addNewOrder)
	local visualPoints, payload = FitSmokePlanePointsToPayloadLimit(points);
	local firstPoint = visualPoints[1];
	local lastPoint = visualPoints[#visualPoints];
	local spot = WL.RectangleVM.Create(firstPoint.X, firstPoint.Y, lastPoint.X, lastPoint.Y);

	local viewerPlayerIDs = { flightPlayerID };
	if (extraViewerPlayerID ~= nil and extraViewerPlayerID ~= flightPlayerID) then
		table.insert(viewerPlayerIDs, extraViewerPlayerID);
	end

	for _, viewerPlayerID in ipairs(viewerPlayerIDs) do
		local visualOrder = WL.GameOrderCustom.Create(viewerPlayerID, message, payload, nil, nil);
		visualOrder.Icon = "Plane";
		visualOrder.JumpToActionSpotOpt = spot;
		visualOrder.TerritoryAnnotationsOpt = annotations;
		addNewOrder(visualOrder);
	end

	local fogEvent = WL.GameOrderEvent.Create(flightPlayerID, "Smoke plane grants concealment", {}, {});
	fogEvent.Icon = "Plane";
	fogEvent.FogModsOpt = { GrantSmokePlaneConcealmentForTurn(game, coveredTerritories, flightPlayerID) };
	addNewOrder(fogEvent);

	PlaceSmokePlaneShadows(game, addNewOrder, flightPlayerID, coveredTerritories);
end

---@param game GameServerHook
---@param flight SmokePlaneActiveFlight
---@param inclusionGenerosity number
---@param addNewOrder fun(order: GameOrder)
---@param isFirstStep boolean|nil # If true, also annotates the flight's actual starting territory)
---@return boolean isDestroyed # True if a pending Flak Gun shot hit this step, in which case the flight must not continue
local function AdvanceSmokePlaneFlightStep(game, flight, inclusionGenerosity, addNewOrder, isFirstStep)
	local result = Flight.Advance(flight.Progress);
	local points = result.Points;

	local hitDistance, hitShot = FindSmokePlaneFlakGunHit(game, points, flight.PlayerID);
	local isDestroyed = hitShot ~= nil;
	if (isDestroyed) then
		---@cast hitDistance number
		points = Flight.TruncatePointsAtDistance(points, hitDistance);
	end

	local coveredTerritories = Flight.GetTerritoriesNearPoints(game, points, inclusionGenerosity);

	--label whichever territory is closest to this step's leading edge (as far as the plane has gotten this turn)
	--as the plane's current position
	local lastPoint = points[#points];
	local nearestTerritoryID = Flight.FindNearestTerritory(game, lastPoint.X, lastPoint.Y);

	local message = isDestroyed and "Smoke Plane Destroyed" or "Smoke Plane continues its flight";
	local annotations = {
		[nearestTerritoryID] = WL.TerritoryAnnotation.Create(isDestroyed and "Smoke Plane Destroyed" or "Smoke Plane", 8, GetColourIntegerFromHex(isDestroyed and BUTTON_COLOURS.Cordovan or BUTTON_COLOURS.DarkGray)),
	};
	if (isFirstStep) then
		local startPoint = Flight.PointAt(flight.Progress.Path, 0);
		local startTerritoryID = Flight.FindNearestTerritory(game, startPoint.X, startPoint.Y);
		--don't overwrite the current-location annotation if the first step's leading edge already lands on the start territory
		if (startTerritoryID ~= nearestTerritoryID) then
			annotations[startTerritoryID] = WL.TerritoryAnnotation.Create("Smoke Plane Start", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Charcoal));
		end
	end

	local extraViewerPlayerID = nil;
	if (isDestroyed) then
		---@cast hitShot PendingFlakGunShot
		extraViewerPlayerID = hitShot.ShooterPlayerID;
	end

	RevealSmokePlaneMovement(game, flight.PlayerID, extraViewerPlayerID, message, points, annotations, coveredTerritories, addNewOrder);
	return isDestroyed;
end

---Computes the per-step distance for a Steps flight, matching whichever step mode (Distance-based or
---Segment-based) is configured.
---@param path FlightPath
---@return number
local function ComputeSmokePlaneStepDistance(path)
	if (Mod.Settings.SmokePlaneStepModeSegment) then
		local flightSteps = Mod.Settings.SmokePlaneFlightSteps or 5;
		return path.TotalLength / flightSteps;
	end

	local maxDistancePerStep = Mod.Settings.SmokePlaneMaxDistancePerStep or 200;
	--always at least 2 steps, so the flight's start and end territories are never both revealed in a single step
	return Flight.ComputeStepDistance(path.TotalLength, maxDistancePerStep);
end

---@param game GameServerHook
---@param path FlightPath
---@param playerID PlayerID
---@param endTerritoryID TerritoryID # Annotated as "Smoke Plane End" each step - the flight's destination for a Line, or the loop's center for a Circle
---@param inclusionGenerosity number
---@param addNewOrder fun(order: GameOrder)
local function StartSmokePlaneStepsFlight(game, path, playerID, endTerritoryID, inclusionGenerosity, addNewOrder)
	local stepDistance = ComputeSmokePlaneStepDistance(path);

	---@type SmokePlaneActiveFlight
	local flight = {
		Progress = Flight.NewProgress(path, stepDistance),
		PlayerID = playerID,
		EndTerritoryID = endTerritoryID,
	};

	local isDestroyed = AdvanceSmokePlaneFlightStep(game, flight, inclusionGenerosity, addNewOrder, true);

	if (not isDestroyed and flight.Progress.DistanceCovered < flight.Progress.Path.TotalLength) then
		local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
		local activeFlights = priv.ActiveSmokePlaneFlights or {};
		table.insert(activeFlights, flight);
		priv.ActiveSmokePlaneFlights = activeFlights;
		Mod.PrivateGameData = priv;
	end
end

---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
---@param playerID PlayerID
---@param centerTerritoryID TerritoryID
---@param radius number
---@param direction number # +1 (Clockwise) or -1 (Anticlockwise)
---@param startPositionIndex integer # Index into SMOKE_PLANE_CIRCLE_START_POSITIONS
---@param message string # Shown in the order list for the resulting event
function SmokePlaneApplication.FlySmokePlaneCircle(game, addNewOrder, playerID, centerTerritoryID, radius, direction, startPositionIndex, message)
	local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
	local inclusionGenerosity = Mod.Settings.SmokePlaneInclusionGenerosity or 50;
	local maxRadius = maxFlightDistance / (2 * math.pi);
	radius = math.max(SMOKE_PLANE_MIN_CIRCLE_RADIUS, math.min(radius, maxRadius));
	if (SMOKE_PLANE_CIRCLE_START_POSITIONS[startPositionIndex] == nil) then startPositionIndex = 1; end

	local centerTd = game.Map.Territories[centerTerritoryID];
	local isSteps = Mod.Settings.SmokePlaneFlightStyleSteps;

	local path = Flight.NewLoopPath(centerTd.MiddlePointX, centerTd.MiddlePointY, radius, GetSmokePlaneCircleStartAngle(startPositionIndex), direction);

	if (Mod.Settings.SmokePlaneFlightStyleInstant) then
		local pathPoints = Flight.PointsBetween(path, 0, path.TotalLength);
		local hitDistance, hitShot = FindSmokePlaneFlakGunHit(game, pathPoints, playerID);
		local isDestroyed = hitShot ~= nil;
		if (isDestroyed) then
			---@cast hitDistance number
			pathPoints = Flight.TruncatePointsAtDistance(pathPoints, hitDistance);
		end

		local coveredTerritories = Flight.GetTerritoriesNearPoints(game, pathPoints, inclusionGenerosity);

		local annotations;
		if (isDestroyed) then
			local lastPoint = pathPoints[#pathPoints];
			local destroyedTerritoryID = Flight.FindNearestTerritory(game, lastPoint.X, lastPoint.Y);
			annotations = {
				[destroyedTerritoryID] = WL.TerritoryAnnotation.Create("Smoke Plane Destroyed", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Cordovan)),
			};
		else
			annotations = {
				[centerTerritoryID] = WL.TerritoryAnnotation.Create("Smoke Plane Circle", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Charcoal)),
			};
		end

		local extraViewerPlayerID = nil;
		if (isDestroyed) then
			---@cast hitShot PendingFlakGunShot
			extraViewerPlayerID = hitShot.ShooterPlayerID;
		end

		local revealMessage = isDestroyed and "Smoke Plane Destroyed" or message;
		RevealSmokePlaneMovement(game, playerID, extraViewerPlayerID, revealMessage, pathPoints, annotations, coveredTerritories, addNewOrder);
	elseif (isSteps) then
		StartSmokePlaneStepsFlight(game, path, playerID, centerTerritoryID, inclusionGenerosity, addNewOrder);
	end
end

---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
---@param playerID PlayerID
---@param territoryIDs TerritoryID[] # At least 2 territories, in travel order - exactly 2 for a Line flight
---@param message string # Shown in the order list for the resulting event
function SmokePlaneApplication.FlySmokePlanePath(game, addNewOrder, playerID, territoryIDs, message)
	local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
	local inclusionGenerosity = Mod.Settings.SmokePlaneInclusionGenerosity or 50;

	local waypoints = {};
	for _, territoryID in ipairs(territoryIDs) do
		local td = game.Map.Territories[territoryID];
		table.insert(waypoints, { X = td.MiddlePointX, Y = td.MiddlePointY });
	end

	local startTerritoryID = territoryIDs[1];
	local endTerritoryID = territoryIDs[#territoryIDs];
	local isSteps = Mod.Settings.SmokePlaneFlightStyleSteps;
	local path = Flight.Clamp(Flight.NewPolylinePath(waypoints), maxFlightDistance);

	if (Mod.Settings.SmokePlaneFlightStyleInstant) then
		local pathPoints = Flight.PointsBetween(path, 0, path.TotalLength);
		local hitDistance, hitShot = FindSmokePlaneFlakGunHit(game, pathPoints, playerID);
		local isDestroyed = hitShot ~= nil;
		if (isDestroyed) then
			---@cast hitDistance number
			pathPoints = Flight.TruncatePointsAtDistance(pathPoints, hitDistance);
		end

		local coveredTerritories = Flight.GetTerritoriesNearPoints(game, pathPoints, inclusionGenerosity);

		local annotations;
		if (isDestroyed) then
			local lastPoint = pathPoints[#pathPoints];
			local destroyedTerritoryID = Flight.FindNearestTerritory(game, lastPoint.X, lastPoint.Y);
			annotations = {
				[destroyedTerritoryID] = WL.TerritoryAnnotation.Create("Smoke Plane Destroyed", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Cordovan)),
			};
		else
			annotations = {
				[startTerritoryID] = WL.TerritoryAnnotation.Create("Smoke Plane Start", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Charcoal)),
				[endTerritoryID] = WL.TerritoryAnnotation.Create("Smoke Plane End", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Charcoal)),
			};
		end

		local extraViewerPlayerID = nil;
		if (isDestroyed) then
			---@cast hitShot PendingFlakGunShot
			extraViewerPlayerID = hitShot.ShooterPlayerID;
		end

		local revealMessage = isDestroyed and "Smoke Plane Destroyed" or message;
		RevealSmokePlaneMovement(game, playerID, extraViewerPlayerID, revealMessage, pathPoints, annotations, coveredTerritories, addNewOrder);
	elseif (isSteps) then
		StartSmokePlaneStepsFlight(game, path, playerID, endTerritoryID, inclusionGenerosity, addNewOrder);
	end
end

---Advances every Distance-based Steps Smoke Plane flight still in progress by one more step, concealing the
---next strip of territories for this turn. Flights that reach their end are dropped from the active list.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
function SmokePlaneApplication.AdvanceActiveSmokePlaneFlights(game, addNewOrder)
	local activeFlights = (Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]]).ActiveSmokePlaneFlights;
	if (activeFlights == nil or #activeFlights == 0) then return; end;

	local inclusionGenerosity = Mod.Settings.SmokePlaneInclusionGenerosity or 50;
	local remainingFlights = {};
	for _, flight in ipairs(activeFlights) do
		local isDestroyed = AdvanceSmokePlaneFlightStep(game, flight, inclusionGenerosity, addNewOrder);
		if (not isDestroyed and flight.Progress.DistanceCovered < flight.Progress.Path.TotalLength) then
			table.insert(remainingFlights, flight);
		end
	end

	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	priv.ActiveSmokePlaneFlights = (#remainingFlights > 0) and remainingFlights or nil;
	Mod.PrivateGameData = priv;
end

---Resets the deferred trigger for AdvanceActiveSmokePlaneFlights, due no earlier than the Spying Cards phase.
function SmokePlaneApplication.ResetAdvanceActiveFlightsDeferredAction()
	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	priv.AdvanceActiveFlightsDeferredAction = NewPhaseDeferredAction(WL.TurnPhase.SpyingCards);
	Mod.PrivateGameData = priv;
end

---Call from Server_AdvanceTurn_Order for every order. Runs AdvanceActiveSmokePlaneFlights once order's phase
---reaches or passes the deferred trigger's target phase.
---@param game GameServerHook
---@param order GameOrder
---@param addNewOrder fun(order: GameOrder)
function SmokePlaneApplication.RunDeferredAdvanceSmokePlaneFlightsIfDue(game, order, addNewOrder)
	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	local deferredAction = priv.AdvanceActiveFlightsDeferredAction;
	if (deferredAction == nil or not ShouldRunPhaseDeferredActionNow(deferredAction, order)) then return; end

	priv.AdvanceActiveFlightsDeferredAction = deferredAction;
	Mod.PrivateGameData = priv;
	SmokePlaneApplication.AdvanceActiveSmokePlaneFlights(game, addNewOrder);
end

---Call from Server_AdvanceTurn_End. Fallback for when no order this turn ever reached the deferred trigger's
---target phase.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
function SmokePlaneApplication.RunDeferredAdvanceSmokePlaneFlightsAtEndOfTurnIfDue(game, addNewOrder)
	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	local deferredAction = priv.AdvanceActiveFlightsDeferredAction;
	if (deferredAction == nil or not ShouldRunPhaseDeferredActionAtEndOfTurn(deferredAction)) then return; end

	priv.AdvanceActiveFlightsDeferredAction = deferredAction;
	Mod.PrivateGameData = priv;
	SmokePlaneApplication.AdvanceActiveSmokePlaneFlights(game, addNewOrder);
end

---@param addNewOrder fun(order: GameOrder)
function SmokePlaneApplication.RemoveExpiredSmokePlaneConcealmentFogMods(addNewOrder)
	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	local pendingIDs = priv.PendingSmokePlaneConcealmentFogModIDs;
	if (pendingIDs == nil or #pendingIDs == 0) then return; end;

	local event = WL.GameOrderEvent.Create(WL.PlayerID.Neutral, "Smoke Plane concealment expired", {}, {});
	event.RemoveFogModsOpt = pendingIDs;
	addNewOrder(event);

	priv.PendingSmokePlaneConcealmentFogModIDs = nil;
	Mod.PrivateGameData = priv;
end

---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
function SmokePlaneApplication.RemoveExpiredSmokePlaneShadows(game, addNewOrder)
	local priv = Mod.PrivateGameData --[[@as SmokePlanePrivateGameData]];
	local pendingTerritoryIDs = priv.PendingSmokePlaneShadowTerritoryIDs;
	if (pendingTerritoryIDs == nil or #pendingTerritoryIDs == 0) then return; end;

	local structureID = WL.StructureType.Custom(SMOKE_PLANE_SHADOW_STRUCTURE_NAME);
	local standing = game.ServerGame.LatestTurnStanding;

	local territoryModifications = {};
	for _, territoryID in ipairs(pendingTerritoryIDs) do
		local territory = standing.Territories[territoryID];
		if (territory ~= nil and territory.Structures ~= nil and (territory.Structures[structureID] or 0) > 0) then
			local territoryModification = WL.TerritoryModification.Create(territoryID);
			territoryModification.AddStructuresOpt = { [structureID] = -1 };
			table.insert(territoryModifications, territoryModification);
		end
	end

	if (#territoryModifications > 0) then
		local event = WL.GameOrderEvent.Create(WL.PlayerID.Neutral, "Smoke Plane Shadow faded", {}, territoryModifications);
		addNewOrder(event);
	end

	priv.PendingSmokePlaneShadowTerritoryIDs = nil;
	Mod.PrivateGameData = priv;
end
