local _, BC = ...

local CLASSES = {
  { "WARRIOR", "Warrior", { "Arms", "Fury", "Protection" } },
  { "PALADIN", "Paladin", { "Holy", "Protection", "Retribution" } },
  { "HUNTER", "Hunter", { "Beast Mastery", "Marksmanship", "Survival" } },
  { "ROGUE", "Rogue", { "Assassination", "Combat", "Subtlety" } },
  { "PRIEST", "Priest", { "Discipline", "Holy", "Shadow" } },
  { "SHAMAN", "Shaman", { "Elemental", "Enhancement", "Restoration" } },
  { "MAGE", "Mage", { "Arcane", "Fire", "Frost" } },
  { "WARLOCK", "Warlock", { "Affliction", "Demonology", "Destruction" } },
  { "DRUID", "Druid", { "Balance", "Feral", "Restoration" } },
}
local PHASES = { "Pre-BiS", "BiS" }
local SLOTS = { {1,"Head"}, {2,"Neck"}, {3,"Shoulder"}, {15,"Back"}, {5,"Chest"}, {9,"Wrist"}, {10,"Hands"},
  {6,"Waist"}, {7,"Legs"}, {8,"Feet"}, {11,"Finger 1"}, {12,"Finger 2"}, {13,"Trinket 1"}, {14,"Trinket 2"},
  {16,"Main Hand"}, {17,"Off Hand"}, {18,"Ranged"} }

local function db() BC.db.bis = BC.db.bis or {}; return BC.db.bis end
local function clean(s) return (tostring(s or ""):gsub("[%^~|\n]", " ")):sub(1, 40) end
local function encode(key, slot, e)
  return table.concat({ "K", e.time, key, slot, e.id, e.source }, "^")
end
local function refresh() if BC.RefreshBiS then BC.RefreshBiS() end end

function BC.SetBiS(key, slot, id, source)
  if not BC.IsManager() then BC.Print("A BiS listát csak DKP joggal lehet szerkeszteni.") return end
  db()[key] = db()[key] or {}
  local old = db()[key][slot]
  local e = { time = math.max(GetServerTime(), old and old.time + 1 or 0), id = id, source = clean(source) }
  db()[key][slot] = e
  BC.Push(encode(key, slot, e))
  refresh()
end

local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    C_Timer.After(math.random(6, 20), function()
      if not BC.IsManager() then return end
      for key, slots in pairs(db()) do
        for slot, e in pairs(slots) do BC.Push(encode(key, slot, e)) end
      end
    end)
    return
  end
  local t, key, slot, id, source = record:match("^K%^(%d+)%^([%u%d%.]+)%^(%d+)%^(%d+)%^(.*)$")
  t, slot, id = tonumber(t), tonumber(slot), tonumber(id)
  if not t or not BC.IsManager(sender) then return end
  db()[key] = db()[key] or {}
  local old = db()[key][slot]
  if old and old.time >= t then return end
  db()[key][slot] = { time = t, id = id, source = source }
  refresh()
end

function BC.BuildBiS(p)
  local class, spec, phase, selected = 1, 1, 1, nil
  local rows, edit, draw = {}, {}, nil
  local _, mine = UnitClass("player")
  for i, c in ipairs(CLASSES) do
    if c[1] == mine then class = i end
  end

  local function pick(width, x, fn)
    local b = BC.Button(p, "", width, function(_, mouse)
      fn(mouse == "RightButton" and -1 or 1)
      selected = nil
      draw()
    end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetPoint("TOPLEFT", x, -8)
    return b
  end
  local classButton = pick(190, 15, function(d) class = (class - 1 + d) % #CLASSES + 1; spec = 1 end)
  local specButton = pick(210, 213, function(d) spec = (spec - 1 + d) % 3 + 1 end)
  local phaseButton = pick(130, 431, function(d) phase = phase % 2 + 1 end)

  local function key() return CLASSES[class][1] .. "." .. spec .. "." .. phase end

  local function iconOf(id)
    local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    return fn and fn(id)
  end

  draw = function()
    classButton:SetText("Kaszt: " .. CLASSES[class][2])
    specButton:SetText("Spec: " .. CLASSES[class][3][spec])
    phaseButton:SetText(PHASES[phase])
    local list, manager = db()[key()] or {}, BC.IsManager()
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    for i, s in ipairs(SLOTS) do
      local row, e = rows[i], list[s[1]]
      local id = e and e.id > 0 and e.id or nil
      local link = id and info and select(2, info(id))
      row.id = id
      row.slot = s[1]
      row.icon:SetTexture(id and iconOf(id) or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
      row.name:SetText(s[2] .. ":  " .. (link or (id and ("item " .. id)) or "-"))
      row.source:SetText(id and e.source or "")
      -- pipa, ha a saját kasztodnál éppen viseled
      local have = false
      if id and CLASSES[class][1] == mine then
        local slots = (s[1] == 11 or s[1] == 12) and { 11, 12 } or (s[1] == 13 or s[1] == 14) and { 13, 14 } or { s[1] }
        for _, n in ipairs(slots) do
          local worn = GetInventoryItemLink("player", n)
          if worn and tonumber(worn:match("item:(%d+)")) == id then have = true end
        end
      end
      row.check:SetShown(have)
      row.sel:SetShown(selected == s[1])
    end
    for _, w in ipairs(edit) do w:SetShown(manager) end
  end

  for i = 1, #SLOTS do
    local row = BC.Row(p, 630, -20 - i * 22, i)
    row:SetHeight(22)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(19, 19)
    row.icon:SetPoint("LEFT", 3, 0)
    row.name = BC.Text(row, "GameFontHighlightSmall", "LEFT", 28, 0, 360)
    row.source = BC.Text(row, "GameFontDisableSmall", "LEFT", 395, 0, 205)
    row.check = row:CreateTexture(nil, "ARTWORK")
    row.check:SetSize(18, 18)
    row.check:SetPoint("RIGHT", -8, 0)
    row.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    row:SetScript("OnClick", function(self) selected = self.slot; draw() end)
    row:SetScript("OnEnter", function(self)
      if not self.id then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink("item:" .. self.id)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = row
  end

  local item = BC.Input(p, 200)
  item:SetPoint("BOTTOMLEFT", 15, 14)
  local source = BC.Input(p, 210)
  source:SetPoint("LEFT", item, "RIGHT", 8, 0)
  local set = BC.Button(p, "Beállít", 100, function()
    if not selected then BC.Print("Elöbb kattints egy slotra.") return end
    local text = item:GetText()
    local id = tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
    if not id then BC.Print("Shift+katt egy tárgyra, vagy írd be az item ID-t.") return end
    BC.SetBiS(key(), selected, id, source:GetText())
    item:SetText(""); source:SetText("")
  end)
  set:SetPoint("LEFT", source, "RIGHT", 8, 0)
  local clear = BC.Button(p, "Töröl", 80, function()
    if selected then BC.SetBiS(key(), selected, 0, "") end
  end)
  clear:SetPoint("LEFT", set, "RIGHT", 6, 0)
  local hint = BC.Text(p, "GameFontNormalSmall", "BOTTOMLEFT", 15, 40)
  hint:SetText("Slot kiválasztása, majd: tárgy (Shift+katt / ID)  |  honnan esik")
  edit = { item, source, set, clear, hint }

  local function insert(link) if item:IsVisible() and link then item:SetText(link) end end
  if hooksecurefunc then
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
      hooksecurefunc(ChatFrameUtil, "InsertLink", function(l) if item:HasFocus() then insert(l) end end)
    elseif ChatEdit_InsertLink then
      hooksecurefunc("ChatEdit_InsertLink", function(l) if item:HasFocus() then insert(l) end end)
    end
  end

  p:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  p:SetScript("OnEvent", function() if p:IsVisible() then draw() end end)
  p:SetScript("OnShow", function() BC.UpdateRanks(); draw(); BC.RequestSync() end)
  BC.RefreshBiS = function() if p:IsVisible() then draw() end end
end
