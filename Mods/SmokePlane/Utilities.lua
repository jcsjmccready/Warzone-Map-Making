LATEST_SETTINGS_VERSION = 1;

function split(str, pat)
   local t = {}  -- NOTE: use {n = 0} in Lua-5.0
   local fpat = "(.-)" .. pat
   local last_end = 1
   local s, e, cap = str:find(fpat, 1)
   while s do
      if s ~= 1 or cap ~= "" then
         table.insert(t,cap)
      end
      last_end = e+1
      s, e, cap = str:find(fpat, last_end)
   end
   if last_end <= #str then
      cap = str:sub(last_end)
      table.insert(t, cap)
   end
   return t
end

function startsWith(str, sub)
	return string.sub(str, 1, string.len(sub)) == sub;
end

--true if playerAID and playerBID are the same player, or are on the same (non-neutral) team
function ArePlayersFriendly(game, playerAID, playerBID)
	if (playerAID == playerBID) then return true; end

	local playerA = game.Game.Players[playerAID];
	local playerB = game.Game.Players[playerBID];
	if (playerA == nil or playerB == nil) then return false; end

	return playerA.Team ~= -1 and playerA.Team == playerB.Team;
end

---Encodes points as "x1,y1,x2,y2,..." for GameOrderCustom.Payload to be as compact as possible
---@param points Coordinate[]
---@return string
function EncodeSmokePlanePoints(points)
	local parts = {};
	for _, point in ipairs(points) do
		table.insert(parts, string.format("%.2f", point.X));
		table.insert(parts, string.format("%.2f", point.Y));
	end
	return table.concat(parts, ",");
end

---Decodes a payload written by EncodeSmokePlanePoints back into points.
---@param payload string
---@return Coordinate[]
function DecodeSmokePlanePoints(payload)
	local parts = split(payload, ",");
	local points = {};
	for i = 1, #parts, 2 do
		table.insert(points, { X = tonumber(parts[i]), Y = tonumber(parts[i + 1]) });
	end
	return points;
end

SMOKE_PLANE_MIN_CIRCLE_RADIUS = 25;

---@class SmokePlaneCircleStartPosition
---@field Name string
---@field Icon string # UIImages filename

---Where a Circle flight starts on its loop, in clockwise order from North.
---@type SmokePlaneCircleStartPosition[]
SMOKE_PLANE_CIRCLE_START_POSITIONS = {
	{ Name = "North", Icon = "North.png" },
	{ Name = "North East", Icon = "NorthEast.png" },
	{ Name = "East", Icon = "East.png" },
	{ Name = "South East", Icon = "SouthEast.png" },
	{ Name = "South", Icon = "South.png" },
	{ Name = "South West", Icon = "SouthWest.png" },
	{ Name = "West", Icon = "West.png" },
	{ Name = "North West", Icon = "NorthWest.png" },
};

---Loop angle of a SMOKE_PLANE_CIRCLE_START_POSITIONS index (map Y increases downward, so North is -pi/2).
---@param startPositionIndex integer
---@return number
function GetSmokePlaneCircleStartAngle(startPositionIndex)
	return -math.pi / 2 + (startPositionIndex - 1) * (2 * math.pi / #SMOKE_PLANE_CIRCLE_START_POSITIONS);
end

---@class SmokePlaneFogLevelOption
---@field Key string # Stored in Mod.Settings.SmokePlaneFogLevel
---@field Text string # Shown in the configure/settings UI

---Fog level options for the territories a Smoke Plane conceals, in display order.
---@type SmokePlaneFogLevelOption[]
SMOKE_PLANE_FOG_LEVEL_OPTIONS = {
	{ Key = "LightFog", Text = "Light Fog" },
	{ Key = "Fog", Text = "Fog" },
};
DEFAULT_SMOKE_PLANE_FOG_LEVEL = "Fog";

---Converts a stored SmokePlaneFogLevel key into the standing fog level a FogMod should apply.
---@param key string
---@return EnumStandingFogLevel
function GetSmokePlaneStandingFogLevel(key)
	if (key == "LightFog") then
		return WL.StandingFogLevel.OwnerOnly;
	end
	return WL.StandingFogLevel.Fogged;
end

function GetTerritoriesWithinDistance (game, targetTerritoryID, intMaxDistance)
    local arrTerrProcessed = {}; --list of terrs already processed
    local arrTerrResults = {}; --resultant list of terrs within specified distance
    local arrTerrListToProcess = {}; --terrs remaining to be processed

	local intDepth = 0;
    arrTerrProcessed [targetTerritoryID] = true;
    table.insert (arrTerrResults, targetTerritoryID);
    table.insert (arrTerrListToProcess, targetTerritoryID);

    while (intDepth < intMaxDistance and #arrTerrListToProcess > 0) do
        local intNextTerrID = {};
        for _, terrID in ipairs(arrTerrListToProcess) do
            for neighbourTerrID, _ in pairs (game.Map.Territories [terrID].ConnectedTo) do
                if not arrTerrProcessed [neighbourTerrID] then
                    arrTerrProcessed [neighbourTerrID] = true;
                    table.insert(arrTerrResults, neighbourTerrID);
                    table.insert(intNextTerrID, neighbourTerrID);
                end
            end
        end
        arrTerrListToProcess = intNextTerrID;
        intDepth = intDepth + 1;
    end
    return (arrTerrResults);
end

function GetButtonColors()
    return {
        Blue = "#0000FF";
        Purple = "#59009D";
        Orange = "#FF7D00";
        DarkGray = "#606060";
        HotPink = "#FF697A";
        SeaGreen = "#00FF8C";
        Teal = "#009B9D";
        DarkMagenta = "#AC0059";
        Yellow = "#FFFF00";
        Ivory = "#FEFF9B";
        ElectricPurple = "#B70AFF";
        DeepPink = "#FF00B1";
        Aqua = "#4EFFFF";
        DarkGreen = "#008000";
        Red = "#FF0000";
        Green = "#00FF05";
        SaddleBrown = "#94652E";
        OrangeRed = "#FF4700";
        LightBlue = "#23A0FF";
        Orchid = "#FF87FF";
        Brown = "#943E3E";
        CopperRose = "#AD7E7E";
        Tan = "#FFAF56";
        Lime = "#8EBE57";
        TyrianPurple = "#990024";
        MardiGras = "#880085";
        RoyalBlue = "#4169E1";
        WildStrawberry = "#FF43A4";
        SmokyBlack = "#100C08";
        Goldenrod = "#DAA520";
        Cyan = "#00FFFF";
        Artichoke = "#8F9779";
        RainForest = "#00755E";
        Peach = "#FFE5B4";
        AppleGreen = "#8DB600";
        Viridian = "#40826D";
        Mahogany = "#C04000";
        PinkLace = "#FFDDF4";
        Bronze = "#CD7F32";
        WoodBrown = "#C19A6B";
        Tuscany = "#C09999";
        AcidGreen = "#B0BF1A";
        Amazon = "#3B7A57";
        ArmyGreen = "#4B5320";
        DonkeyBrown = "#664C28";
        Cordovan = "#893F45";
        Cinnamon = "#D2691E";
        Charcoal = "#36454F";
        Fuchsia = "#FF00FF";
        ScreaminGreen = "#76FF7A";
    };
end

function GetGrayColors()
    return {
        TextLighter = "#EEEEEE";
        TextLight = "#DDDDDD";
        TextDefault = "#CCCCCC";
        TextDark = "#BBBBBB";
        TextDarker = "#AAAAAA";
        TextColor = "#DDDDDD";
    };
end

--given 0-255 RGB integers, return a single 24-bit integer, useful for annotations
function GetColourInteger (red, green, blue)
	return red*256^2 + green*256 + blue;
end

--given a hex colour string like "#RRGGBB", return a single 24-bit integer
function GetColourIntegerFromHex(hexColour)
    local normalized = string.gsub(hexColour, "#", "");
    return tonumber(normalized, 16);
end

---@param options { Key: string, Text: string }[]
---@param key string
---@return string
function GetOptionText(options, key)
    for _, option in ipairs(options) do
        if (option.Key == key) then
            return option.Text;
        end
    end
    return key;
end

---Creates a button-driven dropdown (UI.PromptFromList) over a {Key,Text} option list.
---@param parent UIObject
---@param options { Key: string, Text: string }[]
---@param initialKey string
---@param onChanged (fun(key: string))|nil # Only fires for a real user selection, not a programmatic SetKey call
function CreateDropDown(parent, options, initialKey, onChanged)
    local selectedKey = initialKey;

    local button = UI.CreateButton(parent).SetText(GetOptionText(options, selectedKey));

    ---@param key string
    ---@param triggerOnChanged boolean
    local function ApplySelection(key, triggerOnChanged)
        selectedKey = key;
        button.SetText(GetOptionText(options, key));
        if (triggerOnChanged and onChanged ~= nil) then
            onChanged(key);
        end
    end

    button.SetOnClick(function()
        local list = {};
        for _, option in ipairs(options) do
            table.insert(list, {
                text = option.Text,
                selected = function() ApplySelection(option.Key, true); end,
            });
        end
        UI.PromptFromList("Select an option", list);
    end);

    return {
        GetKey = function() return selectedKey; end,
        SetKey = function(key) ApplySelection(key, false); end,
        Button = button,
    };
end

GRAY_COLOURS = GetGrayColors();
TEXT_DEFAULT_COLOUR = GRAY_COLOURS.TextDefault;
ERROR_COLOUR = "#FF0000";
BUTTON_COLOURS = GetButtonColors();
SUBHEADING_COLOUR = BUTTON_COLOURS.Artichoke;
SNAPSHOT_AND_ICON_MIN_VERSION = "6.06"; --UI.CreateSnapshot/UI.CreateImage don't exist below this app version
