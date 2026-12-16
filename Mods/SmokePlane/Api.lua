require("IO.ModAuth");
require("IO.ApiBase");
require("Interface");
require("Application");

----------------------------------------------------------------------------------------------------------------------
-- Smoke Plane's public ModAuth API
--
-- To call any action below, send a ModAuth order such as the below:
--   IO.ModAuth.Send(IO.ModAuth.LOCAL_MOD_KEY for targetted mod, playerID, data, addNewOrder);
-- e.g. for SmokePlaneFlySmokePlaneDto: data = { Action = SmokePlaneActions.FlySmokePlane, StartTerritoryID = 4, EndTerritoryID = 9 }.
----------------------------------------------------------------------------------------------------------------------

SMOKE_PLANE_API_VERSION = 1;

SmokePlaneApi = IO.ApiBase.New();

---@param data SmokePlaneFlySmokePlaneDto
---@param order GameOrderCustom
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
local function HandleFlySmokePlane(data, order, game, addNewOrder)
	if (not SmokePlaneApi.ValidateFields(SmokePlaneActions.FlySmokePlane, data, order, addNewOrder, {
		{ Name = "StartTerritoryID", Type = "number", Required = true },
		{ Name = "EndTerritoryID", Type = "number", Required = true },
	})) then return; end;

	SmokePlaneApplication.FlySmokePlanePath(game, addNewOrder, order.PlayerID, { data.StartTerritoryID, data.EndTerritoryID }, "Flew a Smoke Plane via another mod");
end
SmokePlaneApi.Register(SmokePlaneActions.FlySmokePlane, HandleFlySmokePlane);

---@param data SmokePlaneShootAtSmokePlaneDto
---@param order GameOrderCustom
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder)
local function HandleShootAtSmokePlane(data, order, game, addNewOrder)
	if (not SmokePlaneApi.ValidateFields(SmokePlaneActions.ShootAtSmokePlane, data, order, addNewOrder, {
		{ Name = "TerritoryID", Type = "number", Required = true },
		{ Name = "AreaOfEffect", Type = "number", Required = false },
		{ Name = "IncludeFriendlyFire", Type = "boolean", Required = false },
	})) then return; end;

	SmokePlaneApplication.RecordFlakGunShot(order.PlayerID, data.TerritoryID, data.AreaOfEffect or 0, data.IncludeFriendlyFire or false);
end
SmokePlaneApi.Register(SmokePlaneActions.ShootAtSmokePlane, HandleShootAtSmokePlane);
