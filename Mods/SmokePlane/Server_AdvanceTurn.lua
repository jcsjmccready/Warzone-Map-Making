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

	SmokePlaneApplication.ResetPendingFlakGunShots();
	SmokePlaneApplication.RemoveExpiredSmokePlaneConcealmentFogMods(addNewOrder);
	SmokePlaneApplication.RemoveExpiredSmokePlaneShadows(game, addNewOrder);
	SmokePlaneApplication.ResetAdvanceActiveFlightsDeferredAction();
end

---Server_AdvanceTurn_Order hook
---@param game GameServerHook
---@param order GameOrder
---@param result GameOrderResult
---@param skipThisOrder fun(modOrderControl: EnumModOrderControl) # Allows you to skip the current order
---@param addNewOrder fun(order: GameOrder) # Adds a game order, will be processed before any of the rest of the orders
function Server_AdvanceTurn_Order(game, order, result, skipThisOrder, addNewOrder)
	-- authenticated orders, whether self-sent or sent by another mod via IO.ModAuth.Send - see Api.lua
	if (SmokePlaneApi.HandleOrder(order, game, addNewOrder, skipThisOrder)) then
		return;
	end

	SmokePlaneApplication.RunDeferredAdvanceSmokePlaneFlightsIfDue(game, order, addNewOrder);

	if (order.proxyType == 'GameOrderPlayCardCustom' and startsWith(order.ModData, "FlySmokePlaneLine_")) then
		---@cast order GameOrderPlayCardCustom
		local ids = split(string.sub(order.ModData, string.len("FlySmokePlaneLine_") + 1), "_");
		local startTerritoryID = tonumber(ids[1]) or 0;
		local endTerritoryID = tonumber(ids[2]) or 0;
		SmokePlaneApplication.FlySmokePlanePath(game, addNewOrder, order.PlayerID, { startTerritoryID, endTerritoryID }, order.Description);
	end

	if (order.proxyType == 'GameOrderPlayCardCustom' and startsWith(order.ModData, "FlySmokePlaneCircle_")) then
		---@cast order GameOrderPlayCardCustom
		local ids = split(string.sub(order.ModData, string.len("FlySmokePlaneCircle_") + 1), "_");
		local centerTerritoryID = tonumber(ids[1]) or 0;
		local radius = tonumber(ids[2]) or 1;
		local direction = tonumber(ids[3]) or 1;
		local startPositionIndex = tonumber(ids[4]) or 1;
		SmokePlaneApplication.FlySmokePlaneCircle(game, addNewOrder, order.PlayerID, centerTerritoryID, radius, direction, startPositionIndex, order.Description);
	end

	if (order.proxyType == 'GameOrderPlayCardCustom' and startsWith(order.ModData, "FlySmokePlanePath_")) then
		---@cast order GameOrderPlayCardCustom
		local idStrings = split(string.sub(order.ModData, string.len("FlySmokePlanePath_") + 1), "_");
		local territoryIDs = {};
		for _, idString in ipairs(idStrings) do
			table.insert(territoryIDs, tonumber(idString) or 0);
		end
		SmokePlaneApplication.FlySmokePlanePath(game, addNewOrder, order.PlayerID, territoryIDs, order.Description);
	end
end

---Server_AdvanceTurn_End hook
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder) # Adds a game order, will be processed before any of the rest of the orders
function Server_AdvanceTurn_End(game, addNewOrder)
	SmokePlaneApplication.RunDeferredAdvanceSmokePlaneFlightsAtEndOfTurnIfDue(game, addNewOrder);
end
