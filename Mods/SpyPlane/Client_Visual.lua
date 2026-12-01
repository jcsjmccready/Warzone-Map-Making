require("Utilities");

require("Visuals.Visuals");
require("Visuals.Group");
require("Visuals.Vertex");
require("Visuals.VertexArray");
require("Visuals.2D.Rectangle");
require("Visuals.2D.Triangle");

local PLANE_VISUAL_SIZE = 12;
local PLANE_VISUAL_SPEED_UNITS_PER_SECOND = 400;
local PLANE_VISUAL_MIN_DURATION_MS = 1500;
local PLANE_VISUAL_MAX_DURATION_MS = 10000;
local PLANE_VISUAL_COLOR = "#222222";
local PLANE_VISUAL_OUTLINE_PADDING = 2;
local PLANE_VISUAL_LOOP_SEGMENTS = 16;
local SPY_PLANE_STEP_POINTS_MATCH_EPSILON = 0.01;

---Perceived brightness (0-255) of a "#RRGGBB" hex color, via the standard luminance weighting.
---@param hexColor string
---@return number
function GetSpyPlaneColorBrightness(hexColor)
    local r = tonumber(hexColor:sub(2, 3), 16) or 0;
    local g = tonumber(hexColor:sub(4, 5), 16) or 0;
    local b = tonumber(hexColor:sub(6, 7), 16) or 0;
    return 0.299 * r + 0.587 * g + 0.114 * b;
end

---Black for a bright (upper-half brightness) body color, white for a dark one, so the outline always contrasts
---against the body instead of always being white.
---@param bodyColor string # "#RRGGBB"
---@return string
function GetSpyPlaneOutlineColor(bodyColor)
    return (GetSpyPlaneColorBrightness(bodyColor) > 127.5) and "#000000" or "#FFFFFF";
end

---Heading (in degrees) of the vector (dx, dy), for Visuals:RotateZ - same quadrant-corrected
---atan approach Visuals.2D.Arrow's own direction logic uses.
---@param dx number
---@param dy number
---@return number
function GetSpyPlaneHeadingDegrees(dx, dy)
    if (dx == 0) then return (dy >= 0) and 90 or -90; end

    local degrees = math.atan(dy / dx) / math.pi * 180;
    if (dx < 0) then degrees = degrees + 180; end
    return degrees;
end

---Builds the raw pieces of a simple glider-shaped plane silhouette (fuselage + pointed nose + main wing + tail
---wing), facing +X by default so Client_Visual can rotate the assembled group to the flight's heading before
---animating it along that direction. padding grows each piece outward by a fixed amount on every side (around
---its own center, not the shape's origin) - used to build a uniformly larger copy behind the normal-size body
---for an outline effect. A multiplicative scale would instead grow the long dimensions far more than the thin
---ones, leaving the outline visible only at the wingtips/nose/tail and not along the long straight edges.
---@param padding number? # Defaults to 0
---@return VisualObject[]
function CreateSpyPlaneVisualShapeParts(padding)
    padding = padding or 0;

    local fuselageLength = PLANE_VISUAL_SIZE * 5;
    local fuselageChord = PLANE_VISUAL_SIZE * 0.3 * 1.7;
    local noseLength = PLANE_VISUAL_SIZE * 0.5;
    local noseBaseX = fuselageLength / 2 + padding;

    local wingSpan = PLANE_VISUAL_SIZE * 6;
    local wingChord = PLANE_VISUAL_SIZE * 0.6;
    local wingOffsetX = PLANE_VISUAL_SIZE * 0.2;

    local tailSpan = PLANE_VISUAL_SIZE * 2;
    local tailChord = PLANE_VISUAL_SIZE * 0.4;
    local tailOffsetX = -PLANE_VISUAL_SIZE * 2;

    return {
        Rectangle:Create(fuselageLength + 2 * padding, fuselageChord + 2 * padding),
        --base flush with the (padded) fuselage end, tip extended outward by padding too
        Triangle:Create(Vertex(noseBaseX, fuselageChord / 2 + padding), Vertex(noseBaseX, -(fuselageChord / 2 + padding)), Vertex(noseBaseX + noseLength + padding, 0)),
        Rectangle:Create(wingChord + 2 * padding, wingSpan + 2 * padding):MoveX(wingOffsetX),
        Rectangle:Create(tailChord + 2 * padding, tailSpan + 2 * padding):MoveX(tailOffsetX),
    };
end

---Builds the plane visual: a uniformly padded copy of the silhouette behind the normal-size body (colored
---bodyColor, defaulting to PLANE_VISUAL_COLOR), so the larger copy's edges peek out from behind as an outline.
---The outline is black or white, whichever contrasts with bodyColor - see GetSpyPlaneOutlineColor.
---@param bodyColor string? # "#RRGGBB", defaults to PLANE_VISUAL_COLOR
---@return Group
function CreateSpyPlaneVisualShape(bodyColor)
    bodyColor = bodyColor or PLANE_VISUAL_COLOR;

    local outlineParts = CreateSpyPlaneVisualShapeParts(PLANE_VISUAL_OUTLINE_PADDING);
    for _, part in ipairs(outlineParts) do part:SetColor(GetSpyPlaneOutlineColor(bodyColor)); end

    local bodyParts = CreateSpyPlaneVisualShapeParts();
    for _, part in ipairs(bodyParts) do part:SetColor(bodyColor); end

    local plane = Group:Create();
    plane:Add(table.unpack(outlineParts));
    plane:Add(table.unpack(bodyParts));
    return plane;
end

---The playing player's own color (as set in the lobby), or nil if unavailable (e.g. a Neutral-played order).
---@param game GameClientHook
---@param playerID PlayerID
---@return string? # "#RRGGBB"
function GetSpyPlanePlayerColor(game, playerID)
    local player = game.Game.Players[playerID];
    return (player ~= nil) and player.Color.HtmlColor or nil;
end

---Finishes building the visual: wires up the plane's (already-transformed/animated) triangles, vertices and
---colors, anchored at (anchorX, anchorY).
---@param visual Visual
---@param plane Group
---@param anchorX number
---@param anchorY number
---@param frames VisualFrame[]
---@param durationMs number
function ApplySpyPlaneVisual(visual, plane, anchorX, anchorY, frames, durationMs)
    visual.SetTriangles(plane:GetTriangles())
        .SetAnchorPoint(anchorX, anchorY)
        .SetVertices(plane:GetVertices())
        .SetColors(plane:GetColors())
        .SetDuration(durationMs)
        .SetFrames(frames);
end

---Total length (sum of consecutive segment lengths) of an ordered list of points.
---@param points FlightPoint[]
---@return number
function GetSpyPlanePathLength(points)
    local length = 0;
    for i = 2, #points do
        length = length + math.sqrt((points[i].X - points[i - 1].X) ^ 2 + (points[i].Y - points[i - 1].Y) ^ 2);
    end
    return length;
end

---Duration (ms) to animate a path of the given length at PLANE_VISUAL_SPEED_UNITS_PER_SECOND, clamped to the
---Visual API's own [1, 10000] range so a very short or very long flight doesn't look instant or unbearably slow.
---@param pathLength number
---@return number
function GetSpyPlaneAnimationDurationMs(pathLength)
    local durationMs = pathLength / PLANE_VISUAL_SPEED_UNITS_PER_SECOND * 1000;
    return math.min(PLANE_VISUAL_MAX_DURATION_MS, math.max(PLANE_VISUAL_MIN_DURATION_MS, durationMs));
end

---Finds this turn's recorded sampled points (SpyPlanePlayerGameData.CurrentTurnFlightStepPoints) for the step
---whose two endpoints match spot's corners, if any. Falls back harmlessly to nil when this player's own flight
---data doesn't have a matching entry - e.g. viewing another player's event, or scrolling back through an earlier
---turn's history after this turn's data has moved on - in which case the caller draws a straight chord instead.
---@param spot RectangleVM
---@return FlightPoint[]?
function FindSpyPlaneMatchingStepPoints(spot)
    local stepPointsList = Mod.PlayerGameData.CurrentTurnFlightStepPoints;
    if (stepPointsList == nil) then return nil; end

    for _, points in ipairs(stepPointsList) do
        local first = points[1];
        local last = points[#points];
        if (math.abs(first.X - spot.Left) < SPY_PLANE_STEP_POINTS_MATCH_EPSILON
            and math.abs(first.Y - spot.Top) < SPY_PLANE_STEP_POINTS_MATCH_EPSILON
            and math.abs(last.X - spot.Right) < SPY_PLANE_STEP_POINTS_MATCH_EPSILON
            and math.abs(last.Y - spot.Bottom) < SPY_PLANE_STEP_POINTS_MATCH_EPSILON) then
            return points;
        end
    end
    return nil;
end

---Animates the plane flying through an ordered list of real-world points (at least 2), reorienting at each
---segment so it noses along whatever curve the points trace - used both for a straight Instant Line/Path flight's
---two endpoints and for a Steps flight's real per-step sampled points (see FindSpyPlaneMatchingStepPoints), which
---may bend partway through a single step's animation (e.g. a Circle step's points sample its true arc). The shape
---is rebuilt and rotated fresh for every frame - unlike a single straight segment, the heading isn't constant
---across the whole animation.
---@param visual Visual
---@param points FlightPoint[] # At least 2, in travel order
---@param bodyColor string? # "#RRGGBB"
function AnimateSpyPlaneAlongPoints(visual, points, bodyColor)
    local anchorX, anchorY = points[1].X, points[1].Y;
    local segmentCount = #points - 1;

    local frames = {};
    for i, point in ipairs(points) do
        local segmentIndex = math.min(i, segmentCount);
        local segmentStart = points[segmentIndex];
        local segmentEnd = points[segmentIndex + 1];
        local heading = GetSpyPlaneHeadingDegrees(segmentEnd.X - segmentStart.X, segmentEnd.Y - segmentStart.Y);

        local plane = CreateSpyPlaneVisualShape(bodyColor);
        plane:RevolveZ(heading);

        local offsetX = point.X - anchorX;
        local offsetY = point.Y - anchorY;
        local frameVertices = VertexArray();
        for _, v in ipairs(plane:GetVertices()) do
            frameVertices:Add(Vertex(v[1] + offsetX, v[2] + offsetY, v[3]));
        end

        table.insert(frames, { t = (i - 1) / segmentCount, Vertices = frameVertices, Colors = plane:GetColors() });
    end

    local durationMs = GetSpyPlaneAnimationDurationMs(GetSpyPlanePathLength(points));
    ApplySpyPlaneVisual(visual, CreateSpyPlaneVisualShape(bodyColor), anchorX, anchorY, frames, durationMs);
end

---Animates the plane flying a full loop - used for an Instant Circle flight, whose single event only carries the
---loop's bounding square (JumpToActionSpotOpt was built as center +/- radius on both axes, from which the
---center and radius can be recovered, but not the direction, which isn't carried by the event at all - always
---animated clockwise starting at the top, matching Application.lua's starting angle). Sampled into
---PLANE_VISUAL_LOOP_SEGMENTS straight sub-segments and handed to AnimateSpyPlaneAlongPoints, so the plane
---reorients around the loop instead of holding a single fixed heading.
---@param visual Visual
---@param spot RectangleVM
---@param bodyColor string? # "#RRGGBB"
function AnimateSpyPlaneLoopFlight(visual, spot, bodyColor)
    local centerX = (spot.Left + spot.Right) / 2;
    local centerY = (spot.Top + spot.Bottom) / 2;
    local radius = (spot.Right - spot.Left) / 2;

    local points = {};
    for i = 0, PLANE_VISUAL_LOOP_SEGMENTS do
        local angle = -math.pi / 2 + (i / PLANE_VISUAL_LOOP_SEGMENTS) * 2 * math.pi;
        table.insert(points, { X = centerX + math.cos(angle) * radius, Y = centerY + math.sin(angle) * radius });
    end

    AnimateSpyPlaneAlongPoints(visual, points, bodyColor);
end

---Client_Visual hook
---@param game GameClientHook
---@param order GameOrder # Currently only GameOrderEvent's are passed, but that might change
---@param visual Visual
function Client_Visual(game, order, visual)
    if (order.proxyType ~= 'GameOrderEvent') then return; end
    ---@cast order GameOrderEvent

    local spot = order.JumpToActionSpotOpt;
    if (spot == nil) then return; end

    local isInstant = Mod.Settings.SpyPlaneFlightStyleInstant == true;

    --the main "Flies a Spy Plane..." event only matches what's revealed this turn on an Instant flight (on Steps
    --it's covered by the first step's own "continues its flight" event instead) - and for Circle specifically,
    --that main event's JumpToActionSpotOpt is the loop's bounding square, not a single segment, so it needs the
    --full-loop animation instead of the point-to-point one
    local isStepSegment = order.Message == "Spy Plane continues its flight";
    local isInstantCircleFlight = isInstant and startsWith(order.Message, "Flies a Spy Plane in a circle around");
    local isInstantStraightFlight = isInstant and not isInstantCircleFlight and startsWith(order.Message, "Flies a Spy Plane");

    local bodyColor = GetSpyPlanePlayerColor(game, order.PlayerID);
    if (isStepSegment) then
        local points = FindSpyPlaneMatchingStepPoints(spot) or { { X = spot.Left, Y = spot.Top }, { X = spot.Right, Y = spot.Bottom } };
        AnimateSpyPlaneAlongPoints(visual, points, bodyColor);
    elseif (isInstantStraightFlight) then
        AnimateSpyPlaneAlongPoints(visual, { { X = spot.Left, Y = spot.Top }, { X = spot.Right, Y = spot.Bottom } }, bodyColor);
    elseif (isInstantCircleFlight) then
        AnimateSpyPlaneLoopFlight(visual, spot, bodyColor);
    end
end
