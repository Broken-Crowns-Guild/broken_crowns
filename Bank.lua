local _, BC = ...

-- A guild bank csak a bankárnál nyitható meg. Ilyenkor az addon elmenti a tartalmát,
-- és elküldi a guildnek, így távolról is megnézhetö.
local function db() BC.db.bank = BC.db.bank or {}; return BC.db.bank end
local function refresh() if BC.RefreshBank then BC.RefreshBank() end end

local function send(tab, data)
  local chunks, current = {}, ""
  for pair in data.items:gmatch("[^,]+") do
    if #current + #pair > 170 then chunks[#chunks + 1] = current; current = "" end
    current = current == "" and pair or (current .. "," .. pair)
  end
  chunks[#chunks + 1] = current
  for i, chunk in ipairs(chunks) do
    BC.Push(table.concat({ "J", data.time, tab, i, #chunks, chunk }, "^"))
  end
end

local function scan()
  if not (GetNumGuildBankTabs and GetGuildBankItemLink) or not BC.IsMember() then return end
  for tab = 1, GetNumGuildBankTabs() do
    local _, _, viewable = GetGuildBankTabInfo(tab)
    if viewable then
      local parts, found = {}, false
      for slot = 1, 98 do
        local link = GetGuildBankItemLink(tab, slot)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then
          local _, n = GetGuildBankItemInfo(tab, slot)
          parts[#parts + 1] = id .. ":" .. (n or 1) .. ":" .. slot
          found = true
        end
      end
      local items = table.concat(parts, ",")
      local old = db()[tab]
      -- üres eredményt csak akkor mentünk, ha még nincs adat (a lap lehet, hogy még töltödik)
      if (found or not old) and (not old or old.items ~= items) then
        db()[tab] = { time = GetServerTime(), items = items }
        send(tab, db()[tab])
      end
    end
  end
  refresh()
end

local incoming = {}
local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    C_Timer.After(math.random(8, 30), function()
      if BC.IsManager() then
        for tab, data in pairs(db()) do send(tab, data) end
      end
    end)
    return
  end
  local t, tab, i, n, items = record:match("^J%^(%d+)%^(%d+)%^(%d+)%^(%d+)%^([%d:,]*)$")
  t, tab, i, n = tonumber(t), tonumber(tab), tonumber(i), tonumber(n)
  if not t or not BC.IsGuildie(sender) or (db()[tab] and db()[tab].time >= t) then return end
  local key = sender .. tab .. ":" .. t
  incoming[key] = incoming[key] or {}
  incoming[key][i] = items
  for part = 1, n do
    if not incoming[key][part] then return end
  end
  db()[tab] = { time = t, items = table.concat(incoming[key], ",", 1, n) }
  incoming[key] = nil
  refresh()
end

-- slot -> tárgy; a régi (slot nélküli) adat sorban kerül be
local function slots(data)
  local t, i = {}, 0
  for entry in (data and data.items or ""):gmatch("[^,]+") do
    local id, n, slot = entry:match("^(%d+):(%d+):?(%d*)$")
    if id then
      i = i + 1
      t[tonumber(slot) or i] = { id = tonumber(id), n = tonumber(n) }
    end
  end
  return t
end

function BC.BuildBank(p)
  local buttons, tabs, current = {}, {}, 1
  local draw
  local frame = CreateFrame("Frame", nil, p, "BackdropTemplate")
  frame:SetSize(722, 390)
  frame:SetPoint("TOPLEFT", 24, -44)
  local rock = frame:CreateTexture(nil, "BACKGROUND")
  rock:SetAllPoints()
  rock:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
  rock:SetHorizTile(true)
  rock:SetVertTile(true)
  BC.Border(frame, 722, 390, 12)
  local title = BC.Text(frame, "GameFontNormalLarge", "TOP", 0, -14)
  local search = BC.Input(p, 220)
  search:SetPoint("TOPLEFT", 24, -10)
  local info = BC.Text(p, "GameFontDisableSmall", "TOPRIGHT", -24, -16)
  local empty = BC.Text(frame, "GameFontHighlight", "BOTTOM", 0, 14)

  -- 7 oszlop, mindegyikben 2 x 7 hely, ahogy a játék bankjában
  for i = 1, 98 do
    local s = i - 1
    local column, inside = math.floor(s / 14), s % 14
    local x = 14 + column * 100 + math.floor(inside / 7) * 44
    local y = -44 - (inside % 7) * 44
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(42, 42)
    b:SetPoint("TOPLEFT", x, y)
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.glow = b:CreateTexture(nil, "OVERLAY")
    b.glow:SetPoint("CENTER")
    b.glow:SetSize(76, 76)
    b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    b.glow:SetBlendMode("ADD")
    b.count = BC.Text(b, "NumberFontNormal", "BOTTOMRIGHT", -3, 3)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    BC.ItemTooltip(b)
    buttons[i] = b
  end

  for i = 1, 8 do
    local t = CreateFrame("Button", nil, p)
    t:SetSize(36, 36)
    t:SetPoint("TOPLEFT", frame, "TOPRIGHT", 14, -(i - 1) * 44 - 6)
    local pic = t:CreateTexture(nil, "ARTWORK")
    pic:SetAllPoints()
    pic:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    t.sel = t:CreateTexture(nil, "OVERLAY")
    t.sel:SetPoint("CENTER")
    t.sel:SetSize(66, 66)
    t.sel:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    t.sel:SetBlendMode("ADD")
    BC.Text(t, "NumberFontNormal", "BOTTOMRIGHT", -2, 2):SetText(i)
    t:SetScript("OnClick", function() current = i; draw() end)
    tabs[i] = t
  end

  draw = function()
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    for i, t in ipairs(tabs) do
      t:SetShown(db()[i] ~= nil or i == 1)
      t.sel:SetShown(i == current)
    end
    local data = db()[current]
    local content, q = slots(data), search:GetText():lower()
    for i, b in ipairs(buttons) do
      local d = content[i]
      b.itemID = d and d.id
      b.icon:SetShown(d ~= nil)
      b.glow:Hide()
      b.count:SetText(d and d.n > 1 and tostring(d.n) or "")
      local match = q == ""
      if d then
        b.icon:SetTexture(getIcon and getIcon(d.id))
        local name, _, quality = getInfo(d.id)
        if name and name:lower():find(q, 1, true) then match = true end
        if quality and quality >= 2 then
          local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
          if c then b.glow:SetVertexColor(c.r, c.g, c.b); b.glow:Show() end
        end
      end
      -- keresésnél a nem egyezö helyek elhalványulnak
      b:SetAlpha(match and 1 or 0.25)
    end
    title:SetText("Guild Bank  –  " .. current .. ". lap")
    empty:SetText(data and "" or "Nincs még adat. Valaki nyissa meg a bankot a bankárnál.")
    info:SetText(data and ("Frissítve: " .. date("%Y.%m.%d %H:%M", data.time)) or "")
  end

  search:SetScript("OnTextChanged", function() draw() end)
  p:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  p:SetScript("OnEvent", function() if p:IsVisible() then draw() end end)
  p:SetScript("OnShow", function() draw(); BC.RequestSync() end)
  BC.RefreshBank = function() if p:IsVisible() then draw() end end
end

local f = CreateFrame("Frame")
if GetNumGuildBankTabs then
  f:RegisterEvent("GUILDBANKBAGSLOTS_CHANGED")
  f:RegisterEvent("GUILDBANK_UPDATE_TABS")
end
local pending
f:SetScript("OnEvent", function(_, event)
  if event == "GUILDBANK_UPDATE_TABS" then
    for tab = 1, GetNumGuildBankTabs() do QueryGuildBankTab(tab) end
  elseif event == "GUILDBANKBAGSLOTS_CHANGED" and not pending then
    pending = true
    C_Timer.After(3, function() pending = false; scan() end)
  end
end)
