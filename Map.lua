local _, BC = ...

-- Az addont használó guildtagok helyzete a világtérképen
local MEDIA = "Interface\\AddOns\\BrokenCrowns\\Media\\"
local people, pins = {}, {}
local lastSent, lastKey = -1000, ""

local function secret(v) return issecretvalue and issecretvalue(v) end
local function sharing() return BC.db and not BC.db.hidePosition end

local function position()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
  local map = C_Map.GetBestMapForUnit("player")
  if not map or secret(map) then return end
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return end
  local x, y = pos:GetXY()
  if not x or secret(x) or (x == 0 and y == 0) then return end
  return map, x, y
end

local function send(text)
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then C_ChatInfo.SendAddonMessage("BrokenCrowns", text, "GUILD") end
end

-- mozgás közben 5, álló helyzetben 30 másodpercenként küld
local function share()
  if not sharing() or not BC.IsMember() then return end
  local map, x, y = position()
  if not map then return end
  local key = map .. ":" .. math.floor(x * 1000) .. ":" .. math.floor(y * 1000)
  if GetTime() - lastSent < (key == lastKey and 30 or 5) then return end
  lastSent, lastKey = GetTime(), key
  local _, class = UnitClass("player")
  send(table.concat({ "p", map, math.floor(x * 10000), math.floor(y * 10000), UnitLevel("player") or 0, class or "" }, "^"))
end

function BC.SetSharing(on)
  BC.db.hidePosition = not on or nil
  if not on then send("p^0") end
  lastSent = -1000
  BC.Print("A pozíciód " .. (on and "látszik" or "rejtve van") .. " a térképen.")
end

local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "p^0" then
    people[sender] = nil
    return
  end
  local map, x, y, level, class = record:match("^p%^(%d+)%^(%d+)%^(%d+)%^(%d+)%^(%u*)$")
  if map then
    people[sender] = { map = tonumber(map), x = x / 10000, y = y / 10000, level = tonumber(level),
      class = class, time = GetTime() }
  end
end

-- egy pozíció átszámítása a megjelenített térképre
local function project(d, shown)
  if d.map == shown then return d.x, d.y end
  if not (C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
  local continent, world = C_Map.GetWorldPosFromMapPos(d.map, CreateVector2D(d.x, d.y))
  if not world then return end
  local _, pos = C_Map.GetMapPosFromWorldPos(continent, world, shown)
  if not pos then return end
  local x, y = pos:GetXY()
  if x > 0 and x < 1 and y > 0 and y < 1 then return x, y end
end

local function className(token)
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]) or token or ""
end

local function makePin(canvas)
  local pin = CreateFrame("Button", nil, canvas)
  pin:SetSize(26, 26)
  pin:SetFrameStrata("HIGH")
  local function layer(sub, size, file)
    local t = pin:CreateTexture(nil, "ARTWORK", nil, sub)
    t:SetSize(size, size)
    t:SetPoint("CENTER")
    if file then t:SetTexture(file) end
    return t
  end
  local back = layer(0, 28, MEDIA .. "circle")
  back:SetVertexColor(0.03, 0.03, 0.08, 0.95)
  pin.icon = layer(1, 22, "Interface\\TargetingFrame\\UI-Classes-Circles")
  pin.ring = layer(2, 30, MEDIA .. "ring")
  pin.name = pin:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  pin.name:SetPoint("TOP", pin, "BOTTOM", 0, -2)
  pin:SetScript("OnEnter", function(self)
    local d = people[self.who]
    if not d then return end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[d.class]
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(d.map)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.who, c and c.r or 1, c and c.g or 1, c and c.b or 1)
    GameTooltip:AddLine("Level " .. d.level .. " " .. className(d.class), 1, 1, 1)
    if info then GameTooltip:AddLine(info.name, 1, 0.85, 0.4) end
    GameTooltip:AddLine("Frissítve " .. math.floor(GetTime() - d.time) .. " mp-e", 0.75, 0.75, 0.75)
    GameTooltip:Show()
  end)
  pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return pin
end

local function canvasOf()
  local map = WorldMapFrame
  return map and map.ScrollContainer and map.ScrollContainer.Child
end

function BC.DrawPins()
  local canvas = canvasOf()
  if not canvas or not BC.db then return end
  local shown = WorldMapFrame:GetMapID()
  local scale = canvas:GetScale()
  if not scale or scale <= 0 then scale = 1 end
  local w, h, used = canvas:GetWidth(), canvas:GetHeight(), 0
  for name, d in pairs(people) do
    if GetTime() - d.time > 120 then
      people[name] = nil
    else
      local x, y = project(d, shown)
      if x then
        used = used + 1
        local pin = pins[used] or makePin(canvas)
        pins[used] = pin
        pin.who = name
        pin:SetScale(1 / scale)
        pin:SetFrameLevel(canvas:GetFrameLevel() + 2000)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", x * w * scale, -y * h * scale)
        local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[d.class]
        if coords then pin.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[d.class]
        pin.ring:SetVertexColor(c and c.r or 1, c and c.g or 0.8, c and c.b or 0.3, 1)
        pin.name:SetText(name:match("^(%S+)") or name)
        pin.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
        pin:Show()
      end
    end
  end
  for i = used + 1, #pins do pins[i]:Hide() end
end

-- kapcsoló a Guild oldalon
local baseRoster = BC.BuildRoster
function BC.BuildRoster(p)
  baseRoster(p)
  local toggle
  local function label() toggle:SetText(sharing() and "Pozícióm: látható" or "Pozícióm: rejtve") end
  toggle = BC.Button(p, "", 180, function() BC.SetSharing(not sharing()); label() end)
  toggle:SetPoint("TOPRIGHT", -16, -10)
  local open = BC.Button(p, "Térkép", 100, function() if ToggleWorldMap then ToggleWorldMap() end end)
  open:SetPoint("RIGHT", toggle, "LEFT", -8, 0)
  p:HookScript("OnShow", label)
  label()
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event)
  if event ~= "PLAYER_LOGIN" then return end
  C_Timer.NewTicker(5, share)
  if WorldMapFrame then
    -- csak nyitott térképnél fut
    local driver, elapsed = CreateFrame("Frame", nil, WorldMapFrame), 1
    driver:SetScript("OnUpdate", function(_, dt)
      elapsed = elapsed + (dt or 1)
      if elapsed < 0.5 then return end
      elapsed = 0
      BC.DrawPins()
    end)
  end
end)
