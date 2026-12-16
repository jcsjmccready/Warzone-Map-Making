---@enum SmokePlaneAction
SmokePlaneActions = {
	FlySmokePlane = "FlySmokePlane",
	ShootAtSmokePlane = "ShootAtSmokePlane",
};

---Flies a Smoke Plane along the line between two territories, hiding the territories it passes near from enemies
---per the mod's configured flight style (Instant or Distance-based Steps).
---@class SmokePlaneFlySmokePlaneDto
---@field Action "FlySmokePlane"
---@field StartTerritoryID TerritoryID # Required. The territory the flight starts from.
---@field EndTerritoryID TerritoryID # Required. The territory the flight ends at.

---Records a shot at Smoke Planes within AreaOfEffect territories of TerritoryID (0 = TerritoryID only, 1 = also
---its adjacent territories, and so on). Checked against the whole of every flight's prospective movement the
---next time this mod is about to reveal one this turn - a hit replaces that reveal with a "Smoke Plane Destroyed"
---result instead (truncated to the hit point) and ends the flight.
---@class SmokePlaneShootAtSmokePlaneDto
---@field Action "ShootAtSmokePlane"
---@field TerritoryID TerritoryID # Required. The territory being shot at.
---@field AreaOfEffect integer | nil # Optional. Defaults to 0. How many territories out from TerritoryID also count as a hit (0 = TerritoryID only).
---@field IncludeFriendlyFire boolean | nil # Optional. Defaults to false (a flight owned by the shooter, or a teammate, is never hit); true also hits those flights.
