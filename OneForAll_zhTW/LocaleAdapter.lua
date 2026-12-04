-- Verified 2026-12-04 against OneForAll 6.8.1; adapted from OneForAll 6.3.0 Locales/Locale.lua (Smoergi, GPL-3.0-or-later).
local _, pack = ...
local FLT = _G.OneForAll
if not FLT or not FLT.LANGUAGES or not FLT.L then return end
for _, entry in ipairs(FLT.LANGUAGES) do
  if entry.key == "zhTW" then return end
end
table.insert(FLT.LANGUAGES, {key="zhTW", label="繁體中文"})
if type(OneForAllDB) ~= "table" then return end
if not OneForAllDB.language then OneForAllDB.language = "zhTW" end
if FLT.Language() ~= "zhTW" then return end
local active = pack.LOCALES.zhTW()
-- Modules retain a local reference to this table.
getmetatable(FLT.L).__index = function(_, key)
  local value = active[key] or key
  if FLT.ClientLocale() == "ruRU" and type(value) == "string" then
    value = value:gsub("·", "∙")
  end
  return value
end
local originalEnglishOf = FLT.EnglishOf
local names -- English -> translation, made on ADDON_LOADED when ClientTexts
function FLT.Name(s)
  return names and type(s) == "string" and (names[s] or active[s]) or s
end
-- "Gerrig Bonegrip, Ironforge (50.8, 5.6)": the name and the zone translated, the rest as it is
function FLT.PlaceText(s)
  if not names or type(s) ~= "string" then return s end
  if active[s] then return active[s] end
  local who, rest = s:match("^(.-), (.+)$")
  if not who then return names[s] or FLT.ZoneName(s) end
  local zone, tail = rest:match("^(.-)(%s*%(.*)$")
  if not zone then zone, tail = rest, "" end
  local inside = zone:match("^inside (.+)$") -- "Maur Grimtotem, inside Ragefire Chasm"
  if inside then return (names[who] or who) .. ", " .. string.format(FLT.L["inside %s"], FLT.DungeonName(inside)) .. tail end
  return (names[who] or active[who] or who) .. ", " .. FLT.ZoneName(zone) .. tail
end
-- a dungeon / raid name (FLT.DUNGEON_REGISTRY key) in the client's language: the instance's name from the game
-- (GetRealZoneText of the instance map ID in Data/DungeonMaps.lua) when ClientTexts; else the name itself
local dungeonCache = {}
-- wings that share one instance map: the game's name has no wing (Discord rinhord 16.11.: every Scarlet Monastery wing
-- was "Scharlachrotes Kloster"), so these come from our translations
local N = function(s) return s end
local WINGS = {}
for _, n in ipairs({ N"Scarlet Monastery: Graveyard", N"Scarlet Monastery: Library", N"Scarlet Monastery: Armory",
  N"Scarlet Monastery: Cathedral", N"Dire Maul: East", N"Dire Maul: North", N"Dire Maul: West",
  N"Lower Blackrock Spire", N"Upper Blackrock Spire" }) do WINGS[n] = true end
function FLT.DungeonName(name)
  if not names or type(name) ~= "string" then return name end
  local c = dungeonCache[name]
  if c then return c end
  if WINGS[name] and active and active[name] then dungeonCache[name] = active[name]; return active[name] end
  local m = FLT.DUNGEON_MAPS and FLT.DUNGEON_MAPS[name]
  local id = type(m) == "table" and m.map
  local ok, n = false, nil
  if id and GetRealZoneText then ok, n = pcall(GetRealZoneText, id) end
  c = (ok and type(n) == "string" and n ~= "") and n or names[name] or active[name] or name
  dungeonCache[name] = c
  return c
end
-- an equipment slot or item word ("Head", "One-Hand" ...); "Back" has its own key, the button "Back" is another word
function FLT.SlotWord(w)
  if w == "Back" then local v = FLT.L["Back (slot)"]; return v ~= "Back (slot)" and v or w end
  return w and FLT.L[w]
end

-- A data text with numbers ("Bite the enemy, causing 7 to 9 damage."): the numbers become %s, the sentence is translated
-- as a whole and the numbers go back in (6.2.0; the key is the English sentence with %s, "%" written as "%%")
local nums, unpack = {}, unpack or table.unpack
local function numOut(m)
  local tail = ""
  if m:sub(-1) == "." then m, tail = m:sub(1, -2), "." end
  nums[#nums + 1] = m
  return "%s" .. tail
end
function FLT.LNum(text)
  if not active or type(text) ~= "string" or text == "" then return text end
  for i = #nums, 1, -1 do nums[i] = nil end
  local key = text:gsub("%%", "%%%%"):gsub("%d[%d%.]*", numOut)
  local tr = active[key]
  if not tr then return text end
  local ok, out = pcall(string.format, tr, unpack(nums))
  return ok and out or text
end
-- a zone name from our data ("The Barrens") in the client's language when ClientTexts (map ID from Data.lua MAP_IDS)
local zoneCache = {}
function FLT.ZoneName(zone)
  if type(zone) ~= "string" or not FLT.ClientTexts() then return zone end
  local c = zoneCache[zone]
  if c then return c end
  local id = FLT.MAP_IDS and FLT.MAP_IDS[zone]
  local info = id and type(C_Map) == "table" and type(C_Map.GetMapInfo) == "function" and C_Map.GetMapInfo(id)
  c = type(info) == "table" and info.name or active[zone] or (names and names[zone]) or zone
  zoneCache[zone] = c
  return c
end
-- an item's name: the client's when ClientTexts (German client + German), else our English one from the data
function FLT.ItemName(id, fallback)
  if fallback and not FLT.ClientTexts() then return fallback end
  local n = id and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if not n and id and GetItemInfo then n = GetItemInfo(id) end
  return n or (names and fallback and names[fallback]) or fallback -- not cached: the QuestieDB name (6.2.0)
end
-- "Head, Leather" / "Two-Hand, Staff" from the data, word by word
local function slotPart(w) local lead, word = w:match("^(%s*)(.-)%s*$"); return lead .. (FLT.SlotWord(word) or word) end
function FLT.SlotText(s)
  if not active or type(s) ~= "string" then return s end
  return (s:gsub("[^,]+", slotPart))
end

-- Game words the client gives in its language (German pet families and abilities from UnitCreatureFamily / the pet
-- spellbook) back to our English data name: a reverse look-up of the client language's translations (6.2.0). Words
-- without a translation stay as they are.
local clientLang, clientMake, reverse
function FLT.EnglishOf(word)
  if not word or not clientLang or clientLang == "enUS" then return word end -- (nil: before ADDON_LOADED)
  if not reverse then
    local t = (clientLang == FLT.Language()) and active or (clientMake and clientMake())
    clientMake = nil
    reverse = {}
    for en, tr in pairs(t or {}) do if reverse[tr] == nil then reverse[tr] = en end end
  end
  return reverse[word] or word
end

if FLT.ClientLocale() ~= 'zhTW' then FLT.EnglishOf = originalEnglishOf end
clientLang = FLT.ClientLocale()
if FLT.ClientTexts() then names = pack.NAME_LOCALES.zhTW() end

-- Books and HunterPets capture the original locale functions before this pack
-- loads. Translate their output at the addon's own font-string boundary.
-- Do not replace Blizzard's global FontString methods or touch other addons.
if type(FLT.NewFS) == "function" then
  local newFS = FLT.NewFS
  local owners = setmetatable({}, {__mode = "k"})
  local function displayText(text)
    if type(text) ~= "string" or text == "" then return text end
    if active[text] then return active[text] end
    local translated = FLT.LNum(text)
    if translated ~= text then return translated end
    if names and names[text] then return names[text] end
    -- Pet pages captured ZoneName before this pack loaded. Instance names
    -- need the host's dungeon map lookup rather than C_Map's zone lookup.
    if FLT.DUNGEON_MAPS and FLT.DUNGEON_MAPS[text] then
      local dungeon = FLT.DungeonName(text)
      if dungeon ~= text then return dungeon end
    end
    local instance = text:match("^(.-) %(Dungeon%)$")
    if instance and FLT.DUNGEON_MAPS and FLT.DUNGEON_MAPS[instance] then
      return FLT.DungeonName(instance) .. "（地下城）"
    end
    local zone = FLT.ZoneName(text)
    if zone ~= text then return zone end
    -- Pet rows append coloured metadata to a name captured by the old NM.
    local label, metadata = text:match("^(.-)(%s+|c%x%x%x%x%x%x%x%x.*)$")
    if label then
      metadata = metadata:gsub("(%([%d%s%-]+) Rare(%))", "%1 稀有%2")
      return (names and names[label] or active[label] or label) .. metadata
    end
    -- Creature labels may append a level range in parentheses.
    local name, suffix = text:match("^(.-)(%s+%([%d%s%-]+%))$")
    if name and names and names[name] then return names[name] .. suffix end
    local rare, level = text:match("^(.-)%s+%(([%d%s%-]+) Rare%)$")
    if rare then return (names and names[rare] or rare) .. " (" .. level .. " 稀有)" end
    return text
  end
  FLT.NewFS = function(...)
    local owner = ...
    if owner then owners[owner] = true end
    local fs = newFS(...)
    if fs and type(fs.SetText) == "function" then
      local setText = fs.SetText
      fs.SetText = function(self, text, ...)
        -- Rare-pet headings share the description's left column. The upstream
        -- 300px width wraps the attack speed into the description below it.
        local rareName = type(text) == "string" and text:match("^(.-)%s+|cffbbbbbb")
        if rareName and self.SetWidth and self.SetWordWrap then
          for _, rare in ipairs(FLT.PET_RARES or {}) do
            if rareName == rare.name then
              self:SetWidth(430)
              self:SetWordWrap(false)
              text = text:gsub("%(elite%)", "（精英）")
              break
            end
          end
        end
        return setText(self, displayText(text), ...)
      end
    end
    return fs
  end
  -- The same early-bound functions are also used in pet row tooltips.
  -- Translate only tooltips owned by frames that use this addon's font factory.
  if GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnShow", function(tip)
      if not owners[tip:GetOwner()] then return end
      local prefix = tip:GetName()
      if not prefix then return end
      for i = 1, tip:NumLines() do
        for _, side in ipairs({"Left", "Right"}) do
          local line = _G[prefix .. "Text" .. side .. i]
          if line then
            local original = line:GetText()
            local translated = displayText(original)
            if translated ~= original then line:SetText(translated) end
          end
        end
      end
    end)
  end
end
