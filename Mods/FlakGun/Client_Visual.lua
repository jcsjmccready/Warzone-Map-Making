require("Visuals.Visuals");
require("Visuals.Vertex");
require("Visuals.Group");
require("Visuals.Gradient.RGBA");

--phase boundaries, as fractions of FLAK_BURST_DURATION_MS
local FLAK_BURST_DURATION_MS = 2000;
local FLAK_STAR_PEAK_FRACTION = 0.04; -- star reaches full size, then fades
local FLAK_FLASH_END_FRACTION = 0.1; -- star gone, small puff appears
local FLAK_PUFF_GROWTH_END_FRACTION = 0.49;
local FLAK_PUFF_HOLD_END_FRACTION = 0.6;
local FLAK_STREAK_START_FRACTION = FLAK_FLASH_END_FRACTION;
local FLAK_STREAK_END_FRACTION = FLAK_STREAK_START_FRACTION + 0.8;
local FLAK_BURST_KEYFRAME_TIMES = { 0, 0.04, 0.1, 0.113, 0.126, 0.139, 0.152, 0.178, 0.22, 0.25, 0.28, 0.31, 0.34, 0.37, 0.4, 0.45, 0.49, 0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8, 0.9, 1 }; -- must include every phase boundary
local FLAK_BURST_REST_FRACTION = FLAK_PUFF_GROWTH_END_FRACTION; -- puff at full size with streaks still visible

local FLAK_STAR_SPIKE_COUNT = 8;
local FLAK_STAR_RADIUS = 16;
local FLAK_STAR_INNER_RADIUS_FRACTION = 0.5; -- valley radius, as a fraction of the tips'
local FLAK_STAR_INITIAL_SCALE = 0.6;
local FLAK_STAR_COLOR = RGBA(255, 255, 255, 255);

local FLAK_PUFF_BLOB_DETAIL = 72; -- perimeter points
local FLAK_PUFF_MAX_RADIUS = 25.6;
local FLAK_PUFF_INITIAL_RADIUS_FRACTION = 0.35;
local FLAK_PUFF_DISSIPATED_RADIUS_FRACTION = 0.6;
local FLAK_PUFF_GROWTH_FALLOFF = 12; -- higher = faster initial burst, sharper slowdown
local FLAK_PUFF_INITIAL_LAYER_DARKEN_SCALE = 0.2; -- fraction of each layer's DarkenAmount applied when the puff appears
local FLAK_PUFF_INITIAL_COLOR = RGBA(255, 255, 255, 255);
local FLAK_PUFF_SMOKE_COLOR = RGBA(140, 140, 155, 255);
local FLAK_PUFF_DISSIPATED_COLOR = RGBA(60, 60, 72, 255);

local FLAK_PUFF_INITIAL_OUTLINE = {
	Waves = {
		{ Frequency = 3, Amplitude = 0.06, Phase = 1.0 },
		{ Frequency = 5, Amplitude = 0.03, Phase = 3.0 },
	},
	Lumps = {},
};
local FLAK_PUFF_FULL_OUTLINE = {
	Waves = {
		{ Frequency = 4, Amplitude = 0.1, Phase = 0.4 },
		{ Frequency = 5, Amplitude = 0.05, Phase = 2.3 },
		{ Frequency = 6, Amplitude = 0.035, Phase = 4.1 },
		{ Frequency = 4, Amplitude = 0.075, Phase = 5.9 },
	},
	Lumps = { -- in the gap between the right and top main lumps
		{ Angle = -30, Width = 11, Amplitude = 0.1 },
		{ Angle = -60, Width = 11, Amplitude = 0.1 },
	},
};
local FLAK_PUFF_DISSIPATING_OUTLINE = {
	Waves = {
		{ Frequency = 3, Amplitude = 0.11, Phase = 2.0 },
		{ Frequency = 5, Amplitude = 0.07, Phase = 0.8 },
		{ Frequency = 7, Amplitude = 0.03, Phase = 4.4 },
	},
	Lumps = {},
};

--drawn in order; the outermost starts hidden behind the middle one
local FLAK_PUFF_LAYERS = {
	{ InitialScale = 0.9, FullScale = 1, DarkenAmount = 60 },
	{ InitialScale = 0.9, FullScale = 0.9, DarkenAmount = 30 },
	{ InitialScale = 0.65, FullScale = 0.7, DarkenAmount = 0 },
};

local FLAK_STREAK_TRAVEL_UNIT = 32;
local FLAK_STREAK_TAIL_LAG = 0.4; -- tail's travel, as a fraction of the head's
local FLAK_STREAK_GRAVITY_DROP = 20; -- how far a streak's head has fallen by the end of its lifetime
local FLAK_STREAK_ORIGIN_Y = -12; -- vertical shift of every streak relative to the puff's centre, y down
local FLAK_STREAK_FADE_START = 0.5; -- fraction of a streak's lifetime before it fades
local FLAK_STREAK_TAIL_START_COLOR = RGBA(255, 220, 80, 255); -- deep yellow
local FLAK_STREAK_TAIL_END_COLOR = RGBA(130, 40, 5, 255); -- dark burnt orange
local FLAK_STREAK_HEAD_START_COLOR = RGBA(255, 250, 210, 255); -- white-yellow
local FLAK_STREAK_HEAD_END_COLOR = RGBA(130, 95, 10, 255); -- dark mustard
local FLAK_STREAK_COLOR_SHIFT_SPAN = 0.55; -- fraction of a streak's lifetime its colour shift takes
--weighted downward as if the burst tilts toward the camera: long streaks fan out below, shorter ones above
local FLAK_STREAKS = {
	{ Angle = -95, StartRadius = 22, Offset = 0, Travel = 1.1, Width = 2, ColorDelay = 0 },
	{ Angle = -125, StartRadius = 24, Offset = 0, Travel = 0.9, Width = 1.5, ColorDelay = 0.3 },
	{ Angle = -150, StartRadius = 26, Offset = 0, Travel = 0.8, Width = 1.5, ColorDelay = 0.2 },
	{ Angle = -65, StartRadius = 24, Offset = 0, Travel = 0.8, Width = 1.5, ColorDelay = 0.35 },
	{ Angle = -35, StartRadius = 26, Offset = 0, Travel = 0.9, Width = 1.5, ColorDelay = 0.15 },
	{ Angle = 35, StartRadius = 24, Offset = 0, Travel = 1.0, Width = 2, ColorDelay = 0.25 },
	{ Angle = 60, StartRadius = 26, Offset = 0, Travel = 1.3, Width = 2, ColorDelay = 0.1 },
	{ Angle = 72, StartRadius = 26, Offset = 4, Travel = 1.6, Width = 2, ColorDelay = 0.4 },
	{ Angle = 88, StartRadius = 20, Offset = 0, Travel = 1.7, Width = 2, ColorDelay = 0.05 },
	{ Angle = 95, StartRadius = 22, Offset = -6, Travel = 1.9, Width = 2.5, ColorDelay = 0.2 },
	{ Angle = 108, StartRadius = 26, Offset = 0, Travel = 1.6, Width = 2, ColorDelay = 0.3 },
	{ Angle = 132, StartRadius = 24, Offset = 0, Travel = 1.8, Width = 2, ColorDelay = 0.15 },
	{ Angle = 145, StartRadius = 20, Offset = 4, Travel = 2.0, Width = 2.5, ColorDelay = 0.05 },
	{ Angle = 158, StartRadius = 22, Offset = 0, Travel = 1.6, Width = 2, ColorDelay = 0.25 },
	--coming toward the camera: short and over the face of the puff
	{ Angle = -160, StartRadius = 8, Offset = 0, Travel = 0.35, Width = 2, ColorDelay = 0.1 },
	{ Angle = -80, StartRadius = 10, Offset = 0, Travel = 0.3, Width = 1.5, ColorDelay = 0.3 },
	{ Angle = 10, StartRadius = 12, Offset = 0, Travel = 0.35, Width = 2, ColorDelay = 0 },
	{ Angle = 100, StartRadius = 14, Offset = 0, Travel = 0.3, Width = 1.5, ColorDelay = 0.2 },
};

---@class FlakPuffWave # One sine wave perturbing the puff's radius by angle
---@field Frequency integer # bumps per full circle
---@field Amplitude number # fraction of the base radius
---@field Phase number # radians

---@class FlakPuffLump # One localized bulge on the puff's outline
---@field Angle number # degrees, y down
---@field Width number # degrees
---@field Amplitude number # fraction of the base radius

---@class FlakPuffOutline
---@field Waves FlakPuffWave[]
---@field Lumps FlakPuffLump[]

---@class FlakPuffLayer
---@field InitialScale number # fraction of the puff's radius when it appears
---@field FullScale number # fraction of the puff's radius when fully grown
---@field DarkenAmount number # subtracted from each RGB channel

---@class FlakPuffShape # An outline part-way through morphing into another
---@field From FlakPuffOutline
---@field To FlakPuffOutline
---@field Blend number # 0-1

---@class FlakStreak
---@field Angle number # degrees, y down
---@field StartRadius number # distance from the centre the streak starts at
---@field Offset number # sideways shift of the streak's line, perpendicular to Angle
---@field Travel number # head's travel, as a multiple of FLAK_STREAK_TRAVEL_UNIT
---@field Width number
---@field ColorDelay number # fraction of the streak's lifetime before its colour starts shifting

---Finds the territory carrying this event's "Flak" annotation.
---@param order GameOrderEvent
---@return TerritoryID | nil
local function FindFlakGunTargetTerritoryID(order)
	local annotations = order.TerritoryAnnotationsOpt;
	if (annotations == nil) then return nil; end

	for territoryID, annotation in pairs(annotations) do
		if (annotation.Message == "Flak") then return territoryID; end
	end
	return nil;
end

---@param a number
---@param b number
---@param t number # 0-1, clamped
---@return number
local function Lerp(a, b, t)
	t = math.max(0, math.min(1, t));
	return a + (b - a) * t;
end

---@param value number
---@return number
local function Clamp01(value)
	return math.max(0, math.min(1, value));
end

---@param t number
---@return number
local function EaseOutQuad(t)
	return 1 - (1 - t) ^ 2;
end

---Integral of a rate falling off as 1 / (1 + falloff * t)^2, normalized to 0-1.
---@param t number
---@param falloff number
---@return number
local function EaseOutInverseSquare(t, falloff)
	return (1 + falloff) * t / (1 + falloff * t);
end

---@param value number
---@return number
local function ClampColorChannel(value)
	return math.max(0, math.min(255, value));
end

---@param color RGBAObject
---@param amount number # added to each RGB channel
---@return RGBAObject
local function AdjustBrightness(color, amount)
	return RGBA(
		ClampColorChannel(color[1] + amount),
		ClampColorChannel(color[2] + amount),
		ClampColorChannel(color[3] + amount),
		color[4]
	);
end

---@param from RGBAObject
---@param to RGBAObject
---@param t number # 0-1, clamped
---@param alpha number
---@return RGBAObject
local function LerpColorWithAlpha(from, to, t, alpha)
	return RGBA(Lerp(from[1], to[1], t), Lerp(from[2], to[2], t), Lerp(from[3], to[3], t), alpha);
end

---@param color RGBAObject
---@param alpha number
---@return RGBAObject
local function WithAlpha(color, alpha)
	return RGBA(color[1], color[2], color[3], alpha);
end

---@param t number
---@return number growthT # eased
---@return number dissipateT
---@return number darkenT # 0-1, how far the puff has darkened from its initial brightness
local function GetFlakPuffPhaseProgress(t)
	local growthT = Clamp01((t - FLAK_FLASH_END_FRACTION) / (FLAK_PUFF_GROWTH_END_FRACTION - FLAK_FLASH_END_FRACTION));
	local dissipateT = Clamp01((t - FLAK_PUFF_HOLD_END_FRACTION) / (1 - FLAK_PUFF_HOLD_END_FRACTION));
	return EaseOutInverseSquare(growthT, FLAK_PUFF_GROWTH_FALLOFF), dissipateT, EaseOutQuad(growthT);
end

---@param t number
---@return number
local function GetFlakStarRadius(t)
	return FLAK_STAR_RADIUS * Lerp(FLAK_STAR_INITIAL_SCALE, 1, t / FLAK_STAR_PEAK_FRACTION);
end

---@param t number
---@return RGBAObject
local function GetFlakStarColor(t)
	local fadeT = (t - FLAK_STAR_PEAK_FRACTION) / (FLAK_FLASH_END_FRACTION - FLAK_STAR_PEAK_FRACTION);
	return WithAlpha(FLAK_STAR_COLOR, Lerp(FLAK_STAR_COLOR[4], 0, fadeT));
end

---@param t number
---@param growthT number
---@param dissipateT number
---@return number
local function GetFlakPuffRadius(t, growthT, dissipateT)
	if (t < FLAK_FLASH_END_FRACTION) then return 0; end

	local grownRadius = FLAK_PUFF_MAX_RADIUS * Lerp(FLAK_PUFF_INITIAL_RADIUS_FRACTION, 1, growthT);
	return grownRadius * Lerp(1, FLAK_PUFF_DISSIPATED_RADIUS_FRACTION, dissipateT);
end

---@param darkenT number
---@param dissipateT number
---@return RGBAObject
local function GetFlakPuffColor(darkenT, dissipateT)
	if (dissipateT > 0) then
		return LerpColorWithAlpha(FLAK_PUFF_SMOKE_COLOR, FLAK_PUFF_DISSIPATED_COLOR, dissipateT, Lerp(255, 0, dissipateT));
	end
	return LerpColorWithAlpha(FLAK_PUFF_INITIAL_COLOR, FLAK_PUFF_SMOKE_COLOR, darkenT, 255);
end

---@param growthT number
---@param dissipateT number
---@return FlakPuffShape
local function GetFlakPuffShape(growthT, dissipateT)
	if (dissipateT > 0) then
		return { From = FLAK_PUFF_FULL_OUTLINE, To = FLAK_PUFF_DISSIPATING_OUTLINE, Blend = dissipateT };
	end
	return { From = FLAK_PUFF_INITIAL_OUTLINE, To = FLAK_PUFF_FULL_OUTLINE, Blend = growthT };
end

---@param a number # radians
---@param b number # radians
---@return number # signed difference wrapped to [-pi, pi]
local function GetAngleDifference(a, b)
	local difference = (a - b) % (2 * math.pi);
	if (difference > math.pi) then difference = difference - 2 * math.pi; end
	return difference;
end

---@param outline FlakPuffOutline
---@param angle number # radians
---@return number # radius multiplier
local function GetOutlineMultiplierAtAngle(outline, angle)
	local multiplier = 1;
	for _, wave in ipairs(outline.Waves) do
		multiplier = multiplier + wave.Amplitude * math.cos(wave.Frequency * angle + wave.Phase);
	end
	for _, lump in ipairs(outline.Lumps) do
		local distance = GetAngleDifference(angle, math.rad(lump.Angle)) / math.rad(lump.Width);
		multiplier = multiplier + lump.Amplitude * math.exp(-distance ^ 2);
	end
	return multiplier;
end

---@param shape FlakPuffShape
---@param radius number
---@return Vertex[] # closed loop
local function GetFlakPuffPerimeter(shape, radius)
	local perimeter = {};
	for i = 0, FLAK_PUFF_BLOB_DETAIL do
		local angle = (i / FLAK_PUFF_BLOB_DETAIL) * 2 * math.pi;
		local fromMultiplier = GetOutlineMultiplierAtAngle(shape.From, angle);
		local toMultiplier = GetOutlineMultiplierAtAngle(shape.To, angle);
		local vertexRadius = radius * math.max(0.5, Lerp(fromMultiplier, toMultiplier, shape.Blend));
		table.insert(perimeter, Vertex(math.cos(angle) * vertexRadius, math.sin(angle) * vertexRadius));
	end
	return perimeter;
end

---@param outerRadius number
---@return Vertex[] # closed loop, first spike pointing up
local function GetFlakStarPerimeter(outerRadius)
	local perimeter = {};
	local pointCount = FLAK_STAR_SPIKE_COUNT * 2;
	for i = 0, pointCount do
		local angle = (i / pointCount) * 2 * math.pi - math.pi / 2;
		local radius = outerRadius;
		if (i % 2 == 1) then radius = outerRadius * FLAK_STAR_INNER_RADIUS_FRACTION; end
		table.insert(perimeter, Vertex(math.cos(angle) * radius, math.sin(angle) * radius));
	end
	return perimeter;
end

---Builds a flat-coloured triangle fan from the origin out to perimeter.
---@param perimeter Vertex[] # closed loop
---@param color RGBAObject
---@return VisualObject
local function CreateFanShape(perimeter, color)
	local shape = setmetatable({}, Visuals);
	Visuals.New(shape);

	shape.Vertices:Add(Vertex(0, 0));
	for _, point in ipairs(perimeter) do
		shape.Vertices:Add(point);
	end
	for i = 1, #perimeter - 1 do
		shape.Triangles:Add(1, i + 1, i + 2);
	end

	shape:InitColors(color);
	return shape;
end

---Builds one streak as a thin quad shooting outward along its angle.
---@param streak FlakStreak
---@param streakT number # 0-1 through the streak phase
---@return VisualObject
local function CreateFlakStreak(streak, streakT)
	local headTravel = FLAK_STREAK_TRAVEL_UNIT * streak.Travel * EaseOutQuad(streakT);
	local headRadius = streak.StartRadius + headTravel;
	local tailRadius = streak.StartRadius + headTravel * FLAK_STREAK_TAIL_LAG;
	local headDrop = FLAK_STREAK_GRAVITY_DROP * streakT ^ 2;
	local tailDrop = headDrop * FLAK_STREAK_TAIL_LAG; -- tail is the head's earlier position, so has fallen less
	local angle = math.rad(streak.Angle);
	local dirX = math.cos(angle);
	local dirY = math.sin(angle);
	local offsetX = -dirY * streak.Offset;
	local offsetY = dirX * streak.Offset + FLAK_STREAK_ORIGIN_Y;

	local tailX = offsetX + dirX * tailRadius;
	local tailY = offsetY + dirY * tailRadius + tailDrop;
	local headX = offsetX + dirX * headRadius;
	local headY = offsetY + dirY * headRadius + headDrop;

	local length = math.sqrt((headX - tailX) ^ 2 + (headY - tailY) ^ 2);
	if (length > 0) then
		dirX = (headX - tailX) / length;
		dirY = (headY - tailY) / length;
	end
	local halfWidthX = -dirY * streak.Width / 2;
	local halfWidthY = dirX * streak.Width / 2;

	local shape = setmetatable({}, Visuals);
	Visuals.New(shape);
	shape.Vertices:Add(Vertex(tailX + halfWidthX, tailY + halfWidthY));
	shape.Vertices:Add(Vertex(tailX - halfWidthX, tailY - halfWidthY));
	shape.Vertices:Add(Vertex(headX - halfWidthX, headY - halfWidthY));
	shape.Vertices:Add(Vertex(headX + halfWidthX, headY + halfWidthY));
	shape.Triangles:Add(1, 2, 3, 1, 3, 4);

	local alpha = Lerp(255, 0, (streakT - FLAK_STREAK_FADE_START) / (1 - FLAK_STREAK_FADE_START));
	local colorT = (streakT - streak.ColorDelay) / FLAK_STREAK_COLOR_SHIFT_SPAN;
	local tailColor = LerpColorWithAlpha(FLAK_STREAK_TAIL_START_COLOR, FLAK_STREAK_TAIL_END_COLOR, colorT, alpha);
	local headColor = LerpColorWithAlpha(FLAK_STREAK_HEAD_START_COLOR, FLAK_STREAK_HEAD_END_COLOR, colorT, alpha);
	shape:InitColors(tailColor);
	shape:SetColors({ tailColor, tailColor, headColor, headColor });
	return shape;
end

---Builds the whole burst at t; every t yields the same shapes and vertex counts.
---@param t number
---@return Group
local function BuildFlakBurstAt(t)
	local growthT, dissipateT, darkenT = GetFlakPuffPhaseProgress(t);
	local puffRadius = GetFlakPuffRadius(t, growthT, dissipateT);
	local puffColor = GetFlakPuffColor(darkenT, dissipateT);
	local puffShape = GetFlakPuffShape(growthT, dissipateT);
	local streakT = Clamp01((t - FLAK_STREAK_START_FRACTION) / (FLAK_STREAK_END_FRACTION - FLAK_STREAK_START_FRACTION));

	local shapes = {};
	for _, layer in ipairs(FLAK_PUFF_LAYERS) do
		local layerRadius = puffRadius * Lerp(layer.InitialScale, layer.FullScale, growthT);
		local layerDarken = layer.DarkenAmount * Lerp(FLAK_PUFF_INITIAL_LAYER_DARKEN_SCALE, 1, darkenT);
		local layerColor = AdjustBrightness(puffColor, -layerDarken);
		table.insert(shapes, CreateFanShape(GetFlakPuffPerimeter(puffShape, layerRadius), layerColor));
	end
	for _, streak in ipairs(FLAK_STREAKS) do
		table.insert(shapes, CreateFlakStreak(streak, streakT));
	end
	table.insert(shapes, CreateFanShape(GetFlakStarPerimeter(GetFlakStarRadius(t)), GetFlakStarColor(t)));

	return Group:Create(table.unpack(shapes));
end

---Client_Visual hook: plays a flak burst on a fired Flak Gun's target territory.
---@param game GameClientHook
---@param order GameOrder
---@param visual Visual
function Client_Visual(game, order, visual)
	if (order.proxyType ~= 'GameOrderEvent') then return; end
	---@cast order GameOrderEvent

	local targetTerritoryID = FindFlakGunTargetTerritoryID(order);
	if (targetTerritoryID == nil) then return; end

	local frames = {};
	for _, keyframeTime in ipairs(FLAK_BURST_KEYFRAME_TIMES) do
		local group = BuildFlakBurstAt(keyframeTime);
		table.insert(frames, { t = keyframeTime, Vertices = group:GetVertices(), Colors = group:GetColors() });
	end

	local baseGroup = BuildFlakBurstAt(0);
	visual.SetTriangles(baseGroup:GetTriangles())
		.SetAnchorTerritory(targetTerritoryID)
		.SetDuration(FLAK_BURST_DURATION_MS)
		.SetRestTime(FLAK_BURST_REST_FRACTION)
		.SetFrames(frames);
end
