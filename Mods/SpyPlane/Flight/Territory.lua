require("Flight.Flight");
require("Flight.Path");

----------------------------------------------------------------------------------------------------------------------
-- Used for territory-sampling
----------------------------------------------------------------------------------------------------------------------

---Distance from (px, py) to the sub-segment a->b, clamped to the segment itself (not the infinite line).
---@param px number
---@param py number
---@param a Coordinate
---@param b Coordinate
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

---@param a Coordinate
---@param b Coordinate
---@return number
local function GetSegmentLength(a, b)
	local dx, dy = b.X - a.X, b.Y - a.Y;
	return math.sqrt(dx * dx + dy * dy);
end

----------------------------------------------------------------------------------------------------------------------
-- Spatial grid of territory centerpoints, so lookups only check territories in nearby cells
----------------------------------------------------------------------------------------------------------------------

local TERRITORIES_PER_GRID_CELL = 4; -- average centerpoints per cell the grid is sized for
local MAX_GRID_CELL_SIZE = 50; -- territories are at least ~25x25, so a cell this size holds at most ~4 centerpoints

---@class FlightTerritoryGrid
---@field CellSize number
---@field MinX number
---@field MinY number
---@field Columns integer
---@field Rows integer
---@field Cells table<integer, TerritoryID[]> # Keyed by GetCellIndex; empty cells are nil
---@field Territories table<TerritoryID, TerritoryDetails> # The map's own territories

---@type FlightTerritoryGrid | nil
local cachedTerritoryGrid = nil;

---@param value integer
---@param min integer
---@param max integer
---@return integer
local function ClampInteger(value, min, max)
	return math.max(min, math.min(max, value));
end

---@param grid FlightTerritoryGrid
---@param x number
---@return integer # 1-based, unclamped
local function GetGridColumn(grid, x)
	return math.floor((x - grid.MinX) / grid.CellSize) + 1;
end

---@param grid FlightTerritoryGrid
---@param y number
---@return integer # 1-based, unclamped
local function GetGridRow(grid, y)
	return math.floor((y - grid.MinY) / grid.CellSize) + 1;
end

---@param grid FlightTerritoryGrid
---@param column integer # 1-based, within the grid
---@param row integer # 1-based, within the grid
---@return integer
local function GetCellIndex(grid, column, row)
	return (column - 1) * grid.Rows + row;
end

---@param map MapDetails
---@return FlightTerritoryGrid
local function BuildTerritoryGrid(map)
	local count = 0;
	local minX, minY = math.huge, math.huge;
	local maxX, maxY = -math.huge, -math.huge;
	for _, territoryDetails in pairs(map.Territories) do
		local x, y = territoryDetails.MiddlePointX, territoryDetails.MiddlePointY;
		count = count + 1;
		minX = math.min(minX, x);
		minY = math.min(minY, y);
		maxX = math.max(maxX, x);
		maxY = math.max(maxY, y);
	end

	local area = math.max(1, maxX - minX) * math.max(1, maxY - minY);
	local densityCellSize = math.sqrt(area * TERRITORIES_PER_GRID_CELL / math.max(1, count));
	local cellSize = math.max(1, math.min(MAX_GRID_CELL_SIZE, densityCellSize));

	---@type FlightTerritoryGrid
	local grid = {
		CellSize = cellSize,
		MinX = minX,
		MinY = minY,
		Columns = math.floor((maxX - minX) / cellSize) + 1,
		Rows = math.floor((maxY - minY) / cellSize) + 1,
		Cells = {},
		Territories = map.Territories,
	};

	for territoryID, territoryDetails in pairs(map.Territories) do
		local cellIndex = GetCellIndex(grid, GetGridColumn(grid, territoryDetails.MiddlePointX), GetGridRow(grid, territoryDetails.MiddlePointY));
		local cell = grid.Cells[cellIndex];
		if (cell == nil) then
			cell = {};
			grid.Cells[cellIndex] = cell;
		end
		table.insert(cell, territoryID);
	end

	return grid;
end

---@param game GameServerHook | GameClientHook
---@return FlightTerritoryGrid
local function GetTerritoryGrid(game)
	if (cachedTerritoryGrid == nil) then
		cachedTerritoryGrid = BuildTerritoryGrid(game.Map);
	end
	return cachedTerritoryGrid;
end

---The nearer of (nearestTerritoryID, nearestDistanceSquared) and the cell's closest territory to (x, y).
---@param grid FlightTerritoryGrid
---@param column integer
---@param row integer
---@param x number
---@param y number
---@param nearestTerritoryID TerritoryID | nil
---@param nearestDistanceSquared number | nil
---@return TerritoryID | nil
---@return number | nil
local function FindNearerTerritoryInCell(grid, column, row, x, y, nearestTerritoryID, nearestDistanceSquared)
	local cell = grid.Cells[GetCellIndex(grid, column, row)];
	if (cell == nil) then return nearestTerritoryID, nearestDistanceSquared; end

	for _, territoryID in ipairs(cell) do
		local territoryDetails = grid.Territories[territoryID];
		local dx, dy = territoryDetails.MiddlePointX - x, territoryDetails.MiddlePointY - y;
		local distanceSquared = dx * dx + dy * dy;
		if (nearestDistanceSquared == nil or distanceSquared < nearestDistanceSquared) then
			nearestTerritoryID = territoryID;
			nearestDistanceSquared = distanceSquared;
		end
	end
	return nearestTerritoryID, nearestDistanceSquared;
end

---Appends the territories in every not-yet-visited cell overlapping the box to territoryIDs.
---@param grid FlightTerritoryGrid
---@param minX number
---@param minY number
---@param maxX number
---@param maxY number
---@param visitedCells table<integer, boolean>
---@param territoryIDs TerritoryID[]
local function CollectTerritoriesInBox(grid, minX, minY, maxX, maxY, visitedCells, territoryIDs)
	local firstColumn = ClampInteger(GetGridColumn(grid, minX), 1, grid.Columns);
	local lastColumn = ClampInteger(GetGridColumn(grid, maxX), 1, grid.Columns);
	local firstRow = ClampInteger(GetGridRow(grid, minY), 1, grid.Rows);
	local lastRow = ClampInteger(GetGridRow(grid, maxY), 1, grid.Rows);

	for column = firstColumn, lastColumn do
		for row = firstRow, lastRow do
			local cellIndex = GetCellIndex(grid, column, row);
			if (not visitedCells[cellIndex]) then
				visitedCells[cellIndex] = true;
				local cell = grid.Cells[cellIndex];
				if (cell ~= nil) then
					for _, territoryID in ipairs(cell) do
						table.insert(territoryIDs, territoryID);
					end
				end
			end
		end
	end
end

---Returns the TerritoryIDs of every territory on the map whose centerpoint falls within maxDistanceFromLine of the
---connected point-chain points[1]->points[2]->...->points[n].
---@param game GameServerHook | GameClientHook
---@param points Coordinate[] # At least 2 points
---@param maxDistanceFromLine number
---@return TerritoryID[]
function Flight.GetTerritoriesNearPoints(game, points, maxDistanceFromLine)
	local grid = GetTerritoryGrid(game);

	--long segments are walked in cell-sized pieces so the cells checked hug the line instead of its whole bounding box
	local candidates = {};
	local visitedCells = {};
	for i = 2, #points do
		local a, b = points[i - 1], points[i];
		local pieceCount = math.max(1, math.ceil(GetSegmentLength(a, b) / grid.CellSize));
		for piece = 1, pieceCount do
			local t1 = (piece - 1) / pieceCount;
			local t2 = piece / pieceCount;
			local x1, y1 = a.X + t1 * (b.X - a.X), a.Y + t1 * (b.Y - a.Y);
			local x2, y2 = a.X + t2 * (b.X - a.X), a.Y + t2 * (b.Y - a.Y);
			CollectTerritoriesInBox(grid,
				math.min(x1, x2) - maxDistanceFromLine,
				math.min(y1, y2) - maxDistanceFromLine,
				math.max(x1, x2) + maxDistanceFromLine,
				math.max(y1, y2) + maxDistanceFromLine,
				visitedCells, candidates);
		end
	end

	local covered = {};
	for _, territoryID in ipairs(candidates) do
		local territoryDetails = grid.Territories[territoryID];
		for i = 2, #points do
			if (DistanceFromPointToSegment(territoryDetails.MiddlePointX, territoryDetails.MiddlePointY, points[i - 1], points[i]) <= maxDistanceFromLine) then
				table.insert(covered, territoryID);
				break;
			end
		end
	end

	return covered;
end

---@class TerritoryCrossing
---@field Distance number # Distance along the point-chain at which the territory is entered
---@field TerritoryID TerritoryID

---The territories the point-chain passes over (the territory whose centerpoint is nearest), in order, sampled every
---sampleSpacing map units.
---@param game GameServerHook | GameClientHook
---@param points Coordinate[] # At least 2 points
---@param sampleSpacing number
---@return TerritoryCrossing[]
function Flight.GetTerritoryCrossings(game, points, sampleSpacing)
	local crossings = {};
	local previousTerritoryID = nil;
	local travelled = 0;
	for i = 2, #points do
		local a, b = points[i - 1], points[i];
		local segmentLength = GetSegmentLength(a, b);
		local sampleCount = math.max(1, math.ceil(segmentLength / sampleSpacing));
		for sample = 0, sampleCount do
			local t = sample / sampleCount;
			local territoryID = Flight.FindNearestTerritory(game, a.X + t * (b.X - a.X), a.Y + t * (b.Y - a.Y));
			if (territoryID ~= previousTerritoryID) then
				table.insert(crossings, { Distance = travelled + t * segmentLength, TerritoryID = territoryID });
				previousTerritoryID = territoryID;
			end
		end
		travelled = travelled + segmentLength;
	end

	return crossings;
end

---Distance at which crossings first enters one of territoryIDs, or nil if it never does.
---@param crossings TerritoryCrossing[]
---@param territoryIDs table<TerritoryID, boolean>
---@return number | nil
function Flight.FindEarliestDistanceOverTerritories(crossings, territoryIDs)
	for _, crossing in ipairs(crossings) do
		if (territoryIDs[crossing.TerritoryID]) then
			return crossing.Distance;
		end
	end

	return nil;
end

---The point-chain cut off at distance along it, ending on an interpolated point.
---@param points Coordinate[] # At least 2 points
---@param distance number
---@return Coordinate[] # At least 2 points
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
	local grid = GetTerritoryGrid(game);
	local column = ClampInteger(GetGridColumn(grid, x), 1, grid.Columns);
	local row = ClampInteger(GetGridRow(grid, y), 1, grid.Rows);

	local nearestTerritoryID = nil;
	local nearestDistanceSquared = nil;

	--search outward ring by ring (only each ring's edge, within the grid) until no unsearched cell could hold anything closer
	for ring = 0, math.max(grid.Columns, grid.Rows) do
		local firstRow = math.max(1, row - ring);
		local lastRow = math.min(grid.Rows, row + ring);
		for ringColumn = math.max(1, column - ring), math.min(grid.Columns, column + ring) do
			if (math.abs(ringColumn - column) == ring) then
				for ringRow = firstRow, lastRow do
					nearestTerritoryID, nearestDistanceSquared = FindNearerTerritoryInCell(grid, ringColumn, ringRow, x, y, nearestTerritoryID, nearestDistanceSquared);
				end
			else
				if (row - ring >= 1) then
					nearestTerritoryID, nearestDistanceSquared = FindNearerTerritoryInCell(grid, ringColumn, row - ring, x, y, nearestTerritoryID, nearestDistanceSquared);
				end
				if (ring > 0 and row + ring <= grid.Rows) then
					nearestTerritoryID, nearestDistanceSquared = FindNearerTerritoryInCell(grid, ringColumn, row + ring, x, y, nearestTerritoryID, nearestDistanceSquared);
				end
			end
		end

		if (nearestDistanceSquared ~= nil) then
			local searchedLeft = grid.MinX + (column - ring - 1) * grid.CellSize;
			local searchedRight = grid.MinX + (column + ring) * grid.CellSize;
			local searchedTop = grid.MinY + (row - ring - 1) * grid.CellSize;
			local searchedBottom = grid.MinY + (row + ring) * grid.CellSize;
			local distanceToUnsearched = math.min(x - searchedLeft, searchedRight - x, y - searchedTop, searchedBottom - y);
			if (distanceToUnsearched >= 0 and nearestDistanceSquared <= distanceToUnsearched * distanceToUnsearched) then
				break;
			end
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
