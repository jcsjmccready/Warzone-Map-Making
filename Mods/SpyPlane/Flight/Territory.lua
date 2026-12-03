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

---@param a FlightPoint
---@param b FlightPoint
---@return number
local function GetSegmentLength(a, b)
	local dx, dy = b.X - a.X, b.Y - a.Y;
	return math.sqrt(dx * dx + dy * dy);
end

---Distance along the point-chain at which it first passes over one of territoryIDs (the territory whose centerpoint is
---nearest), sampled every sampleSpacing map units, or nil if it never does.
---@param game GameServerHook | GameClientHook
---@param points FlightPoint[] # At least 2 points
---@param territoryIDs table<TerritoryID, boolean>
---@param sampleSpacing number
---@return number | nil
function Flight.FindEarliestDistanceOverTerritories(game, points, territoryIDs, sampleSpacing)
	local travelled = 0;
	for i = 2, #points do
		local a, b = points[i - 1], points[i];
		local segmentLength = GetSegmentLength(a, b);
		local sampleCount = math.max(1, math.ceil(segmentLength / sampleSpacing));
		for sample = 0, sampleCount do
			local t = sample / sampleCount;
			local x = a.X + t * (b.X - a.X);
			local y = a.Y + t * (b.Y - a.Y);
			if (territoryIDs[Flight.FindNearestTerritory(game, x, y)]) then
				return travelled + t * segmentLength;
			end
		end
		travelled = travelled + segmentLength;
	end

	return nil;
end

---The point-chain cut off at distance along it, ending on an interpolated point.
---@param points FlightPoint[] # At least 2 points
---@param distance number
---@return FlightPoint[] # At least 2 points
function Flight.TruncatePointsAtDistance(points, distance)
	local truncated = { points[1] };
	local travelled = 0;
	for i = 2, #points do
		local a, b = points[i - 1], points[i];
		local segmentLength = GetSegmentLength(a, b);
		if (travelled + segmentLength >= distance) then
			local t = (segmentLength > 0) and ((distance - travelled) / segmentLength) or 0;
			table.insert(truncated, { X = a.X + t * (b.X - a.X), Y = a.Y + t * (b.Y - a.Y) });
			return truncated;
		end
		table.insert(truncated, b);
		travelled = travelled + segmentLength;
	end
	return truncated;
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
