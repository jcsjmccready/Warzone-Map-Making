require("Flight.Flight");
require("Flight.Path");

----------------------------------------------------------------------------------------------------------------------
-- Used for territory-sampling
----------------------------------------------------------------------------------------------------------------------

---Distance from (px, py) to the sub-segment a->b, clamped to the segment itself (not the infinite line).
---@param px number
---@param py number
---@param a FlightPoint
---@param b FlightPoint
---@return number
local function DistanceFromPointToSegment(px, py, a, b)
	local abx, aby = b.X - a.X, b.Y - a.Y;
	local abLengthSquared = abx * abx + aby * aby;

	local t = 0;
	if (abLengthSquared > 0) then
		local apx, apy = px - a.X, py - a.Y;
		t = math.max(0, math.min(1, (apx * abx + apy * aby) / abLengthSquared));
	end

	local closestX = a.X + t * abx;
	local closestY = a.Y + t * aby;
	local dx, dy = px - closestX, py - closestY;
	return math.sqrt(dx * dx + dy * dy);
end

---Returns the TerritoryIDs of every territory on the map whose centerpoint falls within maxDistanceFromLine of the
---connected point-chain points[1]->points[2]->...->points[n] (a "thick line" from a birds eye view - adjacency is
---not considered at all, only literal on-map distance to the nearest sub-segment).
---@param game GameServerHook | GameClientHook
---@param points FlightPoint[] # At least 2 points
---@param maxDistanceFromLine number
---@return TerritoryID[]
function Flight.GetTerritoriesNearPoints(game, points, maxDistanceFromLine)
	local covered = {};

	for territoryID, territoryDetails in pairs(game.Map.Territories) do
		local px, py = territoryDetails.MiddlePointX, territoryDetails.MiddlePointY;

		local isCovered = false;
		for i = 2, #points do
			if (DistanceFromPointToSegment(px, py, points[i - 1], points[i]) <= maxDistanceFromLine) then
				isCovered = true;
				break;
			end
		end

		if (isCovered) then
			table.insert(covered, territoryID);
		end
	end

	return covered;
end

---Returns the 1-based index into points of the earliest sub-segment that brings territoryID's centerpoint within
---maxDistanceFromLine of the connected point-chain, or nil if it never comes that close. Unlike
---Flight.GetTerritoriesNearPoints (which checks every territory against the whole chain), this checks one
---territory and reports where along the chain it was first reached - for truncating a path at that point.
---@param game GameServerHook | GameClientHook
---@param points FlightPoint[] # At least 2 points
---@param territoryID TerritoryID
---@param maxDistanceFromLine number
---@return integer | nil
function Flight.FindEarliestPointIndexNearTerritory(game, points, territoryID, maxDistanceFromLine)
	local territoryDetails = game.Map.Territories[territoryID];
	local px, py = territoryDetails.MiddlePointX, territoryDetails.MiddlePointY;

	for i = 2, #points do
		if (DistanceFromPointToSegment(px, py, points[i - 1], points[i]) <= maxDistanceFromLine) then
			return i;
		end
	end

	return nil;
end

---Returns the TerritoryID of whichever territory on the map has its centerpoint closest to (x, y).
---@param game GameServerHook | GameClientHook
---@param x number
---@param y number
---@return TerritoryID
function Flight.FindNearestTerritory(game, x, y)
	local nearestTerritoryID = nil;
	local nearestDistanceSquared = nil;

	for territoryID, territoryDetails in pairs(game.Map.Territories) do
		local dx, dy = territoryDetails.MiddlePointX - x, territoryDetails.MiddlePointY - y;
		local distanceSquared = dx * dx + dy * dy;

		if (nearestDistanceSquared == nil or distanceSquared < nearestDistanceSquared) then
			nearestTerritoryID = territoryID;
			nearestDistanceSquared = distanceSquared;
		end
	end

	return nearestTerritoryID;
end

---Samples the entire path in one call - the client-preview entry point (e.g. highlighting the whole flight while
---the player is still picking territories), as opposed to Flight.Advance's turn-by-turn stepping.
---@param game GameServerHook | GameClientHook
---@param path FlightPath
---@param maxDistanceFromLine number
---@return TerritoryID[]
function Flight.GetTerritoriesAlongPath(game, path, maxDistanceFromLine)
	local points = Flight.PointsBetween(path, 0, path.TotalLength);
	return Flight.GetTerritoriesNearPoints(game, points, maxDistanceFromLine);
end
