require("Utilities");
require("IO.ModAuth");
require("Interface");
require("Application");
require("Api");

---Server_AdvanceTurn_Start hook
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder) # Adds a game order, will be processed before any of the rest of the orders
function Server_AdvanceTurn_Start(game, addNewOrder)
	IO.ModAuth.Reset(); -- guarantees auth tokens are reset

	SpyPlaneApplication.ResetPendingFlakGunShots();
	SpyPlaneApplication.RemoveExpiredSpyPlaneVisionFogMods(addNewOrder);
	SpyPlaneApplication.RemoveExpiredSpyPlaneShadows(game, addNewOrder);
	SpyPlaneApplication.ResetAdvanceActiveFlightsDeferredAction();
end

---Server_AdvanceTurn_Order hook
---@param game GameServerHook
---@param order GameOrder
---@param result GameOrderResult
---@param skipThisOrder fun(modOrderControl: EnumModOrderControl) # Allows you to skip the current order
---@param addNewOrder fun(order: GameOrder) # Adds a game order, will be processed before any of the rest of the orders
function Server_AdvanceTurn_Order(game, order, result, skipThisOrder, addNewOrder)
	-- authenticated orders, whether self-sent or sent by another mod via IO.ModAuth.Send - see Api.lua
	if (SpyPlaneApi.HandleOrder(order, game, addNewOrder, skipThisOrder)) then
		return;
	end

	SpyPlaneApplication.RunDeferredAdvanceSpyPlaneFlightsIfDue(game, order, addNewOrder);

	if (order.proxyType == 'GameOrderPlayCardCustom' and startsWith(order.ModData, "FlySpyPlaneLine_")) then
		---@cast order GameOrderPlayCardCustom
		local ids = split(string.sub(order.ModData, string.len("FlySpyPlaneLine_") + 1), "_");
		local startTerritoryID = tonumber(ids[1]) or 0;
		local endTerritoryID = tonumber(ids[2]) or 0;
		SpyPlaneApplication.FlySpyPlanePath(game, addNewOrder, order.PlayerID, { startTerritoryID, endTerritoryID }, order.Description);
	end

	if (order.proxyType == 'GameOrderPlayCardCustom' and startsWith(order.ModData, "FlySpyPlaneCircle_")) then
		---@cast order GameOrderPlayCardCustom
		local ids = split(string.sub(order.ModData, string.len("FlySpyPlaneCircle_") + 1), "_");
		local centerTerritoryID = tonumber(ids[1]) or 0;
		local radius = tonumber(ids[2]) or 1;
		local direction = tonumber(ids[3]) or 1;
		local startPositionIndex = tonumber(ids[4]) or 1;
		SpyPlaneApplication.FlySpyPlaneCircle(game, addNewOrder, order.PlayerID, centerTerritoryID, radius, direction, startPositionIndex, order.Description);
	end

	if (order.proxyType == 'GameOrderPlayCardCustom' and startsWith(order.ModData, "FlySpyPlanePath_")) then
		---@cast order GameOrderPlayCardCustom
		local idStrings = split(string.sub(order.ModData, string.len("FlySpyPlanePath_") + 1), "_");
		local territoryIDs = {};
		for _, idString in ipairs(idStrings) do
			table.insert(territoryIDs, tonumber(idString) or 0);
		end
		SpyPlaneApplication.FlySpyPlanePath(game, addNewOrder, order.PlayerID, territoryIDs, order.Description);
	end
end

---Server_AdvanceTurn_End hook
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder) # Adds a game order, will be processed before any of the rest of the orders
function Server_AdvanceTurn_End(game, addNewOrder)
	SpyPlaneApplication.RunDeferredAdvanceSpyPlaneFlightsAtEndOfTurnIfDue(game, addNewOrder);
end
