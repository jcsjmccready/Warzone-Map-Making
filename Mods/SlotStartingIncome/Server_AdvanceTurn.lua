require("Utilities");

local APPLIED_MARKER_MESSAGE = "Slot Starting Income";

---Server_AdvanceTurn_Start hook. Continues applying the slot income/gold change for turns after
---turn 0 (handled by Server_StartGame), up to the configured Duration.
---@param game GameServerHook
---@param addNewOrder fun(order: GameOrder) # Adds a game order, will be processed before any of the rest of the orders
function Server_AdvanceTurn_Start(game, addNewOrder)
    local duration = Mod.Settings.Duration or MIN_DURATION;
    local turnNumber = game.Game.TurnNumber;
    if (turnNumber < 1 or turnNumber >= duration) then return; end

    local standing = game.ServerGame.LatestTurnStanding;

    for _, row in ipairs(Mod.Settings.Rows or {}) do
        local playerID = FindPlayerIDForSlot(game, standing, row.Slot);
        if (playerID ~= nil) then
            local event = WL.GameOrderEvent.Create(playerID, APPLIED_MARKER_MESSAGE, nil);
            if (game.Settings.CommerceGame) then
                event.AddResourceOpt = { [playerID] = { [WL.ResourceType.Gold] = row.Income } };
            else
                event.IncomeMods = { WL.IncomeMod.Create(playerID, row.Income, APPLIED_MARKER_MESSAGE, nil) };
            end
            addNewOrder(event);
        end
    end
end
