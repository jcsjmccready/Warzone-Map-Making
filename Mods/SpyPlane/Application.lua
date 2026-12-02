require("Utilities");
require("Interface");
require("CommonUtils");
require("Flight.Flight");
require("Flight.Path");
require("Flight.Progress");
require("Flight.Territory");

SpyPlaneApplication = {};

local SPY_PLANE_SHADOW_STRUCTURE_NAME = "Spy Plane Shadow";

---@class SpyPlaneActiveFlight # A Distance-based Steps Spy Plane flight still in progress, carried over between turns
---@field Progress FlightProgress # Mutated turn over turn by Flight.Advance
---@field PlayerID PlayerID # The player who played the Spy Plane card
---@field EndTerritoryID TerritoryID # The territory the player originally selected as the flight's destination, annotated on every step

---@class PendingFlakGunShot # One Flak Gun shot recorded this turn, checked against a flight's prospective movement before it's revealed
---@field ShooterPlayerID PlayerID
---@field TerritoryID TerritoryID
---@field AreaOfEffect integer
---@field IncludeFriendlyFire boolean

---@class SpyPlanePrivateGameData
---@field ActiveSpyPlaneFlights SpyPlaneActiveFlight[] | nil # Distance-based Steps flights still in progress, cleared per-flight once each one reaches its end
---@field PendingSpyPlaneVisionFogModIDs GUID[] | nil # FogMod IDs granted last turn, cleared once RemoveExpiredSpyPlaneVisionFogMods removes them
---@field PendingFlakGunShotsThisTurn PendingFlakGunShot[] | nil # Reset to empty at the start of every turn
---@field AdvanceActiveFlightsDeferredAction PhaseDeferredAction | nil # Set fresh every turn in Server_AdvanceTurn_Start; AdvanceActiveSpyPlaneFlights runs once it's due
---@field PendingSpyPlaneShadowTerritoryIDs TerritoryID[] | nil # Territories a Spy Plane Shadow structure was placed on last turn, cleared once RemoveExpiredSpyPlaneShadows removes them

---Clears every pending Flak Gun shot from last turn. Must run before any flight is advanced or started this turn.
function SpyPlaneApplication.ResetPendingFlakGunShots()
	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	priv.PendingFlakGunShotsThisTurn = {};
	Mod.PrivateGameData = priv;
end

---Records a Flak Gun shot for this turn, checked against every flight's prospective movement before it's
---revealed - see FindSpyPlaneFlakGunHit.
---@param shooterPlayerID PlayerID
---@param territoryID TerritoryID
---@param areaOfEffect integer
---@param includeFriendlyFire boolean
function SpyPlaneApplication.RecordFlakGunShot(shooterPlayerID, territoryID, areaOfEffect, includeFriendlyFire)
	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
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

---Checks points against every pending Flak Gun shot recorded this turn, using maxDistanceFromLine as how close a
---territory must come to points to count as hit (matching the generosity used elsewhere for territory coverage,
---so a shot can hit anywhere the flight's own vision would reach). Returns the earliest point index hit and the
---shot responsible, or nil, nil if nothing hit. A shot checks the whole point-chain and stops at whichever
---area-of-effect territory it reaches first. A shot never hits flightPlayerID's own flight (or a teammate's)
---unless it was recorded with IncludeFriendlyFire.
---@param game GameServerHook
---@param points FlightPoint[]
---@param maxDistanceFromLine number
---@param flightPlayerID PlayerID
---@return integer | nil hitPointIndex
---@return PendingFlakGunShot | nil hitByShot
local function FindSpyPlaneFlakGunHit(game, points, maxDistanceFromLine, flightPlayerID)
	local shots = (Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]]).PendingFlakGunShotsThisTurn or {};

	local earliestHitIndex = nil;
	local earliestHitShot = nil;
	for _, shot in ipairs(shots) do
		local isFriendly = not shot.IncludeFriendlyFire and ArePlayersFriendly(game, shot.ShooterPlayerID, flightPlayerID);
		if (not isFriendly) then
			local areaTerritoryIDs = GetTerritoriesWithinDistance(game, shot.TerritoryID, shot.AreaOfEffect);
			for _, areaTerritoryID in ipairs(areaTerritoryIDs) do
				local hitIndex = Flight.FindEarliestPointIndexNearTerritory(game, points, areaTerritoryID, maxDistanceFromLine);
				if (hitIndex ~= nil and (earliestHitIndex == nil or hitIndex < earliestHitIndex)) then
					earliestHitIndex = hitIndex;
					earliestHitShot = shot;
				end
			end
		end
	end

	return earliestHitIndex, earliestHitShot;
end

---Returns the prefix of points up to and including index hitIndex.
---@param points FlightPoint[]
---@param hitIndex integer
---@return FlightPoint[]
local function TruncatePointsAtHit(points, hitIndex)
	local truncated = {};
	for i = 1, hitIndex do table.insert(truncated, points[i]); end
	return truncated;
end

---Grants the given player Visible fog of the given territories for the remainder of this turn only, registering
---the FogMod so RemoveExpiredSpyPlaneVisionFogMods removes it again at the start of the player's next turn. Shared
---by Instant's single whole-flight reveal and each individual step of a Distance-based Steps flight.
---@param coveredTerritories TerritoryID[]
---@param playerID PlayerID
---@return FogMod
local function GrantSpyPlaneVisionForTurn(coveredTerritories, playerID)
	local fogMod = WL.FogMod.Create("Spy Plane vision", WL.StandingFogLevel.Visible, 9000, coveredTerritories, { playerID });

	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	if (priv.PendingSpyPlaneVisionFogModIDs == nil) then priv.PendingSpyPlaneVisionFogModIDs = {}; end;
	table.insert(priv.PendingSpyPlaneVisionFogModIDs, fogMod.ID);
	Mod.PrivateGameData = priv;

	return fogMod;
end

---Places a "Spy Plane Shadow" structure on every one of coveredTerritories not controlled by flightPlayerID or an
---ally of theirs (so an opponent's or Neutral territory) - skipping any that already have one this turn, so
---several flights (or several steps of the same flight) crossing the same territory never show more than one
---shadow. Each eligible territory independently has a SpyPlaneShadowChance chance of actually getting one. Tracks
---every territory it actually places on so RemoveExpiredSpyPlaneShadows can clear them cheaply at the start of
---the next turn, without scanning the whole map.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
---@param flightPlayerID PlayerID
---@param coveredTerritories TerritoryID[]
local function PlaceSpyPlaneShadows(game, addNewOrder, flightPlayerID, coveredTerritories)
	local shadowChance = Mod.Settings.SpyPlaneShadowChance or 0.5;
	if (shadowChance <= 0) then return; end

	local structureID = WL.StructureType.Custom(SPY_PLANE_SHADOW_STRUCTURE_NAME);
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

	local event = WL.GameOrderEvent.Create(WL.PlayerID.Neutral, "Spy Plane Shadow sighted", {}, territoryModifications);
	addNewOrder(event);

	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	local pendingTerritoryIDs = priv.PendingSpyPlaneShadowTerritoryIDs or {};
	for _, territoryID in ipairs(placedTerritoryIDs) do table.insert(pendingTerritoryIDs, territoryID); end
	priv.PendingSpyPlaneShadowTerritoryIDs = pendingTerritoryIDs;
	Mod.PrivateGameData = priv;
end

--the server enforces a hard length limit on GameOrderCustom.Payload (~1024 characters) - kept comfortably below
--that so the exact per-point character cost (which varies with coordinate magnitude) never risks tipping over
local SPY_PLANE_PAYLOAD_MAX_CHARS = 1000;

---Evenly thins points down to at most maxCount entries, always keeping the first and last point.
---@param points FlightPoint[]
---@param maxCount integer
---@return FlightPoint[]
local function ThinSpyPlanePoints(points, maxCount)
	if (#points <= maxCount) then return points; end

	local thinned = {};
	for i = 1, maxCount do
		local sourceIndex = math.floor((i - 1) * (#points - 1) / (maxCount - 1)) + 1;
		table.insert(thinned, points[sourceIndex]);
	end
	return thinned;
end

---Thins points, if needed, so EncodeSpyPlanePoints's result fits within SPY_PLANE_PAYLOAD_MAX_CHARS. Re-checks
---after thinning since dropped points don't shrink the encoded length perfectly proportionally.
---@param points FlightPoint[]
---@return FlightPoint[] thinnedPoints
---@return string payload
local function FitSpyPlanePointsToPayloadLimit(points)
	local payload = EncodeSpyPlanePoints(points);
	while (#payload > SPY_PLANE_PAYLOAD_MAX_CHARS and #points > 2) do
		local targetCount = math.max(2, math.floor(#points * SPY_PLANE_PAYLOAD_MAX_CHARS / #payload) - 1);
		points = ThinSpyPlanePoints(points, targetCount);
		payload = EncodeSpyPlanePoints(points);
	end
	return points, payload;
end

---Fires the orders behind a flight's movement this turn: a GameOrderCustom per viewer carrying the flight's
---exact points (Client_Visual decodes these straight from Payload and animates them verbatim - truncated at a
---hit or not, straight or curved, it doesn't matter), fired first so the plane is seen flying; then a
---GameOrderEvent owned by the flight's player carrying only the resulting fog change, fired last. GameOrderCustom
---has no VisibleToOpt, so an extra viewer (e.g. the shooter that destroyed it) needs its own copy of the order.
---Also places a Spy Plane Shadow structure (see PlaceSpyPlaneShadows) on every covered territory that isn't the
---flight owner's or an ally's.
---@param game GameServerHook
---@param flightPlayerID PlayerID
---@param extraViewerPlayerID PlayerID | nil
---@param message string
---@param points FlightPoint[]
---@param annotations table<TerritoryID, TerritoryAnnotation>
---@param coveredTerritories TerritoryID[]
---@param addNewOrder fun(order: GameOrder)
local function RevealSpyPlaneMovement(game, flightPlayerID, extraViewerPlayerID, message, points, annotations, coveredTerritories, addNewOrder)
	local visualPoints, payload = FitSpyPlanePointsToPayloadLimit(points);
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

	local fogEvent = WL.GameOrderEvent.Create(flightPlayerID, message, {}, {});
	fogEvent.FogModsOpt = { GrantSpyPlaneVisionForTurn(coveredTerritories, flightPlayerID) };
	addNewOrder(fogEvent);

	PlaceSpyPlaneShadows(game, addNewOrder, flightPlayerID, coveredTerritories);
end

---Grants vision of the next strip of territories along an in-progress Distance-based Steps flight (from wherever
---it left off, up to its Flight.ComputeStepDistance-sized step further along). Used both for a flight's first
---step (played as part of its own order) and every subsequent step (advanced automatically by
---SpyPlaneApplication.AdvanceActiveSpyPlaneFlights at the start of each of the flight's following turns).
---@param game GameServerHook
---@param flight SpyPlaneActiveFlight
---@param inclusionGenerosity number
---@param addNewOrder fun(order: GameOrder)
---@param isFirstStep boolean|nil # If true, also annotates the flight's actual starting territory (distinct from this step's current-location annotation, which is based on the step's midpoint and may not match the true start)
---@return boolean isDestroyed # True if a pending Flak Gun shot hit this step, in which case the flight must not continue
local function AdvanceSpyPlaneFlightStep(game, flight, inclusionGenerosity, addNewOrder, isFirstStep)
	local result = Flight.Advance(flight.Progress);
	local points = result.Points;

	local hitPointIndex, hitShot = FindSpyPlaneFlakGunHit(game, points, inclusionGenerosity, flight.PlayerID);
	local isDestroyed = hitShot ~= nil;
	if (isDestroyed) then
		---@cast hitPointIndex integer
		points = TruncatePointsAtHit(points, hitPointIndex);
	end

	local coveredTerritories = Flight.GetTerritoriesNearPoints(game, points, inclusionGenerosity);

	--label whichever territory is closest to this step's leading edge (as far as the plane has gotten this turn)
	--as the plane's current position
	local lastPoint = points[#points];
	local nearestTerritoryID = Flight.FindNearestTerritory(game, lastPoint.X, lastPoint.Y);

	local message = isDestroyed and "Spy Plane Destroyed" or "Spy Plane continues its flight";
	local annotations = {
		[nearestTerritoryID] = WL.TerritoryAnnotation.Create(isDestroyed and "Spy Plane Destroyed" or "Spy Plane", 8, GetColourIntegerFromHex(isDestroyed and BUTTON_COLOURS.Cordovan or BUTTON_COLOURS.DarkGray)),
	};
	if (isFirstStep) then
		local startPoint = Flight.PointAt(flight.Progress.Path, 0);
		local startTerritoryID = Flight.FindNearestTerritory(game, startPoint.X, startPoint.Y);
		--don't overwrite the current-location annotation if the first step's leading edge already lands on the start territory
		if (startTerritoryID ~= nearestTerritoryID) then
			annotations[startTerritoryID] = WL.TerritoryAnnotation.Create("Spy Plane Start", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Charcoal));
		end
	end

	local extraViewerPlayerID = nil;
	if (isDestroyed) then
		---@cast hitShot PendingFlakGunShot
		extraViewerPlayerID = hitShot.ShooterPlayerID;
	end

	RevealSpyPlaneMovement(game, flight.PlayerID, extraViewerPlayerID, message, points, annotations, coveredTerritories, addNewOrder);
	return isDestroyed;
end

---Computes the per-step distance for a Steps flight, matching whichever step mode (Distance-based or
---Segment-based) is configured.
---@param path FlightPath
---@return number
local function ComputeSpyPlaneStepDistance(path)
	if (Mod.Settings.SpyPlaneStepModeSegment) then
		local flightSteps = Mod.Settings.SpyPlaneFlightSteps or 5;
		return path.TotalLength / flightSteps;
	end

	local maxDistancePerStep = Mod.Settings.SpyPlaneMaxDistancePerStep or 200;
	--always at least 2 steps, so the flight's start and end territories are never both revealed in a single step
	return Flight.ComputeStepDistance(path.TotalLength, maxDistancePerStep);
end

---Kicks off a Steps flight along path: grants vision of the first step immediately (same as Instant does for the
---whole flight), then (if more than one step is needed) queues the rest to be advanced automatically on the
---player's following turns via SpyPlaneApplication.AdvanceActiveSpyPlaneFlights.
---@param game GameServerHook
---@param path FlightPath
---@param playerID PlayerID
---@param endTerritoryID TerritoryID # Annotated as "Spy Plane End" each step - the flight's destination for a Line, or the loop's center for a Circle
---@param inclusionGenerosity number
---@param addNewOrder fun(order: GameOrder)
local function StartSpyPlaneStepsFlight(game, path, playerID, endTerritoryID, inclusionGenerosity, addNewOrder)
	local stepDistance = ComputeSpyPlaneStepDistance(path);

	---@type SpyPlaneActiveFlight
	local flight = {
		Progress = Flight.NewProgress(path, stepDistance),
		PlayerID = playerID,
		EndTerritoryID = endTerritoryID,
	};

	local isDestroyed = AdvanceSpyPlaneFlightStep(game, flight, inclusionGenerosity, addNewOrder, true);

	if (not isDestroyed and flight.Progress.DistanceCovered < flight.Progress.Path.TotalLength) then
		local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
		local activeFlights = priv.ActiveSpyPlaneFlights or {};
		table.insert(activeFlights, flight);
		priv.ActiveSpyPlaneFlights = activeFlights;
		Mod.PrivateGameData = priv;
	end
end

---Flies a Spy Plane in a full loop of the given radius around centerTerritoryID, starting at the top of the loop -
---depending on the configured flight style, either grants the player vision of the whole loop for this turn
---(Instant), or kicks off a Steps flight the same way SpyPlaneApplication.FlySpyPlanePath does. radius is clamped to
---[1, Maximum Flight Distance / (2*pi)] - the player picks it client-side, but the server re-clamps rather than
---trusting the card's modData as-is, since Maximum Flight Distance is treated as the loop's largest allowed
---circumference.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
---@param playerID PlayerID
---@param centerTerritoryID TerritoryID
---@param radius number
---@param direction number # +1 (Clockwise) or -1 (Anticlockwise)
---@param message string # Shown in the order list for the resulting event
function SpyPlaneApplication.FlySpyPlaneCircle(game, addNewOrder, playerID, centerTerritoryID, radius, direction, message)
	local maxFlightDistance = Mod.Settings.SpyPlaneMaxFlightDistance or 300;
	local inclusionGenerosity = Mod.Settings.SpyPlaneInclusionGenerosity or 50;
	local maxRadius = maxFlightDistance / (2 * math.pi);
	radius = math.max(1, math.min(radius, maxRadius));

	local centerTd = game.Map.Territories[centerTerritoryID];
	local isSteps = Mod.Settings.SpyPlaneFlightStyleSteps;

	--always starts at the top of the loop (angle -pi/2, since map Y increases downward)
	local path = Flight.NewLoopPath(centerTd.MiddlePointX, centerTd.MiddlePointY, radius, -math.pi / 2, direction);

	if (Mod.Settings.SpyPlaneFlightStyleInstant) then
		local pathPoints = Flight.PointsBetween(path, 0, path.TotalLength);
		local hitPointIndex, hitShot = FindSpyPlaneFlakGunHit(game, pathPoints, inclusionGenerosity, playerID);
		local isDestroyed = hitShot ~= nil;
		if (isDestroyed) then
			---@cast hitPointIndex integer
			pathPoints = TruncatePointsAtHit(pathPoints, hitPointIndex);
		end

		local coveredTerritories = Flight.GetTerritoriesNearPoints(game, pathPoints, inclusionGenerosity);

		local annotations;
		if (isDestroyed) then
			local lastPoint = pathPoints[#pathPoints];
			local destroyedTerritoryID = Flight.FindNearestTerritory(game, lastPoint.X, lastPoint.Y);
			annotations = {
				[destroyedTerritoryID] = WL.TerritoryAnnotation.Create("Spy Plane Destroyed", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Cordovan)),
			};
		else
			annotations = {
				[centerTerritoryID] = WL.TerritoryAnnotation.Create("Spy Plane Circle", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Charcoal)),
			};
		end

		local extraViewerPlayerID = nil;
		if (isDestroyed) then
			---@cast hitShot PendingFlakGunShot
			extraViewerPlayerID = hitShot.ShooterPlayerID;
		end

		local revealMessage = isDestroyed and "Spy Plane Destroyed" or message;
		RevealSpyPlaneMovement(game, playerID, extraViewerPlayerID, revealMessage, pathPoints, annotations, coveredTerritories, addNewOrder);
	elseif (isSteps) then
		StartSpyPlaneStepsFlight(game, path, playerID, centerTerritoryID, inclusionGenerosity, addNewOrder);
	end
end

---Flies a Spy Plane along the multi-waypoint route through territoryIDs (in order) - a straight Line flight between
---two territories is just the 2-territory case of this. Depending on the configured flight style, either grants
---the player vision of the whole route for this turn (Instant), or kicks off a Steps flight.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
---@param playerID PlayerID
---@param territoryIDs TerritoryID[] # At least 2 territories, in travel order - exactly 2 for a Line flight
---@param message string # Shown in the order list for the resulting event
function SpyPlaneApplication.FlySpyPlanePath(game, addNewOrder, playerID, territoryIDs, message)
	local maxFlightDistance = Mod.Settings.SpyPlaneMaxFlightDistance or 300;
	local inclusionGenerosity = Mod.Settings.SpyPlaneInclusionGenerosity or 50;

	local waypoints = {};
	for _, territoryID in ipairs(territoryIDs) do
		local td = game.Map.Territories[territoryID];
		table.insert(waypoints, { X = td.MiddlePointX, Y = td.MiddlePointY });
	end

	local startTerritoryID = territoryIDs[1];
	local endTerritoryID = territoryIDs[#territoryIDs];
	local isSteps = Mod.Settings.SpyPlaneFlightStyleSteps;
	local path = Flight.Clamp(Flight.NewPolylinePath(waypoints), maxFlightDistance);

	if (Mod.Settings.SpyPlaneFlightStyleInstant) then
		local pathPoints = Flight.PointsBetween(path, 0, path.TotalLength);
		local hitPointIndex, hitShot = FindSpyPlaneFlakGunHit(game, pathPoints, inclusionGenerosity, playerID);
		local isDestroyed = hitShot ~= nil;
		if (isDestroyed) then
			---@cast hitPointIndex integer
			pathPoints = TruncatePointsAtHit(pathPoints, hitPointIndex);
		end

		local coveredTerritories = Flight.GetTerritoriesNearPoints(game, pathPoints, inclusionGenerosity);

		local annotations;
		if (isDestroyed) then
			local lastPoint = pathPoints[#pathPoints];
			local destroyedTerritoryID = Flight.FindNearestTerritory(game, lastPoint.X, lastPoint.Y);
			annotations = {
				[destroyedTerritoryID] = WL.TerritoryAnnotation.Create("Spy Plane Destroyed", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Cordovan)),
			};
		else
			annotations = {
				[startTerritoryID] = WL.TerritoryAnnotation.Create("Spy Plane Start", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Charcoal)),
				[endTerritoryID] = WL.TerritoryAnnotation.Create("Spy Plane End", 8, GetColourIntegerFromHex(BUTTON_COLOURS.Charcoal)),
			};
		end

		local extraViewerPlayerID = nil;
		if (isDestroyed) then
			---@cast hitShot PendingFlakGunShot
			extraViewerPlayerID = hitShot.ShooterPlayerID;
		end

		local revealMessage = isDestroyed and "Spy Plane Destroyed" or message;
		RevealSpyPlaneMovement(game, playerID, extraViewerPlayerID, revealMessage, pathPoints, annotations, coveredTerritories, addNewOrder);
	elseif (isSteps) then
		StartSpyPlaneStepsFlight(game, path, playerID, endTerritoryID, inclusionGenerosity, addNewOrder);
	end
end

---Advances every Distance-based Steps Spy Plane flight still in progress by one more step, granting vision of the
---next strip of territories for this turn. Flights that reach their end are dropped from the active list.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
function SpyPlaneApplication.AdvanceActiveSpyPlaneFlights(game, addNewOrder)
	local activeFlights = (Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]]).ActiveSpyPlaneFlights;
	if (activeFlights == nil or #activeFlights == 0) then return; end;

	local inclusionGenerosity = Mod.Settings.SpyPlaneInclusionGenerosity or 50;
	local remainingFlights = {};
	for _, flight in ipairs(activeFlights) do
		--AdvanceSpyPlaneFlightStep (via GrantSpyPlaneVisionForTurn) does its own read-modify-write of
		--Mod.PrivateGameData for PendingSpyPlaneVisionFogModIDs, so we must not hold a snapshot of it across this
		--loop - re-read fresh below instead of writing back a copy taken before the loop ran
		local isDestroyed = AdvanceSpyPlaneFlightStep(game, flight, inclusionGenerosity, addNewOrder);

		if (not isDestroyed and flight.Progress.DistanceCovered < flight.Progress.Path.TotalLength) then
			table.insert(remainingFlights, flight);
		end
	end

	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	priv.ActiveSpyPlaneFlights = (#remainingFlights > 0) and remainingFlights or nil;
	Mod.PrivateGameData = priv;
end

---Resets the deferred trigger for AdvanceActiveSpyPlaneFlights, due no earlier than the Spying Cards phase.
function SpyPlaneApplication.ResetAdvanceActiveFlightsDeferredAction()
	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	priv.AdvanceActiveFlightsDeferredAction = NewPhaseDeferredAction(WL.TurnPhase.SpyingCards);
	Mod.PrivateGameData = priv;
end

---Call from Server_AdvanceTurn_Order for every order. Runs AdvanceActiveSpyPlaneFlights once order's phase
---reaches or passes the deferred trigger's target phase.
---@param game GameServerHook
---@param order GameOrder
---@param addNewOrder fun(order: GameOrder)
function SpyPlaneApplication.RunDeferredAdvanceSpyPlaneFlightsIfDue(game, order, addNewOrder)
	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	local deferredAction = priv.AdvanceActiveFlightsDeferredAction;
	if (deferredAction == nil or not ShouldRunPhaseDeferredActionNow(deferredAction, order)) then return; end

	priv.AdvanceActiveFlightsDeferredAction = deferredAction;
	Mod.PrivateGameData = priv;
	SpyPlaneApplication.AdvanceActiveSpyPlaneFlights(game, addNewOrder);
end

---Call from Server_AdvanceTurn_End. Fallback for when no order this turn ever reached the deferred trigger's
---target phase.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
function SpyPlaneApplication.RunDeferredAdvanceSpyPlaneFlightsAtEndOfTurnIfDue(game, addNewOrder)
	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	local deferredAction = priv.AdvanceActiveFlightsDeferredAction;
	if (deferredAction == nil or not ShouldRunPhaseDeferredActionAtEndOfTurn(deferredAction)) then return; end

	priv.AdvanceActiveFlightsDeferredAction = deferredAction;
	Mod.PrivateGameData = priv;
	SpyPlaneApplication.AdvanceActiveSpyPlaneFlights(game, addNewOrder);
end

---Removes any Spy Plane vision FogMods granted last turn, so each turn's vision (whether from Instant or a single
---Distance-based Steps step) lasts exactly one turn - mirrors OrderNeutral's RemoveExpiredVisionFogMods.
---@param addNewOrder fun(order: GameOrder)
function SpyPlaneApplication.RemoveExpiredSpyPlaneVisionFogMods(addNewOrder)
	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	local pendingIDs = priv.PendingSpyPlaneVisionFogModIDs;
	if (pendingIDs == nil or #pendingIDs == 0) then return; end;

	local event = WL.GameOrderEvent.Create(WL.PlayerID.Neutral, "Spy Plane vision expired", {}, {});
	event.RemoveFogModsOpt = pendingIDs;
	addNewOrder(event);

	priv.PendingSpyPlaneVisionFogModIDs = nil;
	Mod.PrivateGameData = priv;
end

---Removes every Spy Plane Shadow structure placed last turn, so each one lasts exactly one turn. Only touches the
---territories PlaceSpyPlaneShadows actually recorded, rather than scanning the whole map.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
function SpyPlaneApplication.RemoveExpiredSpyPlaneShadows(game, addNewOrder)
	local priv = Mod.PrivateGameData --[[@as SpyPlanePrivateGameData]];
	local pendingTerritoryIDs = priv.PendingSpyPlaneShadowTerritoryIDs;
	if (pendingTerritoryIDs == nil or #pendingTerritoryIDs == 0) then return; end;

	local structureID = WL.StructureType.Custom(SPY_PLANE_SHADOW_STRUCTURE_NAME);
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
		local event = WL.GameOrderEvent.Create(WL.PlayerID.Neutral, "Spy Plane Shadow faded", {}, territoryModifications);
		addNewOrder(event);
	end

	priv.PendingSpyPlaneShadowTerritoryIDs = nil;
	Mod.PrivateGameData = priv;
end
