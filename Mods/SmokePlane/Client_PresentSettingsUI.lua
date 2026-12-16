require("Utilities");

---Client_PresentSettingsUI hook
---@param rootParent RootParent
function Client_PresentSettingsUI(rootParent)
    UI.CreateVerticalLayoutGroup(rootParent);

    local smokePlaneCardVGroup = UI.CreateVerticalLayoutGroup(rootParent).SetFlexibleWidth(1);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Smoke Plane Card:").SetColor(SUBHEADING_COLOUR);

    local enabledFlightTypes = {};
    if (Mod.Settings.SmokePlaneEnableLineFlight ~= false) then table.insert(enabledFlightTypes, "Line"); end
    if (Mod.Settings.SmokePlaneEnableCircleFlight == true) then table.insert(enabledFlightTypes, "Circle"); end
    if (Mod.Settings.SmokePlaneEnablePathFlight == true) then table.insert(enabledFlightTypes, "Path"); end
    UI.CreateLabel(smokePlaneCardVGroup)
        .SetText("Smoke Plane sends a plane out that hides every territory it flies over from enemies for one turn. Enabled flight types: " .. table.concat(enabledFlightTypes, ", "));

    UI.CreateEmpty(smokePlaneCardVGroup).SetPreferredHeight(10);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Card Pieces:").SetColor(SUBHEADING_COLOUR);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Number of Pieces: " .. Mod.Settings.SmokePlaneNumPieces);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Card Weight: " .. Mod.Settings.SmokePlaneCardWeight);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Minimum Pieces: " .. Mod.Settings.SmokePlaneMinPieces);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Initial Pieces: " .. Mod.Settings.SmokePlaneInitialPieces);

    UI.CreateEmpty(smokePlaneCardVGroup).SetPreferredHeight(10);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Mod Behaviour:").SetColor(SUBHEADING_COLOUR);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Fog Level: " .. GetOptionText(SMOKE_PLANE_FOG_LEVEL_OPTIONS, Mod.Settings.SmokePlaneFogLevel or DEFAULT_SMOKE_PLANE_FOG_LEVEL));
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Smoke Plane Shadow Chance: " .. math.floor((Mod.Settings.SmokePlaneShadowChance or 0.5) * 100) .. "%");
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Territory Inclusion Generosity: " .. Mod.Settings.SmokePlaneInclusionGenerosity);
    UI.CreateLabel(smokePlaneCardVGroup).SetText("Maximum Flight Distance: " .. Mod.Settings.SmokePlaneMaxFlightDistance);
    if (Mod.Settings.SmokePlaneEnableLineFlight ~= false) then
        UI.CreateLabel(smokePlaneCardVGroup).SetText("Minimum Distance Between Points (Line): " .. (Mod.Settings.SmokePlaneMinDistanceBetweenPoints or 0));
    end

    if (Mod.Settings.SmokePlaneFlightStyleSteps) then
        if (Mod.Settings.SmokePlaneStepModeDistance) then
            UI.CreateLabel(smokePlaneCardVGroup).SetText("Flight Style: Multiple Turns (Distance-based, max " .. Mod.Settings.SmokePlaneMaxDistancePerStep .. " per turn)");
        else
            UI.CreateLabel(smokePlaneCardVGroup).SetText("Flight Style: Multiple Turns (" .. Mod.Settings.SmokePlaneFlightSteps .. " turns)");
        end
    else
        UI.CreateLabel(smokePlaneCardVGroup).SetText("Flight Style: Instant");
    end
end
