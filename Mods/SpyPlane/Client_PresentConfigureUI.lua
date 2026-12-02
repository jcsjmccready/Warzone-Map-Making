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

function Create_SpyPlaneCard_SubOptions_UI(rootParent)
    spyPlaneCardVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    UI.CreateLabel(spyPlaneCardVHeading)
        .SetText('Spy Plane sends a plane out that reveals (grants vision of) every territory it flies over for one turn. How it flies - Line, Circle, and/or Path - depends on which flight types are enabled below.')
        .SetColor(BUTTON_COLOURS.DarkGray);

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

    UI.CreateLabel(spyPlaneCardVHeading).SetText('Mod Behaviour:').SetColor(SUBHEADING_COLOUR);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Spy plane shadow chance per territory').SetPreferredWidth(290);
    spyPlaneShadowChance = UI.CreateNumberInputField(horz)
        .SetWholeNumbers(false)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(1)
        .SetValue(Mod.Settings.SpyPlaneShadowChance or 0.5);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Inclusion generosity').SetPreferredWidth(290);
    spyPlaneInclusionGenerosity = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(25)
        .SetSliderMaxValue(300)
        .SetValue(Mod.Settings.SpyPlaneInclusionGenerosity or 50);
    UI.CreateLabel(spyPlaneCardVHeading).SetText('Territories are included based on the distance from their centerpoint to the path of the plane. Experiment with how this number feels for your chosen map.').SetColor(BUTTON_COLOURS.DarkGray);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateLabel(horz).SetText('Maximum flight distance').SetPreferredWidth(290);
    spyPlaneMaxFlightDistance = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(200)
        .SetSliderMaxValue(2000)
        .SetValue(Mod.Settings.SpyPlaneMaxFlightDistance or 300);

    local lineFlightHorz = UI.CreateHorizontalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateImage(lineFlightHorz)
        .SetSprite('Line.png')
        .SetPreferredWidth(30)
        .SetPreferredHeight(30);
    spyPlaneEnableLineFlight = UI.CreateCheckBox(lineFlightHorz)
        .SetText('Enable Line flight')
        .SetIsChecked(Mod.Settings.SpyPlaneEnableLineFlight ~= false);

    UI.CreateLabel(spyPlaneCardVHeading)
        .SetText('Flies directly between two territories (A-B)')
        .SetColor(BUTTON_COLOURS.DarkGray);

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
    UI.CreateImage(circleFlightHorz)
        .SetSprite('Circle.png')
        .SetPreferredWidth(30)
        .SetPreferredHeight(30);
    spyPlaneEnableCircleFlight = UI.CreateCheckBox(circleFlightHorz)
        .SetText('Enable Circle flight')
        .SetIsChecked(Mod.Settings.SpyPlaneEnableCircleFlight or false);

    UI.CreateLabel(spyPlaneCardVHeading)
        .SetText('Flies in a circle around a selected territory, starting from the top')
        .SetColor(BUTTON_COLOURS.DarkGray);

    -- spyPlaneEnablePathFlight = UI.CreateCheckBox(spyPlaneCardVHeading)
    --     .SetText('Enable Path flight')
    --     .SetIsChecked(Mod.Settings.SpyPlaneEnablePathFlight or false);

    -- UI.CreateLabel(spyPlaneCardVHeading)
    --     .SetText('Flies directly between multiple territories (A-B-C...)')
    --     .SetColor(BUTTON_COLOURS.DarkGray);

    local flightStyleHeading = UI.CreateVerticalLayoutGroup(spyPlaneCardVHeading);
    UI.CreateLabel(flightStyleHeading)
    .SetText('Flight style:')
    .SetColor(SUBHEADING_COLOUR);
    
    local flightStyleGroup = UI.CreateRadioButtonGroup(flightStyleHeading);

    spyPlaneFlightStyleInstant = UI.CreateRadioButton(flightStyleHeading)
    .SetGroup(flightStyleGroup)
    .SetText('Instant - all territories are shown on the turn it is played')
    .SetIsChecked(Mod.Settings.SpyPlaneFlightStyleInstant or true);

    spyPlaneFlightStyleSteps = UI.CreateRadioButton(flightStyleHeading)
    .SetGroup(flightStyleGroup)
    .SetText('Steps - reveals across multiple turns (dependent on distance)')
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
    UI.CreateLabel(horz).SetText('Minimum distance between points').SetPreferredWidth(290);
    spyPlaneMinDistanceBetweenPoints = UI.CreateNumberInputField(horz)
        .SetSliderMinValue(0)
        .SetSliderMaxValue(1000)
        .SetValue(Mod.Settings.SpyPlaneMinDistanceBetweenPoints or 50);
end

function Create_SpyPlaneFlightSteps_SubOptions_UI(rootParent)
    spyPlaneFlightStepsVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local stepModeHeading = UI.CreateVerticalLayoutGroup(spyPlaneFlightStepsVHeading);
    UI.CreateLabel(stepModeHeading).SetText('Step mode:');
    local stepModeGroup = UI.CreateRadioButtonGroup(stepModeHeading);

    spyPlaneStepModeDistance = UI.CreateRadioButton(stepModeHeading)
    .SetGroup(stepModeGroup)
    .SetText('Fixed max distance per step')
    .SetIsChecked(Mod.Settings.SpyPlaneStepModeSegment ~= true);

    spyPlaneStepModeSegment = UI.CreateRadioButton(stepModeHeading)
    .SetGroup(stepModeGroup)
    .SetText('Fixed number of flight steps')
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

---Determines the minimum number of steps needed to cover the given total distance without any step exceeding
---maxDistancePerStep, which also keeps each step's actual distance at least 75% of maxDistancePerStep (since using
---any fewer steps would push at least one step's distance over the maximum). Always at least 2, matching
---SpyPlaneApplication.FlySpyPlanePath's server-side step count, so the flight's start and end territories are
---never collapsed into a single step.
---@param totalDistance number
---@param maxDistancePerStep number
function Calculate_SpyPlaneSteps(totalDistance, maxDistancePerStep)
    if (maxDistancePerStep <= 0) then return 2; end
    return math.max(2, math.ceil(totalDistance / maxDistancePerStep));
end

function Create_SpyPlaneStepModeDistance_SubOptions_UI(rootParent)
    spyPlaneMaxDistancePerStepVHeading = UI.CreateVerticalLayoutGroup(rootParent);

    local horz = UI.CreateHorizontalLayoutGroup(spyPlaneMaxDistancePerStepVHeading);
    UI.CreateLabel(horz).SetText('Maximum distance per step').SetPreferredWidth(290);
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
        spyPlaneCalculatedStepsLabel.SetText('Example: Steps for maximum flight distance: ' .. Calculate_SpyPlaneSteps(spyPlaneMaxFlightDistance.GetValue(), spyPlaneMaxDistancePerStep.GetValue()));
    end);

    spyPlaneCalculatedStepsLabel.SetText('Example: Steps for maximum flight distance: ' .. Calculate_SpyPlaneSteps(spyPlaneMaxFlightDistance.GetValue(), spyPlaneMaxDistancePerStep.GetValue()));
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
    UI.CreateLabel(horz).SetText('Number of flight steps').SetPreferredWidth(290);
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
        spyPlaneCalculatedDistancePerSegmentLabel.SetText('Example: Distance per segment for maximum flight distance: ' .. Calculate_SpyPlaneDistancePerSegment(spyPlaneMaxFlightDistance.GetValue(), spyPlaneFlightSteps.GetValue()));
    end);

    spyPlaneCalculatedDistancePerSegmentLabel.SetText('Example: Distance per segment for maximum flight distance: ' .. Calculate_SpyPlaneDistancePerSegment(spyPlaneMaxFlightDistance.GetValue(), spyPlaneFlightSteps.GetValue()));
end
