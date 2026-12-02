require("IO.ModAuth");
require("IO.ApiBase");
require("Interface");
require("Application");

----------------------------------------------------------------------------------------------------------------------
-- Spy Plane's public ModAuth API
--
-- To call any action below, send a ModAuth order such as the below:
--   IO.ModAuth.Send(IO.ModAuth.LOCAL_MOD_KEY for targetted mod, playerID, data, addNewOrder);
-- e.g. for SpyPlaneFlySpyPlaneDto: data = { Action = SpyPlaneActions.FlySpyPlane, StartTerritoryID = 4, EndTerritoryID = 9 }.
----------------------------------------------------------------------------------------------------------------------

SPY_PLANE_API_VERSION = 1;

SpyPlaneApi = IO.ApiBase.New();

---@param data SpyPlaneFlySpyPlaneDto
---@param order GameOrderCustom
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
local function HandleFlySpyPlane(data, order, game, addNewOrder)
	if (not SpyPlaneApi.ValidateFields(SpyPlaneActions.FlySpyPlane, data, order, addNewOrder, {
		{ Name = "StartTerritoryID", Type = "number", Required = true },
		{ Name = "EndTerritoryID", Type = "number", Required = true },
	})) then return; end;

	SpyPlaneApplication.FlySpyPlanePath(game, addNewOrder, order.PlayerID, { data.StartTerritoryID, data.EndTerritoryID }, "Flew a Spy Plane via another mod");
end
SpyPlaneApi.Register(SpyPlaneActions.FlySpyPlane, HandleFlySpyPlane);

---@param data SpyPlaneShootAtSpyPlaneDto
---@param order GameOrderCustom
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
local function HandleShootAtSpyPlane(data, order, game, addNewOrder)
	if (not SpyPlaneApi.ValidateFields(SpyPlaneActions.ShootAtSpyPlane, data, order, addNewOrder, {
		{ Name = "TerritoryID", Type = "number", Required = true },
		{ Name = "AreaOfEffect", Type = "number", Required = false },
		{ Name = "CheckEntireFlightPath", Type = "boolean", Required = false },
	})) then return; end;

	SpyPlaneApplication.RecordFlakGunShot(order.PlayerID, data.TerritoryID, data.AreaOfEffect or 0, data.CheckEntireFlightPath or false);
end
SpyPlaneApi.Register(SpyPlaneActions.ShootAtSpyPlane, HandleShootAtSpyPlane);
