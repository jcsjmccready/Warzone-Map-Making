require('Utilities')
require('Flight.Flight')
require('Flight.Path')
require('Flight.Progress')
require('Flight.Territory')

---@enum SmokePlaneFlightMode
SmokePlaneFlightMode = {
    Line = "Line",
    Circle = "Circle",
    Path = "Path",
};

SMOKE_PLANE_DIALOG_WIDTH = 405;

---@class SmokePlaneDialogHeights
---@field WithoutSteps number
---@field WithSteps number # While the step preview row is shown

---@type table<SmokePlaneFlightMode, SmokePlaneDialogHeights>
SMOKE_PLANE_DIALOG_HEIGHTS = {
    [SmokePlaneFlightMode.Line] = { WithoutSteps = 320, WithSteps = 345 },
    [SmokePlaneFlightMode.Circle] = { WithoutSteps = 365, WithSteps = 390 },
    [SmokePlaneFlightMode.Path] = { WithoutSteps = 365, WithSteps = 390 },
};

---Client_PresentPlayCardUI hook
---@param game GameClientHook
---@param cardInstance CardInstance # Read-only data about the card that the player is attempting to play
---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM) # Function that when invoked, will make the player play the card
---@param closeCardsDialog fun() # Function that when invoked will close this cards dialog
function Client_PresentPlayCardUI(game, cardInstance, playCard, closeCardsDialog)
    Game = game;

    if (cardInstance.CardID == Mod.Settings.SmokePlaneCardID) then
        Present_SmokePlanePlayCardUI(game, playCard, closeCardsDialog);
    end
end

---Presents the Smoke Plane's flight-shape (Line/Circle) and territory selection dialog.
---@param game GameClientHook
---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM)
---@param closeCardsDialog fun()
function Present_SmokePlanePlayCardUI(game, playCard, closeCardsDialog)
    --If this dialog is already open, close the previous one. This prevents two copies of it from being open at once which can cause errors due to only saving one instance of the territory buttons
    if (Close ~= nil) then
        Close();
    end

    closeCardsDialog();

    local lineEnabled = IsSmokePlaneLineFlightEnabled();
    local circleEnabled = IsSmokePlaneCircleFlightEnabled();
    local pathEnabled = IsSmokePlanePathFlightEnabled();

    --reset selection state each time the dialog is (re)opened - default to Line, else Circle, else Path, whichever
    --is enabled first (Client_CreateGame.lua guarantees at least one of the three is enabled)
    if (lineEnabled) then
        SmokePlaneSelectedFlightMode = SmokePlaneFlightMode.Line;
    elseif (circleEnabled) then
        SmokePlaneSelectedFlightMode = SmokePlaneFlightMode.Circle;
    else
        SmokePlaneSelectedFlightMode = SmokePlaneFlightMode.Path;
    end
    SmokePlaneStartTerritoryID = nil;
    SmokePlaneStartTerritoryName = nil;
    SmokePlaneEndTerritoryID = nil;
    SmokePlaneEndTerritoryName = nil;
    SmokePlaneCircleTerritoryID = nil;
    SmokePlaneCircleTerritoryName = nil;
    SmokePlanePathWaypoints = {};
    SmokePlaneAddingPathTerritories = false;
    SmokePlaneStepsRowShown = false;
    SmokePlaneStepsPreviewRow = nil;

    game.CreateDialog(function(rootParent, setMaxSize, setScrollable, game, close)
        Close = close;
        SmokePlanePlayCard = playCard;
        SmokePlaneSetDialogMaxSize = setMaxSize;
        local vert = UI.CreateVerticalLayoutGroup(rootParent).SetFlexibleWidth(1); --set flexible width so things don't jump around while we change InstructionLabel
        local mainRow = UI.CreateHorizontalLayoutGroup(vert).SetFlexibleWidth(1);
        SmokePlaneDialogVert = mainRow;

        --only offer a flight-shape choice when more than one is enabled - with only one enabled, skip straight to
        --it. the column itself is still needed for the Steps button alone, so it's shown whenever either applies.
        local enabledModeCount = (lineEnabled and 1 or 0) + (circleEnabled and 1 or 0) + (pathEnabled and 1 or 0);
        local showModeButtons = enabledModeCount > 1;
        local stepsEnabled = Mod.Settings.SmokePlaneFlightStyleSteps == true;
        SmokePlaneLineModeBtn = nil;
        SmokePlaneCircleModeBtn = nil;
        SmokePlanePathModeBtn = nil;
        SmokePlaneStepsModeBtn = nil;
        if (showModeButtons or stepsEnabled) then
            local modeColumn = UI.CreateVerticalLayoutGroup(mainRow).SetFlexibleWidth(0).SetFlexibleHeight(1);

            if (showModeButtons) then
                if (lineEnabled) then
                    SmokePlaneLineModeBtn = UI.CreateButton(modeColumn)
                        .SetIcon("Line.png")
                        .SetColor(BUTTON_COLOURS.Orchid)
                        .SetText("")
                        .SetInteractable(SmokePlaneSelectedFlightMode ~= SmokePlaneFlightMode.Line)
                        .SetOnClick(function() SmokePlaneModeClicked(SmokePlaneFlightMode.Line); end)
                        .SetPreferredWidth(40)
                        .SetPreferredHeight(40)
                        .SetFlexibleWidth(0);
                end

                if (circleEnabled) then
                    SmokePlaneCircleModeBtn = UI.CreateButton(modeColumn)
                        .SetIcon("Circle.png")
                        .SetColor(BUTTON_COLOURS.Goldenrod)
                        .SetText("")
                        .SetInteractable(SmokePlaneSelectedFlightMode ~= SmokePlaneFlightMode.Circle)
                        .SetOnClick(function() SmokePlaneModeClicked(SmokePlaneFlightMode.Circle); end)
                        .SetPreferredWidth(40)
                        .SetPreferredHeight(40)
                        .SetFlexibleWidth(0);
                end

                if (pathEnabled) then
                    SmokePlanePathModeBtn = UI.CreateButton(modeColumn)
                        .SetIcon("Path.png")
                        .SetText("")
                        .SetInteractable(SmokePlaneSelectedFlightMode ~= SmokePlaneFlightMode.Path)
                        .SetOnClick(function() SmokePlaneModeClicked(SmokePlaneFlightMode.Path); end)
                        .SetPreferredWidth(40)
                        .SetPreferredHeight(40)
                        .SetFlexibleWidth(0);
                end
            end

            --absorbs the remaining column height so the buttons above stay pinned to the top instead of centering
            UI.CreateEmpty(modeColumn).SetFlexibleHeight(1);

            if (stepsEnabled) then
                SmokePlaneStepsModeBtn = UI.CreateButton(modeColumn)
                    .SetText("?")
                    .SetOnClick(SmokePlaneStepsModeClicked)
                    .SetPreferredWidth(40)
                    .SetPreferredHeight(30)
                    .SetFlexibleWidth(0);
            end
        end

        SmokePlaneModeContentHeading = UI.CreateVerticalLayoutGroup(mainRow).SetFlexibleWidth(1);
        CreateSmokePlaneModeUI(SmokePlaneModeContentHeading, playCard);
    end);
end

---Whether Line flight is enabled per the mod's settings. Defaults to true if unset.
function IsSmokePlaneLineFlightEnabled()
    return Mod.Settings.SmokePlaneEnableLineFlight ~= false;
end

---Whether Circle flight is enabled per the mod's settings. Defaults to false if unset.
function IsSmokePlaneCircleFlightEnabled()
    return Mod.Settings.SmokePlaneEnableCircleFlight == true;
end

---Whether Path flight is enabled per the mod's settings. Defaults to false if unset.
function IsSmokePlanePathFlightEnabled()
    return Mod.Settings.SmokePlaneEnablePathFlight == true;
end

---Builds whichever mode's content is currently selected into parent - the single place that dispatches on
---SmokePlaneSelectedFlightMode, used both for the dialog's initial build and RebuildSmokePlaneModeContent.
---@param parent UIObject
---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM)
function CreateSmokePlaneModeUI(parent, playCard)
    if (SmokePlaneSelectedFlightMode == SmokePlaneFlightMode.Circle) then
        Create_SmokePlaneCircleMode_UI(parent, playCard);
    elseif (SmokePlaneSelectedFlightMode == SmokePlaneFlightMode.Path) then
        Create_SmokePlanePathMode_UI(parent, playCard);
    else
        Create_SmokePlaneLineMode_UI(parent, playCard);
    end

    UpdateSmokePlaneDialogSize();
end

---Sizes the dialog for the current mode and whether the step preview row is shown.
function UpdateSmokePlaneDialogSize()
    local dialogHeights = SMOKE_PLANE_DIALOG_HEIGHTS[SmokePlaneSelectedFlightMode];
    local height = SmokePlaneStepsRowShown and dialogHeights.WithSteps or dialogHeights.WithoutSteps;
    SmokePlaneSetDialogMaxSize(SMOKE_PLANE_DIALOG_WIDTH, height);
end

---Destroys whichever mode's content is currently built and rebuilds the newly-selected one in its place - the
---same destroy-and-recreate-in-a-stable-parent pattern Client_PresentConfigureUI.lua uses for its own
---radio-driven sub-options.
function RebuildSmokePlaneModeContent()
    Game.HighlightTerritories({});
    UI.Destroy(SmokePlaneModeContentHeading);
    SmokePlaneModeContentHeading = UI.CreateVerticalLayoutGroup(SmokePlaneDialogVert).SetFlexibleWidth(1);

    --reset all selection state back to the same defaults as when the play card dialog was first opened, rather
    --than carrying anything over between modes (the steps row, if shown, was just destroyed along with the rest
    --of the old mode's content anyway)
    SmokePlaneStartTerritoryID = nil;
    SmokePlaneStartTerritoryName = nil;
    SmokePlaneEndTerritoryID = nil;
    SmokePlaneEndTerritoryName = nil;
    SmokePlaneCircleTerritoryID = nil;
    SmokePlaneCircleTerritoryName = nil;
    SmokePlanePathWaypoints = {};
    SmokePlaneAddingPathTerritories = false;
    SmokePlaneStepsRowShown = false;
    SmokePlaneStepsPreviewRow = nil;

    CreateSmokePlaneModeUI(SmokePlaneModeContentHeading, SmokePlanePlayCard);
end

---Switches the active flight mode and rebuilds the dialog's content for it. No-ops if mode is already selected.
---@param mode SmokePlaneFlightMode
function SmokePlaneModeClicked(mode)
    if (SmokePlaneSelectedFlightMode == mode) then return; end
    SmokePlaneSelectedFlightMode = mode;

    if (SmokePlaneLineModeBtn ~= nil) then
        SmokePlaneLineModeBtn.SetInteractable(mode ~= SmokePlaneFlightMode.Line);
    end
    if (SmokePlaneCircleModeBtn ~= nil) then
        SmokePlaneCircleModeBtn.SetInteractable(mode ~= SmokePlaneFlightMode.Circle);
    end
    if (SmokePlanePathModeBtn ~= nil) then
        SmokePlanePathModeBtn.SetInteractable(mode ~= SmokePlaneFlightMode.Path);
    end

    RebuildSmokePlaneModeContent();
end

----------------------------------------------------------------------------------------------------------------------
-- Line mode: pick a source and target territory, flies in a straight (clamped) line between them. Supports
-- whichever flight style (Instant, Distance-based Steps, Segment-based Steps) is configured in the mod's settings.
----------------------------------------------------------------------------------------------------------------------

---@param parent UIObject
---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM)
function Create_SmokePlaneLineMode_UI(parent, playCard)
    local territoryButtonsHGroup = UI.CreateHorizontalLayoutGroup(parent).SetFlexibleWidth(1);
    SmokePlaneStartTerritoryBtn = UI.CreateButton(territoryButtonsHGroup)
        .SetText("Select Source")
        .SetOnClick(SmokePlaneStartTerritoryClicked)
        .SetFlexibleWidth(0.5);

    SmokePlaneEndTerritoryBtn = UI.CreateButton(territoryButtonsHGroup)
        .SetText("Select Target")
        .SetOnClick(SmokePlaneEndTerritoryClicked)
        .SetFlexibleWidth(0.5);

    SmokePlaneStartTerritoryInstructionLabel = UI.CreateLabel(parent).SetText("");
    SmokePlaneEndTerritoryInstructionLabel = UI.CreateLabel(parent).SetText("");

    --Territory snapshots (the actual shape of the selected territory) don't exist in app versions below
    --SNAPSHOT_AND_ICON_MIN_VERSION, so only the name labels still work there
    local displayRow = UI.CreateHorizontalLayoutGroup(parent).SetFlexibleWidth(1);
    local startColumn = UI.CreateVerticalLayoutGroup(displayRow).SetPreferredWidth(120).SetFlexibleWidth(1).SetCenter(true);
    SmokePlaneStartTerritorySnapshot = nil;
    SmokePlaneStartTerritorySnapshotVert = nil;
    if (WL.IsVersionOrHigher(SNAPSHOT_AND_ICON_MIN_VERSION)) then
        SmokePlaneStartTerritorySnapshotVert = UI.CreateVerticalLayoutGroup(startColumn).SetCenter(true).SetPreferredHeight(60); --fixed height so the row doesn't resize when the snapshot appears
    end
    SmokePlaneStartTerritoryNameLabel = UI.CreateLabel(startColumn).SetText(" ").SetAlignment(WL.TextAlignmentOptions.Center);

    local endColumn = UI.CreateVerticalLayoutGroup(displayRow).SetPreferredWidth(120).SetFlexibleWidth(1).SetCenter(true);
    SmokePlaneEndTerritorySnapshot = nil;
    SmokePlaneEndTerritorySnapshotVert = nil;
    if (WL.IsVersionOrHigher(SNAPSHOT_AND_ICON_MIN_VERSION)) then
        SmokePlaneEndTerritorySnapshotVert = UI.CreateVerticalLayoutGroup(endColumn).SetCenter(true).SetPreferredHeight(60); --fixed height so the row doesn't resize when the snapshot appears
    end
    SmokePlaneEndTerritoryNameLabel = UI.CreateLabel(endColumn).SetText(" ").SetAlignment(WL.TextAlignmentOptions.Center);

    SmokePlanePlayCardBtn = UI.CreateButton(parent)
        .SetText("Send Smoke Plane")
        .SetInteractable(false)
        .SetColor(BUTTON_COLOURS.DarkGreen)
        .SetFlexibleWidth(1)
        .SetOnClick(function() SmokePlaneSendLineModeClicked(playCard); end);

    SmokePlaneStepsRowParent = parent;
    RebuildSmokePlaneStepsRow();

    SmokePlaneStartTerritoryClicked();
end

---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM)
function SmokePlaneSendLineModeClicked(playCard)
    if (SmokePlaneStartTerritoryID == nil) then
        SmokePlaneStartTerritoryInstructionLabel.SetText("You must select a start territory first").SetColor(ERROR_COLOUR);
        return;
    end

    if (SmokePlaneEndTerritoryID == nil) then
        SmokePlaneEndTerritoryInstructionLabel.SetText("You must select an end territory first").SetColor(ERROR_COLOUR);
        return;
    end

    local startTd = Game.Map.Territories[SmokePlaneStartTerritoryID];
    local endTd = Game.Map.Territories[SmokePlaneEndTerritoryID];
    local percentOverMaxFlightDistance = GetSmokePlanePercentOverMaxFlightDistance(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID);

    if (percentOverMaxFlightDistance ~= nil) then
        SmokePlaneEndTerritoryInstructionLabel.SetText("That flight is " .. percentOverMaxFlightDistance .. "% past the maximum flight distance - select an end territory closer to " .. SmokePlaneStartTerritoryName).SetColor(ERROR_COLOUR);
        return;
    end

    if (IsSmokePlaneFlightUnderMinDistanceBetweenPoints(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID)) then
        SmokePlaneEndTerritoryInstructionLabel.SetText("That flight is too short - the end territory must be at least " .. (Mod.Settings.SmokePlaneMinDistanceBetweenPoints or 0) .. " away from " .. SmokePlaneStartTerritoryName).SetColor(ERROR_COLOUR);
        return;
    end

    local jumpToSpot = WL.RectangleVM.Create(startTd.MiddlePointX, startTd.MiddlePointY, endTd.MiddlePointX, endTd.MiddlePointY);
    local modData = "FlySmokePlaneLine_" .. SmokePlaneStartTerritoryID .. "_" .. SmokePlaneEndTerritoryID;
    local message = "Flies a Smoke Plane from " .. SmokePlaneStartTerritoryName .. " to " .. SmokePlaneEndTerritoryName;

    if (playCard(message, modData, WL.TurnPhase.SpyingCards, {}, jumpToSpot)) then
        Close();
    end
end

--SetTerritoryIDs rejects an empty list, so the snapshot is destroyed to clear it and recreated on the next selection
function ClearSmokePlaneStartSnapshot()
    SmokePlaneStartTerritoryNameLabel.SetText(" ");
    if (SmokePlaneStartTerritorySnapshot == nil) then return; end
    UI.Destroy(SmokePlaneStartTerritorySnapshot);
    SmokePlaneStartTerritorySnapshot = nil;
end

function ShowSmokePlaneStartSnapshot(terrID, name)
    SmokePlaneStartTerritoryNameLabel.SetText(name);
    if (SmokePlaneStartTerritorySnapshotVert == nil) then return; end
    if (SmokePlaneStartTerritorySnapshot == nil) then
        SmokePlaneStartTerritorySnapshot = UI.CreateSnapshot(SmokePlaneStartTerritorySnapshotVert).SetPreferredWidth(60).SetPreferredHeight(60);
    end
    SmokePlaneStartTerritorySnapshot.SetTerritoryIDs({ terrID });
end

--SetTerritoryIDs rejects an empty list, so the snapshot is destroyed to clear it and recreated on the next selection
function ClearSmokePlaneEndSnapshot()
    SmokePlaneEndTerritoryNameLabel.SetText(" ");
    if (SmokePlaneEndTerritorySnapshot == nil) then return; end
    UI.Destroy(SmokePlaneEndTerritorySnapshot);
    SmokePlaneEndTerritorySnapshot = nil;
end

function ShowSmokePlaneEndSnapshot(terrID, name)
    SmokePlaneEndTerritoryNameLabel.SetText(name);
    if (SmokePlaneEndTerritorySnapshotVert == nil) then return; end
    if (SmokePlaneEndTerritorySnapshot == nil) then
        SmokePlaneEndTerritorySnapshot = UI.CreateSnapshot(SmokePlaneEndTerritorySnapshotVert).SetPreferredWidth(60).SetPreferredHeight(60);
    end
    SmokePlaneEndTerritorySnapshot.SetTerritoryIDs({ terrID });
end

---Starts waiting for the player to click a source territory. Like Circle mode's territory picker, a previous
---source selection (if any) is left untouched - its name/snapshot/highlight keep showing - until the player
---actually picks a new one; it's only replaced at that point, not cleared up-front.
function SmokePlaneStartTerritoryClicked()
    UI.InterceptNextTerritoryClick(SmokePlaneStartTerritoryHandleClick);
    SmokePlaneStartTerritoryInstructionLabel.SetText("");
    SmokePlaneEndTerritoryBtn.SetInteractable(false);
    SmokePlanePlayCardBtn.SetInteractable(false);
    if (SmokePlaneStepsModeBtn ~= nil) then
        SmokePlaneStepsModeBtn.SetInteractable(false);
    end

    if (SmokePlaneStartTerritoryID ~= nil) then
        --a source already exists, so leave the button clickable - pressing it again cancels the pending pick
        --and keeps that existing source, rather than leaving the player stuck waiting for a map click
        SmokePlaneStartTerritoryBtn.SetText("Keep Selection").SetOnClick(SmokePlaneKeepStartSelectionClicked);
    else
        SmokePlaneStartTerritoryBtn.SetInteractable(false);
        SmokePlaneStartTerritoryNameLabel.SetText("Selecting...");
    end
end

---Cancels the pending source pick (swallowing whatever territory gets clicked next) and keeps whatever source
---already existed before "Select Source" was pressed.
function SmokePlaneKeepStartSelectionClicked()
    UI.InterceptNextTerritoryClick(function() end);
    SmokePlaneStartTerritoryBtn.SetText("Select Source").SetOnClick(SmokePlaneStartTerritoryClicked);
    SmokePlaneEndTerritoryBtn.SetInteractable(true);
    SmokePlanePlayCardBtn.SetInteractable(IsSmokePlaneSelectionValid());
    UpdateSmokePlaneStepsPreviewAvailability();
end

function SmokePlaneStartTerritoryHandleClick(terrDetails)
    if UI.IsDestroyed(SmokePlaneStartTerritoryBtn) then
        -- Dialog was destroyed, so we don't need to intercept the click anymore
        return WL.CancelClickIntercept;
    end
    SmokePlaneStartTerritoryBtn.SetText("Select Source").SetOnClick(SmokePlaneStartTerritoryClicked).SetInteractable(true);
    SmokePlaneEndTerritoryBtn.SetInteractable(true);

    local pickedNewSource = false;
    if (terrDetails == nil) then
        --The click request was cancelled - keep whatever source already existed (there's nothing to replace it with)
        SmokePlaneStartTerritoryInstructionLabel.SetText("");
        if (SmokePlaneStartTerritoryID == nil) then
            ClearSmokePlaneStartSnapshot();
        end
    elseif (terrDetails.ID == SmokePlaneEndTerritoryID) then
        SmokePlaneStartTerritoryInstructionLabel.SetText("Start territory can't be the same as the end territory").SetColor(ERROR_COLOUR);
    else
        SmokePlaneStartTerritoryInstructionLabel.SetText("");
        SmokePlaneStartTerritoryID = terrDetails.ID;
        SmokePlaneStartTerritoryName = terrDetails.Name;
        ShowSmokePlaneStartSnapshot(terrDetails.ID, terrDetails.Name);
        pickedNewSource = true;

        --a new source invalidates whatever target was paired with the old one - drop it so the highlight falls
        --back to the full valid-range circle around the new source, instead of a stale corridor to the old target
        SmokePlaneEndTerritoryID = nil;
        SmokePlaneEndTerritoryName = nil;
        ClearSmokePlaneEndSnapshot();
    end

    SmokePlanePlayCardBtn.SetInteractable(IsSmokePlaneSelectionValid());
    UpdateSmokePlaneFlightDistanceLabel();
    UpdateSmokePlaneHighlight();
    UpdateSmokePlanePlayCardButtonText();
    UpdateSmokePlaneStepsPreviewAvailability();

    --a successful source pick should flow straight into target selection, so the player doesn't need to press the
    --"Select Target" button themselves
    if (pickedNewSource) then
        SmokePlaneEndTerritoryClicked();
    end
end

---Starts waiting for the player to click a target territory. Like Circle mode's territory picker, a previous
---target selection (if any) is left untouched - its name/snapshot/highlight keep showing - until the player
---actually picks a new one; it's only replaced at that point, not cleared up-front.
function SmokePlaneEndTerritoryClicked()
    UI.InterceptNextTerritoryClick(SmokePlaneEndTerritoryHandleClick);
    SmokePlaneEndTerritoryInstructionLabel.SetText("");
    SmokePlaneStartTerritoryBtn.SetInteractable(false);
    SmokePlanePlayCardBtn.SetInteractable(false);
    if (SmokePlaneStepsModeBtn ~= nil) then
        SmokePlaneStepsModeBtn.SetInteractable(false);
    end

    if (SmokePlaneEndTerritoryID ~= nil) then
        --a target already exists, so leave the button clickable - pressing it again cancels the pending pick
        --and keeps that existing target, rather than leaving the player stuck waiting for a map click
        SmokePlaneEndTerritoryBtn.SetText("Keep Selection").SetOnClick(SmokePlaneKeepEndSelectionClicked);
    else
        SmokePlaneEndTerritoryBtn.SetInteractable(false);
        SmokePlaneEndTerritoryNameLabel.SetText("Selecting...");
    end

    --show every valid candidate for the new pick immediately, even though the old target (if any) is still held
    --onto underneath in case the player cancels via "Keep Selection"
    UpdateSmokePlaneTargetRangeHighlight();
end

---Cancels the pending target pick (swallowing whatever territory gets clicked next) and keeps whatever target
---already existed before "Select Target" was pressed.
function SmokePlaneKeepEndSelectionClicked()
    UI.InterceptNextTerritoryClick(function() end);
    SmokePlaneEndTerritoryBtn.SetText("Select Target").SetOnClick(SmokePlaneEndTerritoryClicked);
    SmokePlaneStartTerritoryBtn.SetInteractable(true);
    SmokePlanePlayCardBtn.SetInteractable(IsSmokePlaneSelectionValid());
    UpdateSmokePlaneHighlight();
    UpdateSmokePlaneStepsPreviewAvailability();
end

function SmokePlaneEndTerritoryHandleClick(terrDetails)
    if UI.IsDestroyed(SmokePlaneEndTerritoryBtn) then
        -- Dialog was destroyed, so we don't need to intercept the click anymore
        return WL.CancelClickIntercept;
    end
    SmokePlaneEndTerritoryBtn.SetText("Select Target").SetOnClick(SmokePlaneEndTerritoryClicked).SetInteractable(true);
    SmokePlaneStartTerritoryBtn.SetInteractable(true);

    if (terrDetails == nil) then
        --The click request was cancelled - keep whatever target already existed (there's nothing to replace it with)
        SmokePlaneEndTerritoryInstructionLabel.SetText("");
        if (SmokePlaneEndTerritoryID == nil) then
            ClearSmokePlaneEndSnapshot();
        end
    elseif (terrDetails.ID == SmokePlaneStartTerritoryID) then
        SmokePlaneEndTerritoryInstructionLabel.SetText("End territory can't be the same as the start territory").SetColor(ERROR_COLOUR);
    else
        SmokePlaneEndTerritoryID = terrDetails.ID;
        SmokePlaneEndTerritoryName = terrDetails.Name;
        ShowSmokePlaneEndSnapshot(terrDetails.ID, terrDetails.Name);
    end

    SmokePlanePlayCardBtn.SetInteractable(IsSmokePlaneSelectionValid());
    UpdateSmokePlaneFlightDistanceLabel();
    UpdateSmokePlaneHighlight();
    UpdateSmokePlanePlayCardButtonText();
    UpdateSmokePlaneStepsPreviewAvailability();
end

---Refreshes the "Send Smoke Plane" button's text with how many steps the flight will take, provided both a start
---and end territory are currently selected and the flight is within the maximum distance. Recalculated whenever
---either selection changes, same as UpdateSmokePlaneFlightDistanceLabel.
function UpdateSmokePlanePlayCardButtonText()
    local stepCountSuffix = "";
    if (SmokePlaneStartTerritoryID ~= nil and SmokePlaneEndTerritoryID ~= nil and GetSmokePlanePercentOverMaxFlightDistance(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID) == nil) then
        local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
        local path = BuildSmokePlanePath(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID, maxFlightDistance);
        stepCountSuffix = GetSmokePlaneStepCountSuffix(path.TotalLength);
    end

    SmokePlanePlayCardBtn.SetText("Send Smoke Plane" .. stepCountSuffix);
end

---Refreshes the end-territory label with the flight distance check, provided both a start and end territory are
---currently selected. Recalculated whenever either selection changes, so switching the start after already
---picking an end (or vice versa) doesn't leave a stale message showing.
function UpdateSmokePlaneFlightDistanceLabel()
    if (SmokePlaneStartTerritoryID == nil or SmokePlaneEndTerritoryID == nil) then
        return;
    end

    local percentOverMaxFlightDistance = GetSmokePlanePercentOverMaxFlightDistance(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID);
    if (percentOverMaxFlightDistance ~= nil) then
        SmokePlaneEndTerritoryInstructionLabel.SetText(percentOverMaxFlightDistance .. "% > max distance").SetColor(ERROR_COLOUR);
    elseif (IsSmokePlaneFlightUnderMinDistanceBetweenPoints(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID)) then
        SmokePlaneEndTerritoryInstructionLabel.SetText("< min distance between points").SetColor(ERROR_COLOUR);
    else
        SmokePlaneEndTerritoryInstructionLabel.SetText("");
    end
end

---Builds the (already max-distance-clamped) FlightPath between two territories' centerpoints.
---@param startTerritoryID TerritoryID
---@param endTerritoryID TerritoryID
---@param maxFlightDistance number
---@return FlightPath
function BuildSmokePlanePath(startTerritoryID, endTerritoryID, maxFlightDistance)
    local startTd = Game.Map.Territories[startTerritoryID];
    local endTd = Game.Map.Territories[endTerritoryID];
    local path = Flight.NewPolylinePath({
        { X = startTd.MiddlePointX, Y = startTd.MiddlePointY },
        { X = endTd.MiddlePointX, Y = endTd.MiddlePointY },
    });
    return Flight.Clamp(path, maxFlightDistance);
end

---Returns " (N steps)" describing how many turns a Distance-based Steps flight covering totalLength will take, or
---"" if Steps/Distance mode isn't the configured flight style (Instant and Segment-based Steps don't have a
---meaningful "number of steps" to report here). Always at least 2, matching SmokePlaneApplication.FlySmokePlanePath's
---server-side step count so the flight's start and end are never collapsed into a single step.
---@param totalLength number
function GetSmokePlaneStepCountSuffix(totalLength)
    if (not (Mod.Settings.SmokePlaneFlightStyleSteps and Mod.Settings.SmokePlaneStepModeDistance)) then
        return "";
    end

    local maxDistancePerStep = Mod.Settings.SmokePlaneMaxDistancePerStep or 200;
    local stepCount = math.max(2, math.ceil(totalLength / maxDistancePerStep));

    return " (" .. stepCount .. " turns)";
end

---Returns how far (in whole percent) the flight from startTerritoryID to endTerritoryID exceeds
---Mod.Settings.SmokePlaneMaxFlightDistance, or nil if it's within range.
---@param startTerritoryID TerritoryID
---@param endTerritoryID TerritoryID
function GetSmokePlanePercentOverMaxFlightDistance(startTerritoryID, endTerritoryID)
    local startTd = Game.Map.Territories[startTerritoryID];
    local endTd = Game.Map.Territories[endTerritoryID];
    local flightDistance = math.sqrt((endTd.MiddlePointX - startTd.MiddlePointX) ^ 2 + (endTd.MiddlePointY - startTd.MiddlePointY) ^ 2);
    local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;

    if (flightDistance <= maxFlightDistance) then
        return nil;
    end

    return math.max(1, math.floor(((flightDistance / maxFlightDistance) - 1) * 100 + 0.5));
end

---Whether the flight from startTerritoryID to endTerritoryID is shorter than
---Mod.Settings.SmokePlaneMinDistanceBetweenPoints. Only meaningful when Line flight is enabled - Client_
---SaveConfigureUI.lua defaults the setting to 0 otherwise, so this never triggers when it isn't.
---@param startTerritoryID TerritoryID
---@param endTerritoryID TerritoryID
function IsSmokePlaneFlightUnderMinDistanceBetweenPoints(startTerritoryID, endTerritoryID)
    local startTd = Game.Map.Territories[startTerritoryID];
    local endTd = Game.Map.Territories[endTerritoryID];
    local flightDistance = math.sqrt((endTd.MiddlePointX - startTd.MiddlePointX) ^ 2 + (endTd.MiddlePointY - startTd.MiddlePointY) ^ 2);
    return flightDistance < (Mod.Settings.SmokePlaneMinDistanceBetweenPoints or 0);
end

---Filters out any territory in territoryIDs whose centerpoint is closer than minDistance to point.
---@param territoryIDs TerritoryID[]
---@param point Coordinate
---@param minDistance number
---@return TerritoryID[]
function FilterSmokePlaneTerritoriesWithinMinDistance(territoryIDs, point, minDistance)
    if (minDistance <= 0) then return territoryIDs; end

    local filtered = {};
    for _, territoryID in ipairs(territoryIDs) do
        local td = Game.Map.Territories[territoryID];
        local distance = math.sqrt((td.MiddlePointX - point.X) ^ 2 + (td.MiddlePointY - point.Y) ^ 2);
        if (distance >= minDistance) then
            table.insert(filtered, territoryID);
        end
    end
    return filtered;
end

---Whether a source and target are both selected and the flight between them is within the maximum flight
---distance and at least the minimum distance between points.
function IsSmokePlaneSelectionValid()
    return SmokePlaneStartTerritoryID ~= nil
        and SmokePlaneEndTerritoryID ~= nil
        and GetSmokePlanePercentOverMaxFlightDistance(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID) == nil
        and not IsSmokePlaneFlightUnderMinDistanceBetweenPoints(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID);
end

---Highlights the territories within the Smoke Plane's reach: once both a start and end territory have been picked,
---the territories that fall within its line of flight (its Inclusion Generosity used as the "thickness" of the
---line, and its Maximum Flight Distance capping how far along the line is covered); once only a start territory
---has been picked, every territory between the Minimum Distance Per Step and Maximum Flight Distance of it (the
---valid range for an end territory). Clears highlighting if neither is picked yet.
function UpdateSmokePlaneHighlight()
    if (SmokePlaneStartTerritoryID == nil) then
        Game.HighlightTerritories({});
        return;
    end

    if (SmokePlaneEndTerritoryID == nil) then
        UpdateSmokePlaneTargetRangeHighlight();
        return;
    end

    local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
    local inclusionGenerosity = Mod.Settings.SmokePlaneInclusionGenerosity or 50;
    local path = BuildSmokePlanePath(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID, maxFlightDistance);
    local coveredTerritories = Flight.GetTerritoriesAlongPath(Game, path, inclusionGenerosity);
    Game.HighlightTerritories(coveredTerritories);
end

---Highlights every valid candidate for the end territory (within Minimum Distance Per Step and Maximum Flight
---Distance of the current source), regardless of whatever end territory is currently stored - used both when no
---end territory has been picked yet, and while "Select Target"/"Keep Selection" is awaiting a new pick (so the
---player can see their options immediately, even though the old target is still held onto in case they cancel).
function UpdateSmokePlaneTargetRangeHighlight()
    local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
    local startTd = Game.Map.Territories[SmokePlaneStartTerritoryID];
    local startPoint = { X = startTd.MiddlePointX, Y = startTd.MiddlePointY };
    local territoriesWithinRange = Flight.GetTerritoriesNearPoints(Game, { startPoint, startPoint }, maxFlightDistance);
    territoriesWithinRange = FilterSmokePlaneTerritoriesWithinMinDistance(territoriesWithinRange, startPoint, Mod.Settings.SmokePlaneMinDistanceBetweenPoints or 0);
    Game.HighlightTerritories(territoriesWithinRange);
end

---Highlights whichever mode (Line, Circle or Path) is currently active, delegating to that mode's own highlight
---logic. Used to restore the normal highlight once a step preview is dismissed.
function UpdateSmokePlaneSelectedModeHighlight()
    if (SmokePlaneSelectedFlightMode == SmokePlaneFlightMode.Circle) then
        UpdateSmokePlaneCircleHighlight();
    elseif (SmokePlaneSelectedFlightMode == SmokePlaneFlightMode.Path) then
        UpdateSmokePlanePathHighlight();
    else
        UpdateSmokePlaneHighlight();
    end
end

---@class SmokePlaneStepPreview
---@field Territories TerritoryID[] # territories covered by the flight during this step

---Computes, for whichever mode (Line, Circle or Path) is currently active, every step a Steps flight (either
---Distance-based or Segment-based) will take - a client-side replay of the same Flight.NewProgress/Flight.Advance
---stepping SmokePlaneApplication.FlySmokePlaneCircle/FlySmokePlanePath use server-side, against a throwaway
---FlightProgress so nothing here touches Mod.PrivateGameData.
---@return SmokePlaneStepPreview[]
function ComputeSmokePlaneStepsPreview()
    local path;
    if (SmokePlaneSelectedFlightMode == SmokePlaneFlightMode.Circle) then
        if (SmokePlaneCircleTerritoryID == nil) then return {}; end
        path = BuildSmokePlaneCirclePath(SmokePlaneCircleTerritoryID, GetSmokePlaneCircleRadius(), SmokePlaneCircleDirection, SmokePlaneCircleStartPositionIndex);
    elseif (SmokePlaneSelectedFlightMode == SmokePlaneFlightMode.Path) then
        if (not IsSmokePlanePathSelectionValid()) then return {}; end
        local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
        path = BuildSmokePlanePathPath(maxFlightDistance);
    else
        if (SmokePlaneStartTerritoryID == nil or SmokePlaneEndTerritoryID == nil) then return {}; end
        local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
        path = BuildSmokePlanePath(SmokePlaneStartTerritoryID, SmokePlaneEndTerritoryID, maxFlightDistance);
    end

    local inclusionGenerosity = Mod.Settings.SmokePlaneInclusionGenerosity or 50;
    local stepDistance;
    if (Mod.Settings.SmokePlaneStepModeSegment) then
        local flightSteps = Mod.Settings.SmokePlaneFlightSteps or 5;
        stepDistance = path.TotalLength / flightSteps;
    else
        local maxDistancePerStep = Mod.Settings.SmokePlaneMaxDistancePerStep or 200;
        stepDistance = Flight.ComputeStepDistance(path.TotalLength, maxDistancePerStep);
    end

    local progress = Flight.NewProgress(path, stepDistance);
    local steps = {};
    while (progress.DistanceCovered < progress.Path.TotalLength) do
        local result = Flight.Advance(progress);
        table.insert(steps, {
            Territories = Flight.GetTerritoriesNearPoints(Game, result.Points, inclusionGenerosity),
        });
    end

    return steps;
end

---(Re)builds the <-/Show Plane/-> row in SmokePlaneStepsRowParent, or destroys it if SmokePlaneStepsRowShown
---is false. There's no show/hide primitive in the mod UI library, so toggling this row's visibility means
---destroying and recreating it.
function RebuildSmokePlaneStepsRow()
    if (SmokePlaneStepsPreviewRow ~= nil) then
        UI.Destroy(SmokePlaneStepsPreviewRow);
        SmokePlaneStepsPreviewRow = nil;
    end

    if (not SmokePlaneStepsRowShown) then return; end

    SmokePlaneStepsPreviewRow = UI.CreateHorizontalLayoutGroup(SmokePlaneStepsRowParent).SetFlexibleWidth(1);
    SmokePlaneStepsPreviousBtn = UI.CreateButton(SmokePlaneStepsPreviewRow)
        .SetText("<-")
        .SetInteractable(false)
        .SetOnClick(SmokePlaneStepsPreviousClicked)
        .SetPreferredWidth(50)
        .SetFlexibleWidth(0);

    SmokePlaneStepsLabel = UI.CreateLabel(SmokePlaneStepsPreviewRow)
        .SetFlexibleWidth(1)
        .SetAlignment(WL.TextAlignmentOptions.Center);

    SmokePlaneStepsNextBtn = UI.CreateButton(SmokePlaneStepsPreviewRow)
        .SetText("->")
        .SetInteractable(false)
        .SetOnClick(SmokePlaneStepsNextClicked)
        .SetPreferredWidth(50)
        .SetFlexibleWidth(0);
end

---Recomputes the step preview (if the steps row is currently shown) or clears it (if not), and refreshes the
---highlight to match. Called whenever the current mode's selection changes, so a stale preview is never left
---showing after something that would change it.
function RefreshSmokePlaneStepsPreview()
    SmokePlaneStepsPreview = nil;
    SmokePlaneStepsPreviewIndex = nil;

    if (not SmokePlaneStepsRowShown) then return; end

    local preview = ComputeSmokePlaneStepsPreview();
    if (#preview == 0) then
        --nothing to preview (e.g. a degenerate 0-length path) - close the row rather than show an empty one
        SmokePlaneStepsRowShown = false;
        RebuildSmokePlaneStepsRow();
        UpdateSmokePlaneDialogSize();
        UpdateSmokePlaneSelectedModeHighlight();
        return;
    end

    SmokePlaneStepsPreview = preview;
    SmokePlaneStepsPreviewIndex = 1;
    UpdateSmokePlaneStepsPreviewDisplay();
end

---Enables the Steps icon button only when the current mode has a valid selection (both a source and target for
---Line, a center territory for Circle, or 2+ territories within max distance for Path), and closes the steps row
---if the selection just became invalid.
function UpdateSmokePlaneStepsPreviewAvailability()
    local selectionValid;
    if (SmokePlaneSelectedFlightMode == SmokePlaneFlightMode.Circle) then
        selectionValid = SmokePlaneCircleTerritoryID ~= nil;
    elseif (SmokePlaneSelectedFlightMode == SmokePlaneFlightMode.Path) then
        selectionValid = IsSmokePlanePathSelectionValid();
    else
        selectionValid = IsSmokePlaneSelectionValid();
    end

    if (SmokePlaneStepsModeBtn ~= nil) then
        SmokePlaneStepsModeBtn.SetInteractable(selectionValid);
    end

    if (not selectionValid and SmokePlaneStepsRowShown) then
        SmokePlaneStepsRowShown = false;
        RebuildSmokePlaneStepsRow();
        UpdateSmokePlaneDialogSize();
    end

    RefreshSmokePlaneStepsPreview();
end

---Toggles the steps row (and the step-preview mode it drives) on/off.
function SmokePlaneStepsModeClicked()
    SmokePlaneStepsRowShown = not SmokePlaneStepsRowShown;
    RebuildSmokePlaneStepsRow();
    RefreshSmokePlaneStepsPreview();
    UpdateSmokePlaneDialogSize();

    if (not SmokePlaneStepsRowShown) then
        UpdateSmokePlaneSelectedModeHighlight();
    end
end

---Highlights the currently-selected preview step's full corridor of territories, and shows which step of the
---flight it is.
function UpdateSmokePlaneStepsPreviewDisplay()
    local step = SmokePlaneStepsPreview[SmokePlaneStepsPreviewIndex];
    Game.HighlightTerritories(step.Territories);

    SmokePlaneStepsLabel.SetText("Turn " .. SmokePlaneStepsPreviewIndex .. " of " .. #SmokePlaneStepsPreview);
    SmokePlaneStepsPreviousBtn.SetInteractable(SmokePlaneStepsPreviewIndex > 1);
    SmokePlaneStepsNextBtn.SetInteractable(SmokePlaneStepsPreviewIndex < #SmokePlaneStepsPreview);
end

function SmokePlaneStepsPreviousClicked()
    if (SmokePlaneStepsPreviewIndex <= 1) then return; end
    SmokePlaneStepsPreviewIndex = SmokePlaneStepsPreviewIndex - 1;
    UpdateSmokePlaneStepsPreviewDisplay();
end

function SmokePlaneStepsNextClicked()
    if (SmokePlaneStepsPreviewIndex >= #SmokePlaneStepsPreview) then return; end
    SmokePlaneStepsPreviewIndex = SmokePlaneStepsPreviewIndex + 1;
    UpdateSmokePlaneStepsPreviewDisplay();
end

----------------------------------------------------------------------------------------------------------------------
-- Circle mode: pick a single center territory, flies a full loop around it from the chosen start position.
-- Supports whichever flight style (Instant, Distance-based Steps, Segment-based Steps) is configured in the
-- mod's settings, same as Line mode.
----------------------------------------------------------------------------------------------------------------------

---@param parent UIObject
---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM)
function Create_SmokePlaneCircleMode_UI(parent, playCard)
    --reset to the defaults every time Circle mode's content is (re)built
    SmokePlaneCircleDirection = 1;
    SmokePlaneCircleStartPositionIndex = 1;

    local topRow = UI.CreateHorizontalLayoutGroup(parent).SetFlexibleWidth(1);

    SmokePlaneCircleTerritoryBtn = UI.CreateButton(topRow)
        .SetText("Select Territory")
        .SetOnClick(SmokePlaneCircleTerritoryClicked)
        .SetPreferredWidth(150)
        .SetPreferredHeight(30) --fixed so a stale wrapped-text measurement can't make it two lines tall
        .SetFlexibleWidth(0.5);

    SmokePlaneCircleDirectionBtn = UI.CreateButton(topRow)
        .SetText("Clockwise")
        .SetColor(BUTTON_COLOURS.LightBlue)
        .SetOnClick(SmokePlaneCircleDirectionClicked)
        .SetPreferredWidth(150)
        .SetPreferredHeight(30)
        .SetFlexibleWidth(0.5);

    SmokePlaneCircleInstructionLabel = UI.CreateLabel(parent).SetText("");

    --Territory snapshots (the actual shape of the selected territory) don't exist in app versions below
    --SNAPSHOT_AND_ICON_MIN_VERSION, so only the name label still works there
    local displayRow = UI.CreateHorizontalLayoutGroup(parent).SetFlexibleWidth(1);
    local circleColumn = UI.CreateVerticalLayoutGroup(displayRow)
        .SetPreferredWidth(120)
        .SetFlexibleWidth(0.5)
        .SetCenter(true);
    SmokePlaneCircleTerritorySnapshot = nil;
    SmokePlaneCircleTerritorySnapshotVert = nil;
    if (WL.IsVersionOrHigher(SNAPSHOT_AND_ICON_MIN_VERSION)) then
        SmokePlaneCircleTerritorySnapshotVert = UI.CreateVerticalLayoutGroup(circleColumn).SetCenter(true).SetPreferredHeight(60); --fixed height so the row doesn't resize when the snapshot appears
    end
    SmokePlaneCircleTerritoryNameLabel = UI.CreateLabel(circleColumn).SetText(" ").SetAlignment(WL.TextAlignmentOptions.Center);

    local startPositionColumn = UI.CreateVerticalLayoutGroup(displayRow)
        .SetFlexibleWidth(0.5)
        .SetCenter(true);
    SmokePlaneCircleStartPositionBtn = UI.CreateButton(startPositionColumn)
        .SetIcon(SMOKE_PLANE_CIRCLE_START_POSITIONS[SmokePlaneCircleStartPositionIndex].Icon)
        .SetText("")
        .SetColor(BUTTON_COLOURS.LightBlue)
        .SetIconPreferredWidth(55)
        .SetIconPreferredHeight(55)
        .SetOnClick(SmokePlaneCircleStartPositionClicked)
        .SetPreferredWidth(60)
        .SetPreferredHeight(60)
        .SetFlexibleWidth(0);

    UI.CreateLabel(startPositionColumn)
        .SetText("Starting Position")
        .SetColor(GRAY_COLOURS.TextDarker)
        .SetAlignment(WL.TextAlignmentOptions.Center);

    local radiusRow = UI.CreateHorizontalLayoutGroup(parent).SetFlexibleWidth(1);
    UI.CreateLabel(radiusRow).SetText("Radius").SetPreferredWidth(80);
    local maxRadius = math.floor(GetSmokePlaneMaxCircleRadius());
    SmokePlaneCircleRadiusInput = UI.CreateNumberInputField(radiusRow)
        .SetSliderMinValue(SMOKE_PLANE_MIN_CIRCLE_RADIUS)
        .SetSliderMaxValue(maxRadius)
        .SetValue(maxRadius)
        .SetFlexibleWidth(1);

    SmokePlaneCircleRefreshBtn = UI.CreateButton(radiusRow)
        .SetIcon("Refresh.png")
        .SetText("")
        .SetIconPreferredWidth(30)
        .SetIconPreferredHeight(30)
        .SetOnClick(SmokePlaneCircleRefreshClicked)
        .SetPreferredWidth(40)
        .SetFlexibleWidth(0);

    SmokePlaneCirclePlayCardBtn = UI.CreateButton(parent)
        .SetText("Send Smoke Plane")
        .SetInteractable(false)
        .SetColor(BUTTON_COLOURS.DarkGreen)
        .SetFlexibleWidth(1)
        .SetOnClick(function() SmokePlaneSendCircleModeClicked(playCard); end);

    SmokePlaneStepsRowParent = parent;
    RebuildSmokePlaneStepsRow();

    SmokePlaneCircleTerritoryClicked();
end

---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM)
function SmokePlaneSendCircleModeClicked(playCard)
    if (SmokePlaneCircleTerritoryID == nil) then
        SmokePlaneCircleInstructionLabel.SetText("You must select a territory first").SetColor(ERROR_COLOUR);
        return;
    end

    local centerTd = Game.Map.Territories[SmokePlaneCircleTerritoryID];
    local radius = GetSmokePlaneCircleRadius();
    local jumpToSpot = WL.RectangleVM.Create(centerTd.MiddlePointX - radius, centerTd.MiddlePointY - radius, centerTd.MiddlePointX + radius, centerTd.MiddlePointY + radius);
    local modData = "FlySmokePlaneCircle_" .. SmokePlaneCircleTerritoryID .. "_" .. radius .. "_" .. SmokePlaneCircleDirection .. "_" .. SmokePlaneCircleStartPositionIndex;
    local message = "Flies a Smoke Plane in a circle around " .. SmokePlaneCircleTerritoryName;

    if (playCard(message, modData, WL.TurnPhase.SpyingCards, {}, jumpToSpot)) then
        Close();
    end
end

--SetTerritoryIDs rejects an empty list, so the snapshot is destroyed to clear it and recreated on the next selection
function ClearSmokePlaneCircleSnapshot()
    SmokePlaneCircleTerritoryNameLabel.SetText(" ");
    if (SmokePlaneCircleTerritorySnapshot == nil) then return; end
    UI.Destroy(SmokePlaneCircleTerritorySnapshot);
    SmokePlaneCircleTerritorySnapshot = nil;
end

function ShowSmokePlaneCircleSnapshot(terrID, name)
    SmokePlaneCircleTerritoryNameLabel.SetText(name);
    if (SmokePlaneCircleTerritorySnapshotVert == nil) then return; end
    if (SmokePlaneCircleTerritorySnapshot == nil) then
        SmokePlaneCircleTerritorySnapshot = UI.CreateSnapshot(SmokePlaneCircleTerritorySnapshotVert).SetPreferredWidth(60).SetPreferredHeight(60);
    end
    SmokePlaneCircleTerritorySnapshot.SetTerritoryIDs({ terrID });
end

---Starts waiting for the player to click a territory. Unlike the start/end territory pickers in Line mode, the
---previous selection (if any) is left untouched - its name/snapshot/highlight keep showing - until the player
---actually picks a new one; it's only replaced at that point, not cleared up-front.
function SmokePlaneCircleTerritoryClicked()
    UI.InterceptNextTerritoryClick(SmokePlaneCircleTerritoryHandleClick);
    SmokePlaneCircleInstructionLabel.SetText("");
    SmokePlaneCirclePlayCardBtn.SetInteractable(false);
    SmokePlaneCircleRadiusInput.SetInteractable(false);
    SmokePlaneCircleRefreshBtn.SetInteractable(false);
    if (SmokePlaneStepsModeBtn ~= nil) then
        SmokePlaneStepsModeBtn.SetInteractable(false);
    end
    SmokePlaneCircleDirectionBtn.SetInteractable(false);
    SmokePlaneCircleStartPositionBtn.SetInteractable(false);

    if (SmokePlaneCircleTerritoryID ~= nil) then
        --a selection already exists, so leave the button clickable - pressing it again cancels the pending pick
        --and keeps that existing selection, rather than leaving the player stuck waiting for a map click
        SmokePlaneCircleTerritoryBtn.SetText("Keep Selection").SetOnClick(SmokePlaneCircleKeepSelectionClicked);
    else
        SmokePlaneCircleTerritoryBtn.SetInteractable(false);
        SmokePlaneCircleTerritoryNameLabel.SetText("Selecting...");
    end
end

---Cancels the pending territory pick (swallowing whatever territory gets clicked next) and keeps whatever
---selection already existed before "Select Territory" was pressed.
function SmokePlaneCircleKeepSelectionClicked()
    UI.InterceptNextTerritoryClick(function() end);
    SmokePlaneCircleTerritoryBtn.SetText("Select Territory").SetOnClick(SmokePlaneCircleTerritoryClicked);
    SmokePlaneCirclePlayCardBtn.SetInteractable(SmokePlaneCircleTerritoryID ~= nil);
    SmokePlaneCircleRadiusInput.SetInteractable(true);
    SmokePlaneCircleRefreshBtn.SetInteractable(true);
    SmokePlaneCircleDirectionBtn.SetInteractable(true);
    SmokePlaneCircleStartPositionBtn.SetInteractable(true);
    UpdateSmokePlaneStepsPreviewAvailability();
end

function SmokePlaneCircleTerritoryHandleClick(terrDetails)
    if UI.IsDestroyed(SmokePlaneCircleTerritoryBtn) then
        -- Dialog was destroyed, so we don't need to intercept the click anymore
        return WL.CancelClickIntercept;
    end
    SmokePlaneCircleTerritoryBtn.SetText("Select Territory").SetOnClick(SmokePlaneCircleTerritoryClicked).SetInteractable(true);
    SmokePlaneCircleRadiusInput.SetInteractable(true);
    SmokePlaneCircleRefreshBtn.SetInteractable(true);
    SmokePlaneCircleDirectionBtn.SetInteractable(true);
    SmokePlaneCircleStartPositionBtn.SetInteractable(true);

    if (terrDetails == nil) then
        --The click request was cancelled - keep whatever selection already existed (there's nothing to replace it with)
        SmokePlaneCircleInstructionLabel.SetText("");
        if (SmokePlaneCircleTerritoryID == nil) then
            ClearSmokePlaneCircleSnapshot();
        end
    else
        SmokePlaneCircleInstructionLabel.SetText("");
        SmokePlaneCircleTerritoryID = terrDetails.ID;
        SmokePlaneCircleTerritoryName = terrDetails.Name;
        ShowSmokePlaneCircleSnapshot(terrDetails.ID, terrDetails.Name);
    end

    SmokePlaneCirclePlayCardBtn.SetInteractable(SmokePlaneCircleTerritoryID ~= nil);
    UpdateSmokePlaneCircleHighlight();
    UpdateSmokePlaneCirclePlayCardButtonText();
    UpdateSmokePlaneStepsPreviewAvailability();
end

---Refreshes the Circle highlight and invalidates any step preview in progress (it's now stale, since Refresh
---implies the radius changed).
function SmokePlaneCircleRefreshClicked()
    UpdateSmokePlaneStepsPreviewAvailability();
    UpdateSmokePlaneCircleHighlight();
    UpdateSmokePlaneCirclePlayCardButtonText();
end

---Refreshes the "Send Smoke Plane" button's text with how many steps the flight will take, provided a center
---territory is currently selected. Recalculated whenever the territory or radius changes.
function UpdateSmokePlaneCirclePlayCardButtonText()
    local stepCountSuffix = "";
    if (SmokePlaneCircleTerritoryID ~= nil) then
        local path = BuildSmokePlaneCirclePath(SmokePlaneCircleTerritoryID, GetSmokePlaneCircleRadius(), SmokePlaneCircleDirection, SmokePlaneCircleStartPositionIndex);
        stepCountSuffix = GetSmokePlaneStepCountSuffix(path.TotalLength);
    end

    SmokePlaneCirclePlayCardBtn.SetText("Send Smoke Plane" .. stepCountSuffix);
end

---Toggles between Clockwise and Anticlockwise - the button's own text always names the direction it's currently
---set to.
function SmokePlaneCircleDirectionClicked()
    if (SmokePlaneCircleDirection == 1) then
        SmokePlaneCircleDirection = -1;
        SmokePlaneCircleDirectionBtn.SetText("Anticlockwise");
    else
        SmokePlaneCircleDirection = 1;
        SmokePlaneCircleDirectionBtn.SetText("Clockwise");
    end

    --flipping direction invalidates any step preview in progress (it's now stale)
    UpdateSmokePlaneStepsPreviewAvailability();
end

---Moves the start position one step around the loop in the current direction, and highlights where the plane starts.
function SmokePlaneCircleStartPositionClicked()
    local positionCount = #SMOKE_PLANE_CIRCLE_START_POSITIONS;
    SmokePlaneCircleStartPositionIndex = (SmokePlaneCircleStartPositionIndex - 1 + SmokePlaneCircleDirection) % positionCount + 1;
    SmokePlaneCircleStartPositionBtn.SetIcon(SMOKE_PLANE_CIRCLE_START_POSITIONS[SmokePlaneCircleStartPositionIndex].Icon);

    UpdateSmokePlaneStepsPreviewAvailability();
    UpdateSmokePlaneCirclePlayCardButtonText();

    if (SmokePlaneCircleTerritoryID == nil) then return; end
    local path = BuildSmokePlaneCirclePath(SmokePlaneCircleTerritoryID, GetSmokePlaneCircleRadius(), SmokePlaneCircleDirection, SmokePlaneCircleStartPositionIndex);
    local startPoint = Flight.PointAt(path, 0);
    Game.HighlightTerritories({ Flight.FindNearestTerritory(Game, startPoint.X, startPoint.Y) });
end

---The largest radius the loop can be: Maximum Flight Distance is treated as the loop's total circumference, so
---this is the radius at which the loop's circumference exactly equals it.
---@return number
function GetSmokePlaneMaxCircleRadius()
    local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
    return maxFlightDistance / (2 * math.pi);
end

---The radius input's value, clamped to the allowed range.
---@return number
function GetSmokePlaneCircleRadius()
    return math.max(SMOKE_PLANE_MIN_CIRCLE_RADIUS, math.min(SmokePlaneCircleRadiusInput.GetValue(), GetSmokePlaneMaxCircleRadius()));
end

---Builds the loop FlightPath for Circle mode.
---@param centerTerritoryID TerritoryID
---@param radius number
---@param direction number # +1 (Clockwise) or -1 (Anticlockwise)
---@param startPositionIndex integer # Index into SMOKE_PLANE_CIRCLE_START_POSITIONS
---@return FlightPath
function BuildSmokePlaneCirclePath(centerTerritoryID, radius, direction, startPositionIndex)
    local centerTd = Game.Map.Territories[centerTerritoryID];
    return Flight.NewLoopPath(centerTd.MiddlePointX, centerTd.MiddlePointY, radius, GetSmokePlaneCircleStartAngle(startPositionIndex), direction);
end

---Highlights the territories within Inclusion Generosity of the full loop (at the player's chosen radius and
---direction) around the selected center territory. Clears highlighting if no center territory is picked yet.
function UpdateSmokePlaneCircleHighlight()
    if (SmokePlaneCircleTerritoryID == nil) then
        Game.HighlightTerritories({});
        return;
    end

    local inclusionGenerosity = Mod.Settings.SmokePlaneInclusionGenerosity or 50;
    local path = BuildSmokePlaneCirclePath(SmokePlaneCircleTerritoryID, GetSmokePlaneCircleRadius(), SmokePlaneCircleDirection, SmokePlaneCircleStartPositionIndex);
    local coveredTerritories = Flight.GetTerritoriesAlongPath(Game, path, inclusionGenerosity);
    Game.HighlightTerritories(coveredTerritories);
end

----------------------------------------------------------------------------------------------------------------------
-- Path mode: pick any number (2+) of territories, flies the straight-leg route through them in order. Supports
-- whichever flight style (Instant, Distance-based Steps, Segment-based Steps) is configured in the mod's settings,
-- same as Line mode. Deliberately simple UI for now - a plain text list of waypoints, add-to-end/remove-last/clear
-- only (no reordering, no per-waypoint snapshots).
----------------------------------------------------------------------------------------------------------------------

---@param parent UIObject
---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM)
function Create_SmokePlanePathMode_UI(parent, playCard)
    SmokePlanePathAddBtn = UI.CreateButton(parent)
        .SetText("Add Territories")
        .SetOnClick(SmokePlanePathAddTerritoryClicked)
        .SetFlexibleWidth(1);

    SmokePlanePathInstructionLabel = UI.CreateLabel(parent).SetText("");
    SmokePlanePathWaypointsLabel = UI.CreateLabel(parent).SetText("No territories selected yet");

    local actionsRow = UI.CreateHorizontalLayoutGroup(parent).SetFlexibleWidth(1);
    SmokePlanePathRemoveLastBtn = UI.CreateButton(actionsRow)
        .SetText("Remove Last")
        .SetInteractable(false)
        .SetOnClick(SmokePlanePathRemoveLastClicked)
        .SetFlexibleWidth(0.5);

    SmokePlanePathClearBtn = UI.CreateButton(actionsRow)
        .SetText("Clear")
        .SetInteractable(false)
        .SetOnClick(SmokePlanePathClearClicked)
        .SetFlexibleWidth(0.5);

    SmokePlanePathPlayCardBtn = UI.CreateButton(parent)
        .SetText("Send Smoke Plane")
        .SetInteractable(false)
        .SetColor(BUTTON_COLOURS.DarkGreen)
        .SetFlexibleWidth(1)
        .SetOnClick(function() SmokePlaneSendPathModeClicked(playCard); end);

    SmokePlaneStepsRowParent = parent;
    RebuildSmokePlaneStepsRow();

    UpdateSmokePlanePathHighlight();
end

---@param playCard fun(orderListMessage: string, modData: string, turnPhase: EnumTurnPhase, annotations: table<TerritoryID, TerritoryAnnotation>, viewSpot: RectangleVM)
function SmokePlaneSendPathModeClicked(playCard)
    if (#SmokePlanePathWaypoints < 2) then
        SmokePlanePathInstructionLabel.SetText("You must select at least two territories").SetColor(ERROR_COLOUR);
        return;
    end

    local percentOverMaxFlightDistance = GetSmokePlanePathPercentOverMaxFlightDistance();
    if (percentOverMaxFlightDistance ~= nil) then
        SmokePlanePathInstructionLabel.SetText("That flight is " .. percentOverMaxFlightDistance .. "% past the maximum flight distance - remove a territory or choose a shorter route").SetColor(ERROR_COLOUR);
        return;
    end

    local firstTd = Game.Map.Territories[SmokePlanePathWaypoints[1].ID];
    local lastTd = Game.Map.Territories[SmokePlanePathWaypoints[#SmokePlanePathWaypoints].ID];
    local jumpToSpot = WL.RectangleVM.Create(firstTd.MiddlePointX, firstTd.MiddlePointY, lastTd.MiddlePointX, lastTd.MiddlePointY);

    local ids = {};
    for _, waypoint in ipairs(SmokePlanePathWaypoints) do
        table.insert(ids, waypoint.ID);
    end
    local modData = "FlySmokePlanePath_" .. table.concat(ids, "_");
    local message = "Flies a Smoke Plane along a path through " .. #SmokePlanePathWaypoints .. " territories";

    if (playCard(message, modData, WL.TurnPhase.SpyingCards, {}, jumpToSpot)) then
        Close();
    end
end

---Toggles "adding territories" mode on/off. While on, each territory the player clicks is appended to the route
---and the picker immediately re-arms itself for the next one, so the player can keep clicking territory after
---territory until they're happy, then press the button again (now reading "Adding Territories") to stop.
function SmokePlanePathAddTerritoryClicked()
    if (SmokePlaneAddingPathTerritories) then
        SmokePlanePathStopAddingTerritories();
        return;
    end

    SmokePlaneAddingPathTerritories = true;
    SmokePlanePathAddBtn.SetText("Adding Territories");
    UI.InterceptNextTerritoryClick(SmokePlanePathAddTerritoryHandleClick);
    SmokePlanePathRemoveLastBtn.SetInteractable(false);
    SmokePlanePathClearBtn.SetInteractable(false);
    SmokePlanePathPlayCardBtn.SetInteractable(false);
    if (SmokePlaneStepsModeBtn ~= nil) then
        SmokePlaneStepsModeBtn.SetInteractable(false);
    end

    UpdateSmokePlanePathNextTerritoryRangeHighlight();
end

---Exits "adding territories" mode: swallows whatever territory the player clicks next (there's no way to
---un-register a pending UI.InterceptNextTerritoryClick, only overwrite it), restores the Add button, and
---refreshes everything that was frozen while adding.
function SmokePlanePathStopAddingTerritories()
    SmokePlaneAddingPathTerritories = false;
    UI.InterceptNextTerritoryClick(function() end);
    SmokePlanePathAddBtn.SetText("Add Territories");
    UpdateSmokePlanePathDisplay();
    UpdateSmokePlanePathHighlight();
    UpdateSmokePlaneStepsPreviewAvailability();
end

function SmokePlanePathAddTerritoryHandleClick(terrDetails)
    if UI.IsDestroyed(SmokePlanePathAddBtn) then
        -- Dialog was destroyed, so we don't need to intercept the click anymore
        return WL.CancelClickIntercept;
    end

    if (terrDetails == nil) then
        --The click request was cancelled - stop adding rather than leaving the picker silently armed
        SmokePlanePathStopAddingTerritories();
        return;
    end

    if (#SmokePlanePathWaypoints > 0) then
        local lastTd = Game.Map.Territories[SmokePlanePathWaypoints[#SmokePlanePathWaypoints].ID];
        local newTd = Game.Map.Territories[terrDetails.ID];
        local distance = math.sqrt((newTd.MiddlePointX - lastTd.MiddlePointX) ^ 2 + (newTd.MiddlePointY - lastTd.MiddlePointY) ^ 2);
        local minDistanceBetweenPoints = Mod.Settings.SmokePlaneMinDistanceBetweenPoints or 0;
        if (distance < minDistanceBetweenPoints) then
            SmokePlanePathInstructionLabel.SetText("That territory is too close - it must be at least " .. minDistanceBetweenPoints .. " away from " .. SmokePlanePathWaypoints[#SmokePlanePathWaypoints].Name).SetColor(ERROR_COLOUR);
            UI.InterceptNextTerritoryClick(SmokePlanePathAddTerritoryHandleClick);
            return;
        end
    end

    table.insert(SmokePlanePathWaypoints, { ID = terrDetails.ID, Name = terrDetails.Name });
    UpdateSmokePlanePathDisplay();
    UpdateSmokePlanePathNextTerritoryRangeHighlight();

    --still adding - re-arm the intercept for the next territory instead of stopping
    UI.InterceptNextTerritoryClick(SmokePlanePathAddTerritoryHandleClick);
end

function SmokePlanePathRemoveLastClicked()
    table.remove(SmokePlanePathWaypoints);
    UpdateSmokePlanePathDisplay();
    UpdateSmokePlanePathHighlight();
    UpdateSmokePlaneStepsPreviewAvailability();
end

function SmokePlanePathClearClicked()
    SmokePlanePathWaypoints = {};
    UpdateSmokePlanePathDisplay();
    UpdateSmokePlanePathHighlight();
    UpdateSmokePlaneStepsPreviewAvailability();
end

---Refreshes the waypoints list label, the Remove Last/Clear/Send button interactability, and the instruction
---label. Called whenever the waypoint list changes.
function UpdateSmokePlanePathDisplay()
    if (#SmokePlanePathWaypoints == 0) then
        SmokePlanePathWaypointsLabel.SetText("No territories selected yet");
    else
        local names = {};
        for _, waypoint in ipairs(SmokePlanePathWaypoints) do
            table.insert(names, waypoint.Name);
        end
        SmokePlanePathWaypointsLabel.SetText(table.concat(names, " -> "));
    end

    SmokePlanePathRemoveLastBtn.SetInteractable(#SmokePlanePathWaypoints > 0);
    SmokePlanePathClearBtn.SetInteractable(#SmokePlanePathWaypoints > 0);
    SmokePlanePathPlayCardBtn.SetInteractable(IsSmokePlanePathSelectionValid());
    UpdateSmokePlanePathInstructionLabel();
end

---Refreshes the instruction label with the flight distance check (or a prompt for one more territory), provided
---at least one territory is selected. Recalculated whenever the waypoint list changes.
function UpdateSmokePlanePathInstructionLabel()
    local percentOverMaxFlightDistance = GetSmokePlanePathPercentOverMaxFlightDistance();
    if (percentOverMaxFlightDistance ~= nil) then
        SmokePlanePathInstructionLabel.SetText(percentOverMaxFlightDistance .. "% > max distance").SetColor(ERROR_COLOUR);
    elseif (#SmokePlanePathWaypoints == 1) then
        SmokePlanePathInstructionLabel.SetText("Add at least one more territory");
    else
        SmokePlanePathInstructionLabel.SetText("");
    end
end

---Builds the (already max-distance-clamped) FlightPath through every waypoint's centerpoint, in order.
---@param maxFlightDistance number
---@return FlightPath
function BuildSmokePlanePathPath(maxFlightDistance)
    local waypoints = {};
    for _, waypoint in ipairs(SmokePlanePathWaypoints) do
        local td = Game.Map.Territories[waypoint.ID];
        table.insert(waypoints, { X = td.MiddlePointX, Y = td.MiddlePointY });
    end
    return Flight.Clamp(Flight.NewPolylinePath(waypoints), maxFlightDistance);
end

---Returns how far (in whole percent, minimum 1) the route through every waypoint exceeds
---Mod.Settings.SmokePlaneMaxFlightDistance, or nil if it's within range or fewer than 2 waypoints are selected.
---Sums the straight-line distance between each consecutive pair of waypoints.
---@return number
function GetSmokePlanePathTotalDistance()
    local totalDistance = 0;
    for i = 2, #SmokePlanePathWaypoints do
        local a = Game.Map.Territories[SmokePlanePathWaypoints[i - 1].ID];
        local b = Game.Map.Territories[SmokePlanePathWaypoints[i].ID];
        totalDistance = totalDistance + math.sqrt((b.MiddlePointX - a.MiddlePointX) ^ 2 + (b.MiddlePointY - a.MiddlePointY) ^ 2);
    end
    return totalDistance;
end

function GetSmokePlanePathPercentOverMaxFlightDistance()
    if (#SmokePlanePathWaypoints < 2) then return nil; end

    local totalDistance = GetSmokePlanePathTotalDistance();
    local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
    if (totalDistance <= maxFlightDistance) then return nil; end

    return math.max(1, math.floor(((totalDistance / maxFlightDistance) - 1) * 100 + 0.5));
end

---Whether at least two territories are selected and the route through them is within the maximum flight distance.
function IsSmokePlanePathSelectionValid()
    return #SmokePlanePathWaypoints >= 2 and GetSmokePlanePathPercentOverMaxFlightDistance() == nil;
end

---Highlights the territories within the Smoke Plane's reach: with 2+ waypoints, the territories along the route
---(clamped to Maximum Flight Distance); with exactly 1, every territory within Maximum Flight Distance of it (the
---valid range for the next waypoint). Clears highlighting if no waypoints are selected yet.
function UpdateSmokePlanePathHighlight()
    local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;

    if (#SmokePlanePathWaypoints == 0) then
        Game.HighlightTerritories({});
        return;
    end

    if (#SmokePlanePathWaypoints == 1) then
        local td = Game.Map.Territories[SmokePlanePathWaypoints[1].ID];
        local point = { X = td.MiddlePointX, Y = td.MiddlePointY };
        Game.HighlightTerritories(Flight.GetTerritoriesNearPoints(Game, { point, point }, maxFlightDistance));
        return;
    end

    local inclusionGenerosity = Mod.Settings.SmokePlaneInclusionGenerosity or 50;
    local path = BuildSmokePlanePathPath(maxFlightDistance);
    local coveredTerritories = Flight.GetTerritoriesAlongPath(Game, path, inclusionGenerosity);
    Game.HighlightTerritories(coveredTerritories);
end

---Highlights every territory within reach of the next waypoint pick: the remaining flight distance (Maximum
---Flight Distance minus whatever's already been used by the route so far) around the last selected waypoint.
---Used while "Add Territory" is awaiting a click, so the player can see how far they're still allowed to go.
function UpdateSmokePlanePathNextTerritoryRangeHighlight()
    if (#SmokePlanePathWaypoints == 0) then
        Game.HighlightTerritories({});
        return;
    end

    local maxFlightDistance = Mod.Settings.SmokePlaneMaxFlightDistance or 300;
    local remainingDistance = math.max(0, maxFlightDistance - GetSmokePlanePathTotalDistance());
    local lastTd = Game.Map.Territories[SmokePlanePathWaypoints[#SmokePlanePathWaypoints].ID];
    local point = { X = lastTd.MiddlePointX, Y = lastTd.MiddlePointY };
    local territoriesWithinRange = Flight.GetTerritoriesNearPoints(Game, { point, point }, remainingDistance);
    territoriesWithinRange = FilterSmokePlaneTerritoriesWithinMinDistance(territoriesWithinRange, point, Mod.Settings.SmokePlaneMinDistanceBetweenPoints or 0);
    Game.HighlightTerritories(territoriesWithinRange);
end
