require("Utilities");

---Client_SaveConfigureUI hook
---@param alert fun(message: string) # Alert the player that something is wrong, for example, when a setting is not configured correctly. When invoked, cancels the player from saving and returning
---@param addCard fun(name: string, description: string, filename: string, piecesForWholeCard: integer, piecesPerTurn: integer, initialPieces: integer, cardWeight: number, duration: integer | nil, expireBehaviour: ActiveCardExpireBehaviorOptions): CardID # Creates a custom card. Can be invoked multiple times to create multiple cards. Every invokation will return the CardID of the just created card, make sure to save this in the settings of your mod
function Client_SaveConfigureUI(alert, addCard)
    Mod.Settings.Version = LATEST_SETTINGS_VERSION;

    Mod.Settings.SpyPlaneNumPieces = spyPlaneNumPieces.GetValue();
    Mod.Settings.SpyPlaneCardWeight = spyPlaneCardWeight.GetValue();
    Mod.Settings.SpyPlaneMinPieces = spyPlaneMinPieces.GetValue();
    Mod.Settings.SpyPlaneInitialPieces = spyPlaneInitialPieces.GetValue();

    if (Mod.Settings.SpyPlaneNumPieces < 1) then
        alert("Number of Spy Plane card pieces cannot be less than 1");
        return;
    end
    if (Mod.Settings.SpyPlaneCardWeight < 0) then
        alert("Spy Plane card weight cannot be less than 0");
        return;
    end
    if (Mod.Settings.SpyPlaneMinPieces < 0) then
        alert("Minimum Spy Plane card pieces cannot be less than 0");
        return;
    end
    if (Mod.Settings.SpyPlaneInitialPieces < 0) then
        alert("Initial Spy Plane card pieces cannot be less than 0");
        return;
    end

    Mod.Settings.SpyPlaneEnableLineFlight = spyPlaneEnableLineFlight.GetIsChecked();
    Mod.Settings.SpyPlaneEnableCircleFlight = spyPlaneEnableCircleFlight.GetIsChecked();

    --forced off - Path flight's checkbox is hidden in Client_PresentConfigureUI.lua until it's ready
    Mod.Settings.SpyPlaneEnablePathFlight = false;

    if (not Mod.Settings.SpyPlaneEnableLineFlight and not Mod.Settings.SpyPlaneEnableCircleFlight and not Mod.Settings.SpyPlaneEnablePathFlight) then
        alert("You must enable at least one flight type (Line, Circle, or Path) for the Spy Plane card");
        return;
    end

    Mod.Settings.SpyPlaneShadowChance = spyPlaneShadowChance.GetValue();
    Mod.Settings.SpyPlaneInclusionGenerosity = spyPlaneInclusionGenerosity.GetValue();
    Mod.Settings.SpyPlaneMaxFlightDistance = spyPlaneMaxFlightDistance.GetValue();
    Mod.Settings.SpyPlaneFlightStyleInstant = spyPlaneFlightStyleInstant.GetIsChecked();
    Mod.Settings.SpyPlaneFlightStyleSteps = spyPlaneFlightStyleSteps.GetIsChecked();

    if (Mod.Settings.SpyPlaneShadowChance < 0 or Mod.Settings.SpyPlaneShadowChance > 1) then
        alert("Spy Plane Shadow chance must be between 0 and 1");
        return;
    end
    if (Mod.Settings.SpyPlaneInclusionGenerosity < 25) then
        alert("Spy Plane inclusion generosity cannot be less than 25");
        return;
    end
    if (Mod.Settings.SpyPlaneMaxFlightDistance < 200) then
        alert("Spy Plane maximum flight distance cannot be less than 200");
        return;
    end

    Mod.Settings.SpyPlaneMinDistanceBetweenPoints = 0;
    if (Mod.Settings.SpyPlaneEnableLineFlight) then
        Mod.Settings.SpyPlaneMinDistanceBetweenPoints = spyPlaneMinDistanceBetweenPoints.GetValue();

        if (Mod.Settings.SpyPlaneMinDistanceBetweenPoints < 0) then
            alert("Spy Plane minimum distance between points cannot be less than 0");
            return;
        end
    end

    Mod.Settings.SpyPlaneStepModeDistance = nil;
    Mod.Settings.SpyPlaneStepModeSegment = nil;
    Mod.Settings.SpyPlaneMaxDistancePerStep = nil;
    Mod.Settings.SpyPlaneFlightSteps = nil;
    if (Mod.Settings.SpyPlaneFlightStyleSteps) then
        Mod.Settings.SpyPlaneStepModeDistance = spyPlaneStepModeDistance.GetIsChecked();
        Mod.Settings.SpyPlaneStepModeSegment = spyPlaneStepModeSegment.GetIsChecked();

        if (Mod.Settings.SpyPlaneStepModeDistance) then
            Mod.Settings.SpyPlaneMaxDistancePerStep = spyPlaneMaxDistancePerStep.GetValue();

            if (Mod.Settings.SpyPlaneMaxDistancePerStep < 25) then
                alert("Spy Plane maximum distance per turn cannot be less than 25");
                return;
            end
        elseif (Mod.Settings.SpyPlaneStepModeSegment) then
            Mod.Settings.SpyPlaneFlightSteps = spyPlaneFlightSteps.GetValue();

            if (Mod.Settings.SpyPlaneFlightSteps < 2) then
                alert("Spy Plane flight segments cannot be less than 2");
                return;
            end
        end
    end

    local flightTypeClause;
    if (Mod.Settings.SpyPlaneEnableLineFlight and Mod.Settings.SpyPlaneEnableCircleFlight) then
        flightTypeClause = "between two territories, or in a circle around one,";
    elseif (Mod.Settings.SpyPlaneEnableCircleFlight) then
        flightTypeClause = "in a circle around a territory,";
    else
        flightTypeClause = "between two territories,";
    end

    local styleClause = "revealing territories beneath its path.";
    if (Mod.Settings.SpyPlaneFlightStyleSteps) then
        if (Mod.Settings.SpyPlaneStepModeDistance) then
            styleClause = "over multiple turns, revealing territories beneath its path.";
        elseif (Mod.Settings.SpyPlaneStepModeSegment) then
            styleClause = "over " .. Mod.Settings.SpyPlaneFlightSteps .. " turns, revealing territories beneath its path.";
        end
    end

    local spyPlaneDescription = "Send a spy plane " .. flightTypeClause .. " " .. styleClause;

    local spyPlaneCardId = addCard(
        "Spy Plane",
        spyPlaneDescription,
        "SpyPlaneCard.png",
        Mod.Settings.SpyPlaneNumPieces,
        Mod.Settings.SpyPlaneMinPieces,
        Mod.Settings.SpyPlaneInitialPieces,
        Mod.Settings.SpyPlaneCardWeight);

    Mod.Settings.SpyPlaneCardID = spyPlaneCardId;
end
