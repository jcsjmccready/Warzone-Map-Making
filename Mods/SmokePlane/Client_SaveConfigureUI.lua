require("Utilities");

---Client_SaveConfigureUI hook
---@param alert fun(message: string) # Alert the player that something is wrong, for example, when a setting is not configured correctly. When invoked, cancels the player from saving and returning
---@param addCard fun(name: string, description: string, filename: string, piecesForWholeCard: integer, piecesPerTurn: integer, initialPieces: integer, cardWeight: number, duration: integer | nil, expireBehaviour: ActiveCardExpireBehaviorOptions): CardID # Creates a custom card. Can be invoked multiple times to create multiple cards. Every invokation will return the CardID of the just created card, make sure to save this in the settings of your mod
function Client_SaveConfigureUI(alert, addCard)
    Mod.Settings.Version = LATEST_SETTINGS_VERSION;

    Mod.Settings.SmokePlaneNumPieces = smokePlaneNumPieces.GetValue();
    Mod.Settings.SmokePlaneCardWeight = smokePlaneCardWeight.GetValue();
    Mod.Settings.SmokePlaneMinPieces = smokePlaneMinPieces.GetValue();
    Mod.Settings.SmokePlaneInitialPieces = smokePlaneInitialPieces.GetValue();

    if (Mod.Settings.SmokePlaneNumPieces < 1) then
        alert("Number of Smoke Plane card pieces cannot be less than 1");
        return;
    end
    if (Mod.Settings.SmokePlaneCardWeight < 0) then
        alert("Smoke Plane card weight cannot be less than 0");
        return;
    end
    if (Mod.Settings.SmokePlaneMinPieces < 0) then
        alert("Minimum Smoke Plane card pieces cannot be less than 0");
        return;
    end
    if (Mod.Settings.SmokePlaneInitialPieces < 0) then
        alert("Initial Smoke Plane card pieces cannot be less than 0");
        return;
    end

    Mod.Settings.SmokePlaneEnableLineFlight = smokePlaneEnableLineFlight.GetIsChecked();
    Mod.Settings.SmokePlaneEnableCircleFlight = smokePlaneEnableCircleFlight.GetIsChecked();

    --forced off - Path flight's checkbox is hidden in Client_PresentConfigureUI.lua until it's ready
    Mod.Settings.SmokePlaneEnablePathFlight = false;

    if (not Mod.Settings.SmokePlaneEnableLineFlight and not Mod.Settings.SmokePlaneEnableCircleFlight and not Mod.Settings.SmokePlaneEnablePathFlight) then
        alert("You must enable at least one flight type (Line, Circle, or Path) for the Smoke Plane card");
        return;
    end

    Mod.Settings.SmokePlaneFogLevel = smokePlaneFogLevelDropdown.GetKey();
    Mod.Settings.SmokePlaneShadowChance = smokePlaneShadowChance.GetValue();
    Mod.Settings.SmokePlaneInclusionGenerosity = smokePlaneInclusionGenerosity.GetValue();
    Mod.Settings.SmokePlaneMaxFlightDistance = smokePlaneMaxFlightDistance.GetValue();
    Mod.Settings.SmokePlaneFlightStyleInstant = smokePlaneFlightStyleInstant.GetIsChecked();
    Mod.Settings.SmokePlaneFlightStyleSteps = smokePlaneFlightStyleSteps.GetIsChecked();

    if (Mod.Settings.SmokePlaneShadowChance < 0 or Mod.Settings.SmokePlaneShadowChance > 1) then
        alert("Smoke Plane Shadow chance must be between 0 and 1");
        return;
    end
    if (Mod.Settings.SmokePlaneInclusionGenerosity < 25) then
        alert("Smoke Plane inclusion generosity cannot be less than 25");
        return;
    end
    if (Mod.Settings.SmokePlaneMaxFlightDistance < 200) then
        alert("Smoke Plane maximum flight distance cannot be less than 200");
        return;
    end

    Mod.Settings.SmokePlaneMinDistanceBetweenPoints = 0;
    if (Mod.Settings.SmokePlaneEnableLineFlight) then
        Mod.Settings.SmokePlaneMinDistanceBetweenPoints = smokePlaneMinDistanceBetweenPoints.GetValue();

        if (Mod.Settings.SmokePlaneMinDistanceBetweenPoints < 0) then
            alert("Smoke Plane minimum distance between points cannot be less than 0");
            return;
        end
    end

    Mod.Settings.SmokePlaneStepModeDistance = nil;
    Mod.Settings.SmokePlaneStepModeSegment = nil;
    Mod.Settings.SmokePlaneMaxDistancePerStep = nil;
    Mod.Settings.SmokePlaneFlightSteps = nil;
    if (Mod.Settings.SmokePlaneFlightStyleSteps) then
        Mod.Settings.SmokePlaneStepModeDistance = smokePlaneStepModeDistance.GetIsChecked();
        Mod.Settings.SmokePlaneStepModeSegment = smokePlaneStepModeSegment.GetIsChecked();

        if (Mod.Settings.SmokePlaneStepModeDistance) then
            Mod.Settings.SmokePlaneMaxDistancePerStep = smokePlaneMaxDistancePerStep.GetValue();

            if (Mod.Settings.SmokePlaneMaxDistancePerStep < 25) then
                alert("Smoke Plane maximum distance per turn cannot be less than 25");
                return;
            end
        elseif (Mod.Settings.SmokePlaneStepModeSegment) then
            Mod.Settings.SmokePlaneFlightSteps = smokePlaneFlightSteps.GetValue();

            if (Mod.Settings.SmokePlaneFlightSteps < 2) then
                alert("Smoke Plane flight segments cannot be less than 2");
                return;
            end
        end
    end

    local flightTypeClause;
    if (Mod.Settings.SmokePlaneEnableLineFlight and Mod.Settings.SmokePlaneEnableCircleFlight) then
        flightTypeClause = "between two territories, or in a circle around one,";
    elseif (Mod.Settings.SmokePlaneEnableCircleFlight) then
        flightTypeClause = "in a circle around a territory,";
    else
        flightTypeClause = "between two territories,";
    end

    local styleClause = "hiding territories beneath its path from enemies.";
    if (Mod.Settings.SmokePlaneFlightStyleSteps) then
        if (Mod.Settings.SmokePlaneStepModeDistance) then
            styleClause = "over multiple turns, hiding territories beneath its path from enemies.";
        elseif (Mod.Settings.SmokePlaneStepModeSegment) then
            styleClause = "over " .. Mod.Settings.SmokePlaneFlightSteps .. " turns, hiding territories beneath its path from enemies.";
        end
    end

    local smokePlaneDescription = "Send a smoke plane " .. flightTypeClause .. " " .. styleClause;

    local smokePlaneCardId = addCard(
        "Smoke Plane",
        smokePlaneDescription,
        "SmokePlaneCard.png",
        Mod.Settings.SmokePlaneNumPieces,
        Mod.Settings.SmokePlaneMinPieces,
        Mod.Settings.SmokePlaneInitialPieces,
        Mod.Settings.SmokePlaneCardWeight);

    Mod.Settings.SmokePlaneCardID = smokePlaneCardId;
end
