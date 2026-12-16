---Client_CreateGame hook. Used to check the game settings before actually creating the game
---@param settings GameSettings # Read-only GameSettings object
---@param alert fun(message: string) # When invoked, it will show a pop-up for the client with the message. It will also abort the game creation
function Client_CreateGame(settings, alert)
    if (not Mod.Settings.SmokePlaneEnableLineFlight and not Mod.Settings.SmokePlaneEnableCircleFlight and not Mod.Settings.SmokePlaneEnablePathFlight) then
        alert("You must enable at least one flight type (Line/Circle) for the Smoke Plane card.");
    end
end
