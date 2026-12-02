---@enum SpyPlaneAction
SpyPlaneActions = {
	FlySpyPlane = "FlySpyPlane",
	ShootAtSpyPlane = "ShootAtSpyPlane",
};

---Flies a Spy Plane along the line between two territories, granting vision of the territories it passes near
---per the mod's configured flight style (Instant or Distance-based Steps).
---@class SpyPlaneFlySpyPlaneDto
---@field Action "FlySpyPlane"
---@field StartTerritoryID TerritoryID # Required. The territory the flight starts from.
---@field EndTerritoryID TerritoryID # Required. The territory the flight ends at.

---Records a shot at Spy Planes within AreaOfEffect territories of TerritoryID (0 = TerritoryID only, 1 = also
---its adjacent territories, and so on). Checked against every flight's prospective movement the next time this
---mod is about to reveal one this turn - a hit replaces that reveal with a "Spy Plane Destroyed" result instead
---(truncated to the hit point for a path-mode hit) and ends the flight.
---@class SpyPlaneShootAtSpyPlaneDto
---@field Action "ShootAtSpyPlane"
---@field TerritoryID TerritoryID # Required. The territory being shot at.
---@field AreaOfEffect integer | nil # Optional. Defaults to 0. How many territories out from TerritoryID also count as a hit (0 = TerritoryID only).
---@field CheckEntireFlightPath boolean | nil # Optional. Defaults to false (only a flight's end point for its movement this turn counts as a hit); true checks every point along that movement instead.
