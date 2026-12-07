require("Utilities");

---Client_PresentConfigureUI hook
---@param rootParent RootParent
function Client_PresentConfigureUI(rootParent)
    Create_UI_Controls(rootParent);
end;

function Create_UI_Controls(rootParent)
    local mainModUI = UI.CreateVerticalLayoutGroup(rootParent).SetFlexibleWidth(1);
    Create_SpyPlaneCard_SubOptions_UI(mainModUI);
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

function Create_SpyPlaneCard_SubOptions_UI(rootParent)
    local spyPlaneCardVHeading = UI.CreateVerticalLayoutGroup(rootParent);
    UI.CreateLabel(spyPlaneCardVHeading).SetText("Card Pieces:").SetColor(SUBHEADING_COLOUR);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Number of pieces to divide the card into').SetPreferredWidth(290);
    spyPlaneNumPieces = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(1)
        .SetSliderMaxValue(11)
        .SetValue(Mod.Settings.SpyPlaneNumPieces or 5);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Card weight (how common the card is)').SetPreferredWidth(290);
    spyPlaneCardWeight = UI.CreateNumberInputField(horz)
        .SetWholeNumbers(false)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(5)
        .SetValue(Mod.Settings.SpyPlaneCardWeight or 1.0);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Minimum pieces awarded per turn').SetPreferredWidth(290);
    spyPlaneMinPieces = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(5)
        .SetValue(Mod.Settings.SpyPlaneMinPieces or 1);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Pieces given to each player at the start').SetPreferredWidth(290);
    spyPlaneInitialPieces = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(5)
        .SetValue(Mod.Settings.SpyPlaneInitialPieces or 0);

    UI.CreateEmpty(spyPlaneCardVHeading).SetPreferredHeight(10);

    UI.CreateLabel(spyPlaneCardVHeading).SetText('Mod Behaviour:').SetColor(SUBHEADING_COLOUR);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    CreateTooltipButton(horz, "'Plane Shadow' Custom structures are placed on enemy territories to indicate they have been revealed by the spy plane.\nThe shadow disappears after one turn.");

    UI.CreateLabel(horz).SetText('% chance spy plane is visible to enemies').SetPreferredWidth(260);
    spyPlaneShadowChance = UI.CreateNumberInputField(horz)
        .SetWholeNumbers(false)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(1)
        .SetValue(Mod.Settings.SpyPlaneShadowChance or 0.5);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);

    CreateTooltipButton(horz, "Maps currently support dimensions up to 3500 x 2500");

    UI.CreateLabel(horz).SetText('Maximum flight distance').SetPreferredWidth(260);
    spyPlaneMaxFlightDistance = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(200)
        .SetSliderMaxValue(2000)
        .SetValue(Mod.Settings.SpyPlaneMaxFlightDistance or 300);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);

    CreateTooltipButton(horz, "In the same units as maximum flight distance.\nTerritories are included based on the distance from their centerpoint to the path of the plane.\nExperiment with how this number feels for your chosen map.");

    UI.CreateLabel(horz).SetText('Territory inclusion generosity').SetPreferredWidth(260);
    spyPlaneInclusionGenerosity = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(25)
        .SetSliderMaxValue(300)
        .SetValue(Mod.Settings.SpyPlaneInclusionGenerosity or 50);

    UI.CreateEmpty(spyPlaneCardVHeading).SetPreferredHeight(10);

    UI.CreateLabel(spyPlaneCardVHeading).SetText('Flight Styles:').SetColor(SUBHEADING_COLOUR);

    local lineFlightHorz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    CreateTooltipButton(lineFlightHorz, "Flies directly between two territories (A-B)");

    spyPlaneEnableLineFlight = UI.CreateCheckBox(lineFlightHorz)
        .SetText('Enable Line flight (')
        .SetIsChecked(Mod.Settings.SpyPlaneEnableLineFlight ~= false);
        
    UI.CreateImage(lineFlightHorz)
        .SetSprite('Line.png')
        .SetPreferredWidth(30)
        .SetPreferredHeight(30);

    UI.CreateLabel(lineFlightHorz)
        .SetText(')');

    local spyPlaneMinDistanceBetweenPointsHeading = UI.CreateVerticalLayoutGroup(spyPlaneCardVHeading);
    if (spyPlaneEnableLineFlight.GetIsChecked()) then
        Create_SpyPlaneMinDistanceBetweenPoints_UI(spyPlaneMinDistanceBetweenPointsHeading);
    end
    spyPlaneEnableLineFlight.SetOnValueChanged(function()
        UI.Destroy(spyPlaneMinDistanceBetweenPointsVHeading);
        if (spyPlaneEnableLineFlight.GetIsChecked()) then
            Create_SpyPlaneMinDistanceBetweenPoints_UI(spyPlaneMinDistanceBetweenPointsHeading);
        end
    end);

    local circleFlightHorz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    CreateTooltipButton(circleFlightHorz, "Flies in a circle around a selected territory.\nThe maximum allowed radius is determined by the maximum flight distance");

    spyPlaneEnableCircleFlight = UI.CreateCheckBox(circleFlightHorz)
        .SetText('Enable Circle flight (')
        .SetIsChecked(Mod.Settings.SpyPlaneEnableCircleFlight or false);
        
    UI.CreateImage(circleFlightHorz)
        .SetSprite('Circle.png')
        .SetPreferredWidth(30)
        .SetPreferredHeight(30);
        
    UI.CreateLabel(circleFlightHorz)
        .SetText(')');

    -- spyPlaneEnablePathFlight = UI.CreateCheckBox(spyPlaneCardVHeading)
    --     .SetText('Enable Path flight')
    --     .SetIsChecked(Mod.Settings.SpyPlaneEnablePathFlight or false);

    -- UI.CreateLabel(spyPlaneCardVHeading)
    --     .SetText('Flies directly between multiple territories (A-B-C...)')
    --     .SetColor(BUTTON_COLOURS.DarkGray);

    UI.CreateEmpty(spyPlaneCardVHeading).SetPreferredHeight(10);
    
    UI.CreateLabel(spyPlaneCardVHeading)
        .SetText('Duration:')
        .SetColor(SUBHEADING_COLOUR);
    
    local flightStyleHeading = UI.CreateVerticalLayoutGroup(spyPlaneCardVHeading);
    local flightStyleGroup = UI.CreateRadioButtonGroup(flightStyleHeading);

    spyPlaneFlightStyleInstant = UI.CreateRadioButton(flightStyleHeading)
    .SetGroup(flightStyleGroup)
    .SetText('Instant - all territories are shown on the turn it is played')
    .SetIsChecked(Mod.Settings.SpyPlaneFlightStyleInstant or true);

    spyPlaneFlightStyleSteps = UI.CreateRadioButton(flightStyleHeading)
    .SetGroup(flightStyleGroup)
    .SetText('Multi-turn (dependent on distance)')
    .SetIsChecked(Mod.Settings.SpyPlaneFlightStyleSteps or false);

    local flightStyleSubOptionsHeading = UI.CreateVerticalLayoutGroup(spyPlaneCardVHeading);

    spyPlaneFlightStyleInstant.SetOnValueChanged(function()
        if (spyPlaneFlightStyleInstant.GetIsChecked()) then
            spyPlaneFlightStyleInstant.SetInteractable(false);
            UI.Destroy(spyPlaneFlightStepsVHeading);
        else
            spyPlaneFlightStyleInstant.SetInteractable(true);
        end
    end);

    spyPlaneFlightStyleSteps.SetOnValueChanged(function()
        if (spyPlaneFlightStyleSteps.GetIsChecked()) then
            spyPlaneFlightStyleSteps.SetInteractable(false);
            Create_SpyPlaneFlightSteps_SubOptions_UI(flightStyleSubOptionsHeading);
        else
            spyPlaneFlightStyleSteps.SetInteractable(true);
        end
    end);

    if (spyPlaneFlightStyleSteps.GetIsChecked()) then
        spyPlaneFlightStyleSteps.SetInteractable(false);
        Create_SpyPlaneFlightSteps_SubOptions_UI(flightStyleSubOptionsHeading);
    else
        spyPlaneFlightStyleInstant.SetInteractable(false);
    end
end

function Create_SpyPlaneMinDistanceBetweenPoints_UI(rootParent)
    spyPlaneMinDistanceBetweenPointsVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneMinDistanceBetweenPointsVHeading);
    UI.CreateLabel(horz).SetText('Minimum distance between source and target territories').SetPreferredWidth(290);
    spyPlaneMinDistanceBetweenPoints = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(1000)
        .SetValue(Mod.Settings.SpyPlaneMinDistanceBetweenPoints or 50);
end

function Create_SpyPlaneFlightSteps_SubOptions_UI(rootParent)
    spyPlaneFlightStepsVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local stepModeHeading = UI.CreateVerticalLayoutGroup(spyPlaneFlightStepsVHeading);
    UI.CreateLabel(stepModeHeading).SetText('Multi-turn limits:');
    local stepModeGroup = UI.CreateRadioButtonGroup(stepModeHeading);

    spyPlaneStepModeDistance = UI.CreateRadioButton(stepModeHeading)
    .SetGroup(stepModeGroup)
    .SetText('Plane flies a capped distance per turn.')
    .SetIsChecked(Mod.Settings.SpyPlaneStepModeSegment ~= true);

    spyPlaneStepModeSegment = UI.CreateRadioButton(stepModeHeading)
    .SetGroup(stepModeGroup)
    .SetText('Plane flies a fixed number of turns.')
    .SetIsChecked(Mod.Settings.SpyPlaneStepModeSegment or false);

    local stepModeSubOptionsHeading = UI.CreateVerticalLayoutGroup(spyPlaneFlightStepsVHeading);

    spyPlaneStepModeDistance.SetOnValueChanged(function()
        if (spyPlaneStepModeDistance.GetIsChecked()) then
            spyPlaneStepModeDistance.SetInteractable(false);
            UI.Destroy(spyPlaneFlightSegmentsVHeading);
            Create_SpyPlaneStepModeDistance_SubOptions_UI(stepModeSubOptionsHeading);
        else
            spyPlaneStepModeDistance.SetInteractable(true);
        end
    end);

    spyPlaneStepModeSegment.SetOnValueChanged(function()
        if (spyPlaneStepModeSegment.GetIsChecked()) then
            spyPlaneStepModeSegment.SetInteractable(false);
            UI.Destroy(spyPlaneMaxDistancePerStepVHeading);
            Create_SpyPlaneStepModeSegment_SubOptions_UI(stepModeSubOptionsHeading);
        else
            spyPlaneStepModeSegment.SetInteractable(true);
        end
    end);

    if (spyPlaneStepModeSegment.GetIsChecked()) then
        spyPlaneStepModeSegment.SetInteractable(false);
        Create_SpyPlaneStepModeSegment_SubOptions_UI(stepModeSubOptionsHeading);
    else
        spyPlaneStepModeDistance.SetInteractable(false);
        Create_SpyPlaneStepModeDistance_SubOptions_UI(stepModeSubOptionsHeading);
    end
end

---@param totalDistance number
---@param maxDistancePerStep number
function Calculate_SpyPlaneSteps(totalDistance, maxDistancePerStep)
    if (maxDistancePerStep <= 0) then return 2; end
    return math.max(2, math.ceil(totalDistance / maxDistancePerStep));
end

function Create_SpyPlaneStepModeDistance_SubOptions_UI(rootParent)
    spyPlaneMaxDistancePerStepVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneMaxDistancePerStepVHeading);
    UI.CreateLabel(horz).SetText('Maximum distance per turn').SetPreferredWidth(290);
    spyPlaneMaxDistancePerStep = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(50)
        .SetSliderMaxValue(1000)
        .SetValue(Mod.Settings.SpyPlaneMaxDistancePerStep or 200);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneMaxDistancePerStepVHeading);
    local spyPlaneCalculatedStepsLabel = UI.CreateLabel(horz).SetPreferredWidth(290).SetColor(BUTTON_COLOURS.DarkGray);

    local recalculateStepsButton = UI.CreateButton(horz)
        .SetText('Refresh')
        .SetPreferredWidth(150);

    recalculateStepsButton.SetOnClick(function()
        spyPlaneCalculatedStepsLabel.SetText('Example: Turns for maximum flight distance: ' .. Calculate_SpyPlaneSteps(spyPlaneMaxFlightDistance.GetValue(), spyPlaneMaxDistancePerStep.GetValue()));
    end);

    spyPlaneCalculatedStepsLabel.SetText('Example: Turns for maximum flight distance: ' .. Calculate_SpyPlaneSteps(spyPlaneMaxFlightDistance.GetValue(), spyPlaneMaxDistancePerStep.GetValue()));
end

---Determines the distance covered by each segment when the configured maximum flight distance is split evenly
---across the given number of flight segments.
---@param totalDistance number
---@param flightSteps number
function Calculate_SpyPlaneDistancePerSegment(totalDistance, flightSteps)
    if (flightSteps <= 0) then return math.floor(totalDistance + 0.5); end
    return math.floor((totalDistance / flightSteps) + 0.5);
end

function Create_SpyPlaneStepModeSegment_SubOptions_UI(rootParent)
    spyPlaneFlightSegmentsVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneFlightSegmentsVHeading);
    UI.CreateLabel(horz).SetText('Number of turns').SetPreferredWidth(290);
    spyPlaneFlightSteps = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(2)
        .SetSliderMaxValue(20)
        .SetValue(Mod.Settings.SpyPlaneFlightSteps or 5);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneFlightSegmentsVHeading);
    local spyPlaneCalculatedDistancePerSegmentLabel = UI.CreateLabel(horz).SetPreferredWidth(290).SetColor(BUTTON_COLOURS.DarkGray);

    local refreshDistancePerSegmentButton = UI.CreateButton(horz)
        .SetText('Refresh')
        .SetPreferredWidth(150);

    refreshDistancePerSegmentButton.SetOnClick(function()
        spyPlaneCalculatedDistancePerSegmentLabel.SetText('Example: Distance per turn for maximum flight distance: ' .. Calculate_SpyPlaneDistancePerSegment(spyPlaneMaxFlightDistance.GetValue(), spyPlaneFlightSteps.GetValue()));
    end);

    spyPlaneCalculatedDistancePerSegmentLabel.SetText('Example: Distance per turn for maximum flight distance: ' .. Calculate_SpyPlaneDistancePerSegment(spyPlaneMaxFlightDistance.GetValue(), spyPlaneFlightSteps.GetValue()));
end
