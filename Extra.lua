local _, BC = ...

local SLOTS = { {1,"Head"}, {2,"Neck"}, {3,"Shoulder"}, {15,"Back"}, {5,"Chest"}, {9,"Wrist"}, {10,"Hands"},
  {6,"Waist"}, {7,"Legs"}, {8,"Feet"}, {11,"Finger 1"}, {12,"Finger 2"}, {13,"Trinket 1"}, {14,"Trinket 2"},
  {16,"Main Hand"}, {17,"Off Hand"}, {18,"Ranged"} }

local function me() return BC.UnitFullName("player") end
local function clean(s, max) return (tostring(s or ""):gsub("[%^~|\n]", " ")):sub(1, max) end
local function db()
  local d = BC.db
  d.gear, d.warns = d.gear or {}, d.warns or {}
  return d
end

local function itemLink(item)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not fn then return end
  local _, link = fn(item)
  return link
end

local function ownItems()
  local items = {}
  for _, s in ipairs(SLOTS) do
    local link = GetInventoryItemLink("player", s[1])
    if link then items[s[1]] = link end
  end
  return items
end

-- saját felszerelés elküldése (mindenki csak a sajátját küldi)
function BC.ShareGear()
  if not BC.IsMember() or not GetInventoryItemLink then return end
  local g = { time = GetServerTime(), items = {} }
  for _, s in ipairs(SLOTS) do
    local link = GetInventoryItemLink("player", s[1])
    local item = link and link:match("|H(item:[%-%d:]+)")
    if item then g.items[s[1]] = (item:gsub(":+$", "")) end
  end
  if not next(g.items) then return end
  db().gear[me()] = g
  -- a 0. slot törli a régi adatot a fogadónál
  BC.Push(table.concat({ "Q", g.time, me(), 0, "-" }, "^"))
  for slot, item in pairs(g.items) do
    BC.Push(table.concat({ "Q", g.time, me(), slot, item }, "^"))
  end
  if BC.RefreshGear then BC.RefreshGear() end
end

local function encWarn(id, w)
  return table.concat({ "W", w.time, id, w.deleted and 1 or 0, w.target, w.author, w.reason }, "^")
end

function BC.AddWarn(target, reason)
  if not BC.IsWarner() then BC.Print("Warnt csak officer, vezetö vagy guild master adhat.") return end
  target, reason = clean(target, 40):match("^%s*(.-)%s*$"), clean(reason, 60)
  if not BC.IsGuildie(target) then BC.Print("Nincs ilyen nevü guildtag (teljes nevet írj): " .. target) return end
  if reason == "" then BC.Print("Írd be az indokot is.") return end
  local id = tostring(GetServerTime()) .. math.random(999)
  db().warns[id] = { time = GetServerTime(), target = target, author = me(), reason = reason }
  BC.Push(encWarn(id, db().warns[id]))
  if BC.RefreshWarns then BC.RefreshWarns() end
end

function BC.DeleteWarn(id)
  local w = db().warns[id]
  if not w or not BC.IsWarner() then return end
  w.deleted, w.time = true, math.max(GetServerTime(), w.time + 1)
  BC.Push(encWarn(id, w))
  if BC.RefreshWarns then BC.RefreshWarns() end
end

function BC.ExtraRecord(record, sender)
  local d = db()
  if record == "H" then
    C_Timer.After(math.random(4, 15), function()
      BC.ShareGear()
      if BC.IsWarner() then
        for id, w in pairs(db().warns) do BC.Push(encWarn(id, w)) end
      end
    end)
  elseif record:sub(1, 2) == "Q^" then
    local t, name, slot, item = record:match("^Q%^(%d+)%^([^%^]+)%^(%d+)%^(.+)$")
    t, slot = tonumber(t), tonumber(slot)
    if not t or name ~= sender then return end
    local g = d.gear[name]
    if not g or t > g.time then g = { time = t, items = {} }; d.gear[name] = g end
    if t == g.time and slot > 0 and item:find("^item:[%-%d:]+$") then g.items[slot] = item end
    if BC.RefreshGear then BC.RefreshGear() end
  elseif record:sub(1, 2) == "W^" then
    local t, id, del, target, author, reason = record:match("^W%^(%d+)%^(%d+)%^([01])%^([^%^]+)%^([^%^]+)%^(.*)$")
    t = tonumber(t)
    if not t or not BC.IsWarner(sender) then return end
    local old = d.warns[id]
    if old and old.time >= t then return end
    d.warns[id] = { time = t, deleted = del == "1", target = target, author = author, reason = reason }
    if not old and del == "0" and GetServerTime() - t < 120 then
      BC.Print("WARN: " .. target .. " – " .. reason .. " (" .. author .. ")")
    end
    if BC.RefreshWarns then BC.RefreshWarns() end
  end
end

local function text(parent, font, point, x, y, width)
  local fs = parent:CreateFontString(nil, "OVERLAY", font)
  fs:SetPoint(point, x, y)
  if width then fs:SetWidth(width); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false) end
  return fs
end

-- a modell csak akkor kérhetö le, ha a játékos látható a közelben
local function findUnit(name)
  if name == me() then return "player" end
  local units = { "target", "party1", "party2", "party3", "party4" }
  for i = 1, 40 do units[#units + 1] = "raid" .. i end
  for _, u in ipairs(units) do
    if UnitExists and UnitExists(u) and UnitIsPlayer(u) and UnitIsVisible(u) and BC.UnitFullName(u) == name then
      return u
    end
  end
end

-- saját GearScore képlet: item level x slot súly x minöség
local WEIGHT = { [1]=1, [5]=1, [7]=1, [3]=0.75, [10]=0.75, [6]=0.75, [8]=0.75, [2]=0.56, [15]=0.56, [9]=0.56,
  [11]=0.56, [12]=0.56, [13]=0.56, [14]=0.56, [16]=1, [17]=1, [18]=0.32 }
local QUALITY = { [2]=0.85, [3]=1, [4]=1.15, [5]=1.3 }

local function stats(item)
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not get then return end
  local name, _, quality, level = get(item:match("|H(item:[^|]+)|h") or item)
  local detailed = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  level = (detailed and detailed(item)) or level
  if not name and not level then return end
  return level, quality
end

local function score(items)
  local total, count, gs = 0, 0, 0
  for slot, item in pairs(items) do
    local level, quality = stats(item)
    if level and WEIGHT[slot] then
      total, count = total + level, count + 1
      gs = gs + level * WEIGHT[slot] * (QUALITY[quality] or 0.7)
    end
  end
  return total, count > 0 and total / count or 0, math.floor(gs + 0.5)
end

local scores = {}
local function cached(name, items)
  local c = scores[name]
  if c and GetTime() - c.time < 120 then return c.total, c.average, c.gs end
  local total, average, gs = score(items)
  -- csak akkor jegyezzük meg, ha minden tárgy adata megérkezett
  local ready = next(items) ~= nil
  for slot, item in pairs(items) do
    if WEIGHT[slot] and not stats(item) then ready = false end
  end
  if ready then scores[name] = { time = GetTime(), total = total, average = average, gs = gs } end
  return total, average, gs
end

-- Gear fül: balra a tagok, középen a felszerelés, jobbra a 3D modell
function BC.BuildGear(p)
  local rows, slots, list, offset, selected = {}, {}, {}, 0, nil
  local summary = text(p, "GameFontNormal", "TOPLEFT", 210, -12)
  local model = CreateFrame("PlayerModel", nil, p)
  model:SetSize(190, 390)
  model:SetPoint("TOPRIGHT", -14, -10)
  local none = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  none:SetPoint("CENTER", model)
  none:SetWidth(170)
  none:SetText("A 3D modell akkor látszik, ha a játékos a közeledben, a csoportodban vagy a célpontod.")
  local function draw()
    wipe(list)
    local own = me()
    for name in pairs(db().gear) do
      if name ~= own and BC.IsGuildie(name) then list[#list + 1] = name end
    end
    table.sort(list)
    table.insert(list, 1, own) -- saját magad mindig elöl
    offset = math.max(0, math.min(offset, #list - 20))
    selected = selected or list[1]
    for i, row in ipairs(rows) do
      local name = list[i + offset]
      row.name = name
      row:SetShown(name ~= nil)
      if name then
        local data = name == own and { items = ownItems() } or db().gear[name]
        local _, _, gs = cached(name, data and data.items or {})
        row.text:SetText(name .. (gs > 0 and ("  |cffffd100" .. gs .. "|r") or ""))
        row.sel:SetShown(name == selected)
      end
    end
    -- a saját felszerelést közvetlenül a játékból olvassuk
    local g = selected == own and { items = ownItems() } or (selected and db().gear[selected])
    local total, average, gs = cached(selected or "", g and g.items or {})
    summary:SetText(string.format("GearScore: %d   ·   Item level összesen: %d   ·   átlag: %.1f", gs, total, average))
    local unit = selected and findUnit(selected)
    model:SetShown(unit ~= nil)
    none:SetShown(unit == nil)
    if unit and model.shownFor ~= selected then model:SetUnit(unit); model.shownFor = selected end
    if not unit then model.shownFor = nil end
    for i, s in ipairs(SLOTS) do
      local item = g and g.items[s[1]]
      local link = item and (item:find("|H") and item or itemLink(item))
      slots[i].item = item
      local level = item and stats(item)
      slots[i].level:SetText(level and tostring(level) or "")
      local id = item and tonumber(item:match("item:(%d+)"))
      local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
      slots[i].icon:SetTexture(id and getIcon and getIcon(id) or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
      slots[i].text:SetText(s[2] .. ":  " .. (link or (item and "betöltés..." or "-")))
    end
  end
  for i = 1, 20 do
    local row = BC.Row(p, 180, 9 - i * 20, i)
    row.text = text(row, "GameFontHighlightSmall", "LEFT", 6, 0, 170)
    row:SetScript("OnClick", function(self) selected = self.name; draw() end)
    rows[i] = row
  end
  for i = 1, #SLOTS do
    local row = BC.Row(p, 390, -13 - i * 23, i)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 205, -13 - i * 23)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 2, 0)
    row.text = text(row, "GameFontHighlightSmall", "LEFT", 24, 0, 320)
    row.level = text(row, "GameFontNormalSmall", "RIGHT", -8, 0)
    row:SetScript("OnEnter", function(self)
      if not self.item then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink(self.item:match("|H(item:[^|]+)|h") or self.item)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    slots[i] = row
  end
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 3; draw() end)
  p:SetScript("OnShow", function() BC.ShareGear(); draw(); BC.RequestSync() end)
  BC.RefreshGear = function() if p:IsVisible() then draw() end end
  p:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  local waiting
  p:SetScript("OnEvent", function()
    if waiting then return end
    waiting = true
    C_Timer.After(2, function() waiting = false; BC.RefreshGear() end)
  end)
end

-- Warn fül
function BC.BuildWarns(p)
  local rows, list, offset = {}, {}, 0
  local nameBox, reasonBox, controls
  local function draw()
    wipe(list)
    for id, w in pairs(db().warns) do
      if not w.deleted then list[#list + 1] = id end
    end
    table.sort(list, function(a, b) return db().warns[a].time > db().warns[b].time end)
    offset = math.max(0, math.min(offset, #list - 16))
    for i, row in ipairs(rows) do
      local id = list[i + offset]
      row.id = id
      row:SetShown(id ~= nil)
      if id then
        local w = db().warns[id]
        row.text:SetText(date("%m.%d", w.time) .. "  " .. w.target .. ": " .. w.reason .. "  (" .. w.author .. ")")
      end
    end
    for _, c in ipairs(controls) do c:SetShown(BC.IsWarner()) end
  end
  for i = 1, 16 do
    local row = BC.Row(p, 630, 9 - i * 22, i)
    local bad = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    bad:SetPoint("TOPLEFT", 0, -1)
    bad:SetPoint("BOTTOMRIGHT", 0, 1)
    bad:SetTexture("Interface\\AddOns\\BrokenCrowns\\Media\\warn")
    row.text = text(row, "GameFontHighlight", "LEFT", 8, 0, 780)
    row:SetScript("OnClick", function(self)
      if BC.IsWarner() then StaticPopup_Show("BC_UNWARN", db().warns[self.id].target, nil, self.id) end
    end)
    rows[i] = row
  end
  nameBox = BC.Input(p, 180)
  nameBox:SetPoint("BOTTOMLEFT", 15, 20)
  reasonBox = BC.Input(p, 320)
  reasonBox:SetPoint("LEFT", nameBox, "RIGHT", 10, 0)
  reasonBox:SetMaxLetters(30)
  local label = text(p, "GameFontNormalSmall", "BOTTOMLEFT", 15, 46)
  label:SetText("Teljes név, majd indok (sorra kattintva törölheted)")
  local add = BC.Button(p, "Warn adása", 110, function()
    BC.AddWarn(nameBox:GetText(), reasonBox:GetText())
    nameBox:SetText(""); reasonBox:SetText("")
  end)
  add:SetPoint("LEFT", reasonBox, "RIGHT", 10, 0)
  controls = { nameBox, reasonBox, label, add }
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 3; draw() end)
  p:SetScript("OnShow", function() BC.UpdateRanks(); draw(); BC.RequestSync() end)
  BC.RefreshWarns = function() if p:IsVisible() then draw() end end
end

StaticPopupDialogs.BC_UNWARN = {
  text = "Törlöd %s warnját?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, id) BC.DeleteWarn(id) end,
}

local pending
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:SetScript("OnEvent", function(_, event)
  if event ~= "PLAYER_LOGIN" and event ~= "PLAYER_EQUIPMENT_CHANGED" then return end
  if pending then return end
  pending = true
  C_Timer.After(event == "PLAYER_LOGIN" and 25 or 5, function() pending = false; BC.ShareGear() end)
end)
