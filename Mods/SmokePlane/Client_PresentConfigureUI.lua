require("Utilities");

---Client_PresentConfigureUI hook
---@param rootParent RootParent
function Client_PresentConfigureUI(rootParent)
    Create_UI_Controls(rootParent);
end;

function Create_UI_Controls(rootParent)
    local mainModUI = UI.CreateVerticalLayoutGroup(rootParent).SetFlexibleWidth(1);
    Create_SmokePlaneCard_SubOptions_UI(mainModUI);
end

---Adds a square "?" button to parent that alerts tooltipText when clicked.
---@param parent UIObject
---@param tooltipText string
function CreateTooltipButton(parent, tooltipText)
    UI.CreateButton(parent)
        .SetText("?")
        .SetColor(BUTTON_COLOURS.Blue)
        .SetOnClick(function() UI.Alert(tooltipText); end)
        .SetPreferredWidth(30)
        .SetPreferredHeight(30)
        .SetFlexibleWidth(0);
end

function Create_SmokePlaneCard_SubOptions_UI(rootParent)
    local smokePlaneCardVHeading = UI.CreateVerticalLayoutGroup(rootParent);
    UI.CreateLabel(smokePlaneCardVHeading).SetText("Card Pieces:").SetColor(SUBHEADING_COLOUR);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Number of pieces to divide the card into').SetPreferredWidth(290);
    smokePlaneNumPieces = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(1)
        .SetSliderMaxValue(11)
        .SetValue(Mod.Settings.SmokePlaneNumPieces or 5);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Card weight (how common the card is)').SetPreferredWidth(290);
    smokePlaneCardWeight = UI.CreateNumberInputField(horz)
        .SetWholeNumbers(false)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(5)
        .SetValue(Mod.Settings.SmokePlaneCardWeight or 1.0);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Minimum pieces awarded per turn').SetPreferredWidth(290);
    smokePlaneMinPieces = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(5)
        .SetValue(Mod.Settings.SmokePlaneMinPieces or 1);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Pieces given to each player at the start').SetPreferredWidth(290);
    smokePlaneInitialPieces = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(5)
        .SetValue(Mod.Settings.SmokePlaneInitialPieces or 0);

    UI.CreateEmpty(smokePlaneCardVHeading).SetPreferredHeight(10);

    UI.CreateLabel(smokePlaneCardVHeading).SetText('Mod Behaviour:').SetColor(SUBHEADING_COLOUR);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);
    CreateTooltipButton(horz, "Light Fog hides units but still shows the territory's owner. Fog hides both.");
    UI.CreateLabel(horz).SetText('Fog level applied to concealed territories').SetPreferredWidth(260);
    smokePlaneFogLevelDropdown = CreateDropDown(horz, SMOKE_PLANE_FOG_LEVEL_OPTIONS, Mod.Settings.SmokePlaneFogLevel or DEFAULT_SMOKE_PLANE_FOG_LEVEL, nil);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);
    CreateTooltipButton(horz, "'Plane Shadow' Custom structures are placed on enemy territories to indicate they have been concealed by the smoke plane.\nThe shadow disappears after one turn.");

    UI.CreateLabel(horz).SetText('% chance smoke plane leaves a shadow').SetPreferredWidth(260);
    smokePlaneShadowChance = UI.CreateNumberInputField(horz)
        .SetWholeNumbers(false)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(1)
        .SetValue(Mod.Settings.SmokePlaneShadowChance or 0.5);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);

    CreateTooltipButton(horz, "Maps currently support dimensions up to 3500 x 2500");

    UI.CreateLabel(horz).SetText('Maximum flight distance').SetPreferredWidth(260);
    smokePlaneMaxFlightDistance = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(200)
        .SetSliderMaxValue(2000)
        .SetValue(Mod.Settings.SmokePlaneMaxFlightDistance or 300);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);

    CreateTooltipButton(horz, "In the same units as maximum flight distance.\nTerritories are included based on the distance from their centerpoint to the path of the plane.\nExperiment with how this number feels for your chosen map.");

    UI.CreateLabel(horz).SetText('Territory inclusion generosity').SetPreferredWidth(260);
    smokePlaneInclusionGenerosity = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(25)
        .SetSliderMaxValue(300)
        .SetValue(Mod.Settings.SmokePlaneInclusionGenerosity or 50);

    UI.CreateEmpty(smokePlaneCardVHeading).SetPreferredHeight(10);

    UI.CreateLabel(smokePlaneCardVHeading).SetText('Flight Styles:').SetColor(SUBHEADING_COLOUR);

    local lineFlightHorz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);
    CreateTooltipButton(lineFlightHorz, "Flies directly between two territories (A-B)");

    smokePlaneEnableLineFlight = UI.CreateCheckBox(lineFlightHorz)
        .SetText('Enable Line flight (')
        .SetIsChecked(Mod.Settings.SmokePlaneEnableLineFlight ~= false);
        
    UI.CreateImage(lineFlightHorz)
        .SetSprite('Line.png')
        .SetPreferredWidth(30)
        .SetPreferredHeight(30);

    UI.CreateLabel(lineFlightHorz)
        .SetText(')');

    local smokePlaneMinDistanceBetweenPointsHeading = UI.CreateVerticalLayoutGroup(smokePlaneCardVHeading);
    if (smokePlaneEnableLineFlight.GetIsChecked()) then
        Create_SmokePlaneMinDistanceBetweenPoints_UI(smokePlaneMinDistanceBetweenPointsHeading);
    end
    smokePlaneEnableLineFlight.SetOnValueChanged(function()
        UI.Destroy(smokePlaneMinDistanceBetweenPointsVHeading);
        if (smokePlaneEnableLineFlight.GetIsChecked()) then
            Create_SmokePlaneMinDistanceBetweenPoints_UI(smokePlaneMinDistanceBetweenPointsHeading);
        end
    end);

    local circleFlightHorz = UI.CreateHorizontalLayoutGroup(smokePlaneCardVHeading);
    CreateTooltipButton(circleFlightHorz, "Flies in a circle around a selected territory.\nThe maximum allowed radius is determined by the maximum flight distance");

    smokePlaneEnableCircleFlight = UI.CreateCheckBox(circleFlightHorz)
        .SetText('Enable Circle flight (')
        .SetIsChecked(Mod.Settings.SmokePlaneEnableCircleFlight or false);
        
    UI.CreateImage(circleFlightHorz)
        .SetSprite('Circle.png')
        .SetPreferredWidth(30)
        .SetPreferredHeight(30);
        
    UI.CreateLabel(circleFlightHorz)
        .SetText(')');

    -- smokePlaneEnablePathFlight = UI.CreateCheckBox(smokePlaneCardVHeading)
    --     .SetText('Enable Path flight')
    --     .SetIsChecked(Mod.Settings.SmokePlaneEnablePathFlight or false);

    -- UI.CreateLabel(smokePlaneCardVHeading)
    --     .SetText('Flies directly between multiple territories (A-B-C...)')
    --     .SetColor(BUTTON_COLOURS.DarkGray);

    UI.CreateEmpty(smokePlaneCardVHeading).SetPreferredHeight(10);
    
    UI.CreateLabel(smokePlaneCardVHeading)
        .SetText('Duration:')
        .SetColor(SUBHEADING_COLOUR);
    
    local flightStyleHeading = UI.CreateVerticalLayoutGroup(smokePlaneCardVHeading);
    local flightStyleGroup = UI.CreateRadioButtonGroup(flightStyleHeading);

    smokePlaneFlightStyleInstant = UI.CreateRadioButton(flightStyleHeading)
    .SetGroup(flightStyleGroup)
    .SetText('Instant - all territories are shown on the turn it is played')
    .SetIsChecked(Mod.Settings.SmokePlaneFlightStyleInstant or true);

    smokePlaneFlightStyleSteps = UI.CreateRadioButton(flightStyleHeading)
    .SetGroup(flightStyleGroup)
    .SetText('Multi-turn (dependent on distance)')
    .SetIsChecked(Mod.Settings.SmokePlaneFlightStyleSteps or false);

    local flightStyleSubOptionsHeading = UI.CreateVerticalLayoutGroup(smokePlaneCardVHeading);

    smokePlaneFlightStyleInstant.SetOnValueChanged(function()
        if (smokePlaneFlightStyleInstant.GetIsChecked()) then
            smokePlaneFlightStyleInstant.SetInteractable(false);
            UI.Destroy(smokePlaneFlightStepsVHeading);
        else
            smokePlaneFlightStyleInstant.SetInteractable(true);
        end
    end);

    smokePlaneFlightStyleSteps.SetOnValueChanged(function()
        if (smokePlaneFlightStyleSteps.GetIsChecked()) then
            smokePlaneFlightStyleSteps.SetInteractable(false);
            Create_SmokePlaneFlightSteps_SubOptions_UI(flightStyleSubOptionsHeading);
        else
            smokePlaneFlightStyleSteps.SetInteractable(true);
        end
    end);

    if (smokePlaneFlightStyleSteps.GetIsChecked()) then
        smokePlaneFlightStyleSteps.SetInteractable(false);
        Create_SmokePlaneFlightSteps_SubOptions_UI(flightStyleSubOptionsHeading);
    else
        smokePlaneFlightStyleInstant.SetInteractable(false);
    end
end

function Create_SmokePlaneMinDistanceBetweenPoints_UI(rootParent)
    smokePlaneMinDistanceBetweenPointsVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneMinDistanceBetweenPointsVHeading);
    UI.CreateLabel(horz).SetText('Minimum distance between source and target territories').SetPreferredWidth(290);
    smokePlaneMinDistanceBetweenPoints = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(1000)
        .SetValue(Mod.Settings.SmokePlaneMinDistanceBetweenPoints or 50);
end

function Create_SmokePlaneFlightSteps_SubOptions_UI(rootParent)
    smokePlaneFlightStepsVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local stepModeHeading = UI.CreateVerticalLayoutGroup(smokePlaneFlightStepsVHeading);
    UI.CreateLabel(stepModeHeading).SetText('Multi-turn limits:');
    local stepModeGroup = UI.CreateRadioButtonGroup(stepModeHeading);

    smokePlaneStepModeDistance = UI.CreateRadioButton(stepModeHeading)
    .SetGroup(stepModeGroup)
    .SetText('Plane flies a capped distance per turn.')
    .SetIsChecked(Mod.Settings.SmokePlaneStepModeSegment ~= true);

    smokePlaneStepModeSegment = UI.CreateRadioButton(stepModeHeading)
    .SetGroup(stepModeGroup)
    .SetText('Plane flies a fixed number of turns.')
    .SetIsChecked(Mod.Settings.SmokePlaneStepModeSegment or false);

    local stepModeSubOptionsHeading = UI.CreateVerticalLayoutGroup(smokePlaneFlightStepsVHeading);

    smokePlaneStepModeDistance.SetOnValueChanged(function()
        if (smokePlaneStepModeDistance.GetIsChecked()) then
            smokePlaneStepModeDistance.SetInteractable(false);
            UI.Destroy(smokePlaneFlightSegmentsVHeading);
            Create_SmokePlaneStepModeDistance_SubOptions_UI(stepModeSubOptionsHeading);
        else
            smokePlaneStepModeDistance.SetInteractable(true);
        end
    end);

    smokePlaneStepModeSegment.SetOnValueChanged(function()
        if (smokePlaneStepModeSegment.GetIsChecked()) then
            smokePlaneStepModeSegment.SetInteractable(false);
            UI.Destroy(smokePlaneMaxDistancePerStepVHeading);
            Create_SmokePlaneStepModeSegment_SubOptions_UI(stepModeSubOptionsHeading);
        else
            smokePlaneStepModeSegment.SetInteractable(true);
        end
    end);

    if (smokePlaneStepModeSegment.GetIsChecked()) then
        smokePlaneStepModeSegment.SetInteractable(false);
        Create_SmokePlaneStepModeSegment_SubOptions_UI(stepModeSubOptionsHeading);
    else
        smokePlaneStepModeDistance.SetInteractable(false);
        Create_SmokePlaneStepModeDistance_SubOptions_UI(stepModeSubOptionsHeading);
    end
end

---@param totalDistance number
---@param maxDistancePerStep number
function Calculate_SmokePlaneSteps(totalDistance, maxDistancePerStep)
    if (maxDistancePerStep <= 0) then return 2; end
    return math.max(2, math.ceil(totalDistance / maxDistancePerStep));
end

function Create_SmokePlaneStepModeDistance_SubOptions_UI(rootParent)
    smokePlaneMaxDistancePerStepVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneMaxDistancePerStepVHeading);
    UI.CreateLabel(horz).SetText('Maximum distance per turn').SetPreferredWidth(290);
    smokePlaneMaxDistancePerStep = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(50)
        .SetSliderMaxValue(1000)
        .SetValue(Mod.Settings.SmokePlaneMaxDistancePerStep or 200);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneMaxDistancePerStepVHeading);
    local smokePlaneCalculatedStepsLabel = UI.CreateLabel(horz).SetPreferredWidth(290).SetColor(BUTTON_COLOURS.DarkGray);

    local recalculateStepsButton = UI.CreateButton(horz)
        .SetText('Refresh')
        .SetPreferredWidth(150);

    recalculateStepsButton.SetOnClick(function()
        smokePlaneCalculatedStepsLabel.SetText('Example: Turns for maximum flight distance: ' .. Calculate_SmokePlaneSteps(smokePlaneMaxFlightDistance.GetValue(), smokePlaneMaxDistancePerStep.GetValue()));
    end);

    smokePlaneCalculatedStepsLabel.SetText('Example: Turns for maximum flight distance: ' .. Calculate_SmokePlaneSteps(smokePlaneMaxFlightDistance.GetValue(), smokePlaneMaxDistancePerStep.GetValue()));
end

---Determines the distance covered by each segment when the configured maximum flight distance is split evenly
---across the given number of flight segments.
---@param totalDistance number
---@param flightSteps number
function Calculate_SmokePlaneDistancePerSegment(totalDistance, flightSteps)
    if (flightSteps <= 0) then return math.floor(totalDistance + 0.5); end
    return math.floor((totalDistance / flightSteps) + 0.5);
end

function Create_SmokePlaneStepModeSegment_SubOptions_UI(rootParent)
    smokePlaneFlightSegmentsVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneFlightSegmentsVHeading);
    UI.CreateLabel(horz).SetText('Number of turns').SetPreferredWidth(290);
    smokePlaneFlightSteps = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(2)
        .SetSliderMaxValue(20)
        .SetValue(Mod.Settings.SmokePlaneFlightSteps or 5);

    local horz = UI.CreateHorizontalLayoutGroup(smokePlaneFlightSegmentsVHeading);
    local smokePlaneCalculatedDistancePerSegmentLabel = UI.CreateLabel(horz).SetPreferredWidth(290).SetColor(BUTTON_COLOURS.DarkGray);

    local refreshDistancePerSegmentButton = UI.CreateButton(horz)
        .SetText('Refresh')
        .SetPreferredWidth(150);

    refreshDistancePerSegmentButton.SetOnClick(function()
        smokePlaneCalculatedDistancePerSegmentLabel.SetText('Example: Distance per turn for maximum flight distance: ' .. Calculate_SmokePlaneDistancePerSegment(smokePlaneMaxFlightDistance.GetValue(), smokePlaneFlightSteps.GetValue()));
    end);

    smokePlaneCalculatedDistancePerSegmentLabel.SetText('Example: Distance per turn for maximum flight distance: ' .. Calculate_SmokePlaneDistancePerSegment(smokePlaneMaxFlightDistance.GetValue(), smokePlaneFlightSteps.GetValue()));
end
