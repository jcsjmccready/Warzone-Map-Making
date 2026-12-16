require("Utilities");

require("Visuals.Visuals");
require("Visuals.Group");
require("Visuals.Vertex");
require("Visuals.VertexArray");
require("Visuals.2D.Rectangle");
require("Visuals.2D.Ellips");

local PLANE_VISUAL_SIZE = 12;
local PLANE_VISUAL_SPEED_UNITS_PER_SECOND = 400;
local PLANE_VISUAL_MIN_DURATION_MS = 1500;
local PLANE_VISUAL_MAX_DURATION_MS = 10000;
local PLANE_VISUAL_COLOR = "#222222";
local PLANE_VISUAL_OUTLINE_PADDING = 2;

---Perceived brightness (0-255) of a "#RRGGBB" hex color, via the standard luminance weighting.
---@param hexColor string
---@return number
function GetSmokePlaneColorBrightness(hexColor)
    local r = tonumber(hexColor:sub(2, 3), 16) or 0;
    local g = tonumber(hexColor:sub(4, 5), 16) or 0;
    local b = tonumber(hexColor:sub(6, 7), 16) or 0;
    return 0.299 * r + 0.587 * g + 0.114 * b;
end

---Black for a bright (upper-half brightness) body color, white for a dark one, so the outline always contrasts
---against the body instead of always being white.
---@param bodyColor string # "#RRGGBB"
---@return string
function GetSmokePlaneOutlineColor(bodyColor)
    return (GetSmokePlaneColorBrightness(bodyColor) > 127.5) and "#000000" or "#FFFFFF";
end

---Heading (in degrees) of the vector (dx, dy), for Visuals:RotateZ - same quadrant-corrected
---atan approach Visuals.2D.Arrow's own direction logic uses.
---@param dx number
---@param dy number
---@return number
function GetSmokePlaneHeadingDegrees(dx, dy)
    if (dx == 0) then return (dy >= 0) and 90 or -90; end

    local degrees = math.atan(dy / dx) / math.pi * 180;
    if (dx < 0) then degrees = degrees + 180; end
    return degrees;
end

---Builds a simple glider-shaped plane silhouette facing +X by default so Client_Visual can rotate the group.
---@param padding number? # Defaults to 0
---@return VisualObject[]
function CreateSmokePlaneVisualShapeParts(padding)
    padding = padding or 0;

    local fuselageLength = PLANE_VISUAL_SIZE * 5;
    local fuselageChord = PLANE_VISUAL_SIZE * 0.3 * 1.7;
    local noseLength = PLANE_VISUAL_SIZE * 0.5;
    local noseBaseX = fuselageLength / 2 + padding;
    local noseRoundingPoints = 5;

    local wingSpan = PLANE_VISUAL_SIZE * 6;
    local wingChord = PLANE_VISUAL_SIZE * 0.6;
    local wingOffsetX = PLANE_VISUAL_SIZE * 0.2;

    local tailSpan = PLANE_VISUAL_SIZE * 2;
    local tailChord = PLANE_VISUAL_SIZE * 0.4;
    local tailOffsetX = -PLANE_VISUAL_SIZE * 2;

    return {
        Rectangle:Create(fuselageLength + 2 * padding, fuselageChord + 2 * padding),
        --rounded nose: a half-ellipse fan with noseRoundingPoints points along its curve. noseBaseX already shifted forward by padding to stay flush with the padded fuselage end, which
        --alone pushes the tip outward by padding too - so rx only needs noseLength, not noseLength + padding,
        --or the tip would end up twice as far out as the rest of the outline
        Ellips:Create(noseRoundingPoints - 1, noseLength, fuselageChord / 2 + padding, 0.5):MoveX(noseBaseX),
        Rectangle:Create(wingChord + 2 * padding, wingSpan + 2 * padding):MoveX(wingOffsetX),
        Rectangle:Create(tailChord + 2 * padding, tailSpan + 2 * padding):MoveX(tailOffsetX),
    };
end

---@param bodyColor string? # "#RRGGBB", defaults to PLANE_VISUAL_COLOR
---@return Group
function CreateSmokePlaneVisualShape(bodyColor)
    bodyColor = bodyColor or PLANE_VISUAL_COLOR;

    local outlineParts = CreateSmokePlaneVisualShapeParts(PLANE_VISUAL_OUTLINE_PADDING);
    for _, part in ipairs(outlineParts) do part:SetColor(GetSmokePlaneOutlineColor(bodyColor)); end

    local bodyParts = CreateSmokePlaneVisualShapeParts();
    for _, part in ipairs(bodyParts) do part:SetColor(bodyColor); end

    local plane = Group:Create();
    plane:Add(table.unpack(outlineParts));
    plane:Add(table.unpack(bodyParts));
    return plane;
end

---@param game GameClientHook
---@param playerID PlayerID
---@return string? # "#RRGGBB"
function GetSmokePlanePlayerColor(game, playerID)
    local player = game.Game.Players[playerID];
    return (player ~= nil) and player.Color.HtmlColor or nil;
end

---@param visual Visual
---@param plane Group
---@param anchorX number
---@param anchorY number
---@param frames VisualFrame[]
---@param durationMs number
function ApplySmokePlaneVisual(visual, plane, anchorX, anchorY, frames, durationMs)
    visual.SetTriangles(plane:GetTriangles())
        .SetAnchorPoint(anchorX, anchorY)
        .SetDuration(durationMs)
        .SetFrames(frames);
end

---@param points Coordinate[]
---@return number
function GetSmokePlanePathLength(points)
    local length = 0;
    for i = 2, #points do
        length = length + math.sqrt((points[i].X - points[i - 1].X) ^ 2 + (points[i].Y - points[i - 1].Y) ^ 2);
    end
    return length;
end

---@param pathLength number
---@return number
function GetSmokePlaneAnimationDurationMs(pathLength)
    local durationMs = pathLength / PLANE_VISUAL_SPEED_UNITS_PER_SECOND * 1000;
    return math.min(PLANE_VISUAL_MAX_DURATION_MS, math.max(PLANE_VISUAL_MIN_DURATION_MS, durationMs));
end

---Animates the plane through an ordered list of points reorienting to follow the path.
---The shape is rebuilt and rotated fresh for every frame
---@param visual Visual
---@param points Coordinate[] # At least 2, in travel order
---@param bodyColor string? # "#RRGGBB"
function AnimateSmokePlaneAlongPoints(visual, points, bodyColor)
    local anchorX, anchorY = points[1].X, points[1].Y;
    local segmentCount = #points - 1;

    local frames = {};
    for i, point in ipairs(points) do
        local segmentIndex = math.min(i, segmentCount);
        local segmentStart = points[segmentIndex];
        local segmentEnd = points[segmentIndex + 1];
        local heading = GetSmokePlaneHeadingDegrees(segmentEnd.X - segmentStart.X, segmentEnd.Y - segmentStart.Y);

        local plane = CreateSmokePlaneVisualShape(bodyColor);
        plane:RevolveZ(heading);

        local offsetX = point.X - anchorX;
        local offsetY = point.Y - anchorY;
        local frameVertices = VertexArray();
        for _, v in ipairs(plane:GetVertices()) do
            frameVertices:Add(Vertex(v[1] + offsetX, v[2] + offsetY, v[3]));
        end

        table.insert(frames, { t = (i - 1) / segmentCount, Vertices = frameVertices, Colors = plane:GetColors() });
    end

    local durationMs = GetSmokePlaneAnimationDurationMs(GetSmokePlanePathLength(points));
    ApplySmokePlaneVisual(visual, CreateSmokePlaneVisualShape(bodyColor), anchorX, anchorY, frames, durationMs);
end

---Client_Visual hook
---@param game GameClientHook
---@param order GameOrder
---@param visual Visual
function Client_Visual(game, order, visual)
    if (order.proxyType ~= 'GameOrderCustom') then return; end
    ---@cast order GameOrderCustom

    local isSmokePlaneMovement = order.Message == "Smoke Plane continues its flight"
        or order.Message == "Smoke Plane Destroyed"
        or startsWith(order.Message, "Flies a Smoke Plane");
    if (not isSmokePlaneMovement) then return; end

    local points = DecodeSmokePlanePoints(order.Payload);
    if (#points < 2) then return; end

    local bodyColor = GetSmokePlanePlayerColor(game, order.PlayerID);
    AnimateSmokePlaneAlongPoints(visual, points, bodyColor);
end
