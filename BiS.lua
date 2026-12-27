local _, BC = ...

-- kaszt, név, specek { név, ikon }
local CLASSES = {
  { "WARRIOR", "Warrior", { { "Arms", "Ability_Warrior_SavageBlow" }, { "Fury", "Ability_Warrior_InnerRage" }, { "Protection", "Ability_Warrior_DefensiveStance" } } },
  { "PALADIN", "Paladin", { { "Holy", "Spell_Holy_HolyBolt" }, { "Protection", "Spell_Holy_DevotionAura" }, { "Retribution", "Spell_Holy_AuraOfLight" } } },
  { "HUNTER", "Hunter", { { "Beast Mastery", "Ability_Hunter_BeastTaming" }, { "Marksmanship", "Ability_Marksmanship" }, { "Survival", "Ability_Hunter_SwiftStrike" } } },
  { "ROGUE", "Rogue", { { "Assassination", "Ability_Rogue_Eviscerate" }, { "Combat", "Ability_BackStab" }, { "Subtlety", "Ability_Stealth" } } },
  { "PRIEST", "Priest", { { "Discipline", "Spell_Holy_WordFortitude" }, { "Holy", "Spell_Holy_HolyBolt" }, { "Shadow", "Spell_Shadow_ShadowWordPain" } } },
  { "SHAMAN", "Shaman", { { "Elemental", "Spell_Nature_Lightning" }, { "Enhancement", "Spell_Nature_LightningShield" }, { "Restoration", "Spell_Nature_MagicImmunity" } } },
  { "MAGE", "Mage", { { "Arcane", "Spell_Holy_MagicalSentry" }, { "Fire", "Spell_Fire_FireBolt02" }, { "Frost", "Spell_Frost_FrostBolt02" } } },
  { "WARLOCK", "Warlock", { { "Affliction", "Spell_Shadow_DeathCoil" }, { "Demonology", "Spell_Shadow_Metamorphosis" }, { "Destruction", "Spell_Shadow_RainOfFire" } } },
  { "DRUID", "Druid", { { "Balance", "Spell_Nature_StarFall" }, { "Feral", "Ability_Racial_BearForm" }, { "Restoration", "Spell_Nature_HealingTouch" } } },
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
-- egy lista slotonként: a kézi beállítás felülírja a beépített (Wowhead) listát
function BC.BiSList(key)
  local out, base, own = {}, BC.BIS_LISTS[key], db()[key] or {}
  local horde = UnitFactionGroup and UnitFactionGroup("player") == "Horde"
  for i, s in ipairs(SLOTS) do
    local id, manual = base and base[i] or 0, own[s[1]]
    if horde then id = BC.BIS_HORDE[id] or id end
    if manual and manual.id > 0 then
      out[s[1]] = { id = manual.id, name = "item " .. manual.id, source = manual.source, manual = true }
    elseif id > 0 then
      local name, source = BC.BIS_ITEMS[id]:match("^(.-)|(.*)$")
      out[s[1]] = { id = id, name = name, source = source }
    end
  end
  return out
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

-- viselt tárgy: 2, táskában: 1
local function owned(id, slot)
  local slots = (slot == 11 or slot == 12) and { 11, 12 } or (slot == 13 or slot == 14) and { 13, 14 }
    or (slot == 16 or slot == 17) and { 16, 17 } or { slot }
  for _, n in ipairs(slots) do
    local worn = GetInventoryItemLink("player", n)
    if worn and tonumber(worn:match("item:(%d+)")) == id then return 2 end
  end
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  return count and (count(id) or 0) > 0 and 1 or 0
end

local function icon(parent, size, x, y, texture)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetSize(size, size)
  t:SetPoint("LEFT", x, y)
  if texture then t:SetTexture("Interface\\Icons\\" .. texture) end
  t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  return t
end

function BC.BuildBiS(p)
  local class, spec, phase, selected, editing = 1, 1, 2, nil, false
  local classButtons, specButtons, phaseButtons, rows, edit = {}, {}, {}, {}, {}
  local draw
  local _, mine = UnitClass("player")
  for i, c in ipairs(CLASSES) do
    if c[1] == mine then class = i end
  end
  local function key(s) return CLASSES[class][1] .. "." .. (s or spec) .. "." .. phase end
  local function hasList(s) return next(BC.BiSList(key(s))) ~= nil end
  -- a legutóbb nézett specet kasztonként megjegyezzük, különben az elsö kitöltött
  local function firstSpec()
    BC.db.bisSpec = BC.db.bisSpec or {}
    spec = BC.db.bisSpec[CLASSES[class][1]]
    for s = 1, 3 do if not spec and hasList(s) then spec = s end end
    spec = spec or 1
  end

  -- kasztok
  for i, c in ipairs(CLASSES) do
    local b = CreateFrame("Button", nil, p)
    b:SetSize(38, 38)
    b:SetPoint("TOPLEFT", 15 + (i - 1) * 43, -8)
    b.ring = b:CreateTexture(nil, "BACKGROUND")
    b.ring:SetAllPoints()
    b.ring:SetColorTexture(1, 0.82, 0.35, 1)
    b.pic = b:CreateTexture(nil, "ARTWORK")
    b.pic:SetPoint("TOPLEFT", 2, -2)
    b.pic:SetPoint("BOTTOMRIGHT", -2, 2)
    b.pic:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
    local t = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[c[1]]
    if t then b.pic:SetTexCoord(t[1] + 0.01, t[2] - 0.01, t[3] + 0.01, t[4] - 0.01) end
    b:SetScript("OnClick", function() class, selected = i, nil; firstSpec(); draw() end)
    b:SetScript("OnEnter", function()
      GameTooltip:SetOwner(b, "ANCHOR_TOP")
      GameTooltip:AddLine(c[2])
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    classButtons[i] = b
  end

  local function tab(width, point, x, y, fn)
    local b = BC.Button(p, "", width, function() fn(); selected = nil; draw() end)
    b:SetPoint(point, x, y)
    b.line = b:CreateTexture(nil, "OVERLAY")
    b.line:SetPoint("BOTTOMLEFT", 2, -3)
    b.line:SetPoint("BOTTOMRIGHT", -2, -3)
    b.line:SetHeight(3)
    b.line:SetColorTexture(1, 0.82, 0.35, 1)
    return b
  end
  for i = 1, 3 do
    local b = tab(148, "TOPLEFT", 15 + (i - 1) * 153, -53, function()
      spec = i
      BC.db.bisSpec[CLASSES[class][1]] = i
    end)
    b.pic = icon(b, 18, 5, 0)
    specButtons[i] = b
  end
  for i, name in ipairs(PHASES) do
    phaseButtons[i] = tab(116, "TOPRIGHT", i == 1 and -135 or -15, -15, function() phase = i end)
    phaseButtons[i]:SetText(name)
  end

  -- hány darab van meg (csak a saját kasztodnál)
  local bar = CreateFrame("Frame", nil, p)
  bar:SetSize(176, 18)
  bar:SetPoint("TOPRIGHT", -15, -56)
  bar.back = bar:CreateTexture(nil, "BACKGROUND")
  bar.back:SetAllPoints()
  bar.back:SetColorTexture(0, 0, 0, 0.55)
  bar.fill = bar:CreateTexture(nil, "BORDER")
  bar.fill:SetPoint("TOPLEFT")
  bar.fill:SetPoint("BOTTOMLEFT")
  bar.fill:SetColorTexture(0.22, 0.62, 0.30, 0.9)
  bar.text = BC.Text(bar, "GameFontHighlightSmall", "CENTER", 0, 0)

  local empty = BC.Text(p, "GameFontDisableLarge", "CENTER", 0, 0)
  local legend = BC.Text(p, "GameFontDisableSmall", "TOPLEFT", 350, -389)
  legend:SetText("Pipa: viseled  |  Zsák: nálad van  |  Shift+katt: chatbe")

  draw = function()
    local c, colors = CLASSES[class], ITEM_QUALITY_COLORS
    for i, b in ipairs(classButtons) do
      b.ring:SetShown(i == class)
      b.pic:SetAlpha(i == class and 1 or 0.55)
    end
    for i, b in ipairs(specButtons) do
      b:SetText("    " .. c[3][i][1])
      b.pic:SetTexture("Interface\\Icons\\" .. c[3][i][2])
      b.line:SetShown(i == spec)
      b:SetAlpha(hasList(i) and 1 or 0.5)
    end
    for i, b in ipairs(phaseButtons) do b.line:SetShown(i == phase) end

    local list, manager = BC.BiSList(key()), BC.IsManager()
    editing = editing and manager
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    local any, total, have = next(list) ~= nil, 0, 0
    for i, s in ipairs(SLOTS) do
      local row, e = rows[i], list[s[1]]
      row.slot, row.entry, row.link = s[1], e, nil
      row:SetShown(any or editing)
      row.sel:SetShown(editing and selected == s[1])
      row:SetAlpha(e and 1 or 0.45)
      row.check:Hide()
      row.bag:Hide()
      if e then
        local name, link, quality = info(e.id)
        local color = colors and quality and colors[quality]
        row.link = link
        row.icon:SetTexture(getIcon and getIcon(e.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
        row.edge:SetColorTexture(color and color.r or 0.4, color and color.g or 0.4, color and color.b or 0.4, 1)
        row.name:SetText(name or e.name)
        row.name:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
        row.source:SetText("|cffffd100" .. s[2] .. "|r   " .. e.source .. (e.manual and "  |cff66ccff(kézi)|r" or ""))
        total = total + 1
        if c[1] == mine then
          local o = owned(e.id, s[1])
          if o > 0 then have = have + 1 end
          row.check:SetShown(o == 2)
          row.bag:SetShown(o == 1)
        end
      else
        row.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        row.edge:SetColorTexture(0.2, 0.2, 0.2, 1)
        row.name:SetText("nincs megadva")
        row.name:SetTextColor(0.6, 0.6, 0.6)
        row.source:SetText("|cffffd100" .. s[2] .. "|r")
      end
    end
    legend:SetShown(any or editing)
    empty:SetShown(not any and not editing)
    empty:SetText(c[3][spec][1] .. " " .. c[2] .. ": ehhez még nincs " .. PHASES[phase] .. " lista.")
    bar:SetShown(c[1] == mine and total > 0)
    bar.fill:SetWidth(math.max(1, 176 * have / math.max(1, total)))
    bar.text:SetText("Megvan: " .. have .. " / " .. total)
    edit.toggle:SetShown(manager)
    edit.toggle:SetText(editing and "Kész" or "Szerkesztés")
    for _, w in ipairs(edit) do w:SetShown(editing) end
  end

  -- a 17 slot két oszlopban, görgetés nélkül
  for i = 1, #SLOTS do
    local col, line = i > 9 and 1 or 0, (i - 1) % 9
    local row = CreateFrame("Button", nil, p)
    row:SetSize(316, 34)
    row:SetPoint("TOPLEFT", 15 + col * 322, -86 - line * 36)
    local back = row:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.35, 0.50, 0.90, line % 2 == 0 and 0.13 or 0.07)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(0.80, 0.66, 0.30, 0.18)
    row.sel = row:CreateTexture(nil, "BORDER")
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(0.80, 0.66, 0.30, 0.35)
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetSize(30, 30)
    row.edge:SetPoint("LEFT", 2, 0)
    row.icon = icon(row, 26, 4, 0)
    row.name = BC.Text(row, "GameFontHighlight", "TOPLEFT", 40, -4, 248)
    row.source = BC.Text(row, "GameFontDisableSmall", "BOTTOMLEFT", 40, 4, 270)
    row.check = row:CreateTexture(nil, "OVERLAY")
    row.check:SetSize(18, 18)
    row.check:SetPoint("TOPRIGHT", -5, -1)
    row.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    row.bag = row:CreateTexture(nil, "OVERLAY")
    row.bag:SetSize(16, 16)
    row.bag:SetPoint("TOPRIGHT", -6, -2)
    row.bag:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
    row:SetScript("OnClick", function(self)
      if self.link and IsModifiedClick and IsModifiedClick() then
        HandleModifiedItemClick(self.link)
      elseif editing then
        selected = self.slot
        draw()
      end
    end)
    row:SetScript("OnEnter", function(self)
      if not self.entry then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink("item:" .. self.entry.id)
      if self.entry.source ~= "" then GameTooltip:AddLine("Honnan: " .. self.entry.source, 1, 0.82, 0) end
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = row
  end

  -- szerkesztés: csak DKP joggal, gombra nyílik
  local credit = BC.Text(p, "GameFontDisableSmall", "BOTTOMLEFT", 15, 9)
  credit:SetText("Forrás: Wowhead, " .. BC.BIS_DATE)
  edit.toggle = BC.Button(p, "Szerkesztés", 120, function() editing, selected = not editing, nil; draw() end)
  edit.toggle:SetPoint("BOTTOMRIGHT", -15, 28)
  local item = BC.Input(p, 170)
  item:SetPoint("BOTTOMLEFT", 15, 29)
  local source = BC.Input(p, 150)
  source:SetPoint("LEFT", item, "RIGHT", 6, 0)
  local set = BC.Button(p, "Beállít", 80, function()
    if not selected then BC.Print("Elöbb kattints egy slotra.") return end
    local text = item:GetText()
    local id = tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
    if not id then BC.Print("Shift+katt egy tárgyra, vagy írd be az item ID-t.") return end
    BC.SetBiS(key(), selected, id, source:GetText())
    item:SetText(""); source:SetText("")
  end)
  set:SetPoint("LEFT", source, "RIGHT", 6, 0)
  local clear = BC.Button(p, "Visszaállít", 90, function()
    if selected then BC.SetBiS(key(), selected, 0, "") end
  end)
  clear:SetPoint("LEFT", set, "RIGHT", 6, 0)
  local hint = BC.Text(p, "GameFontNormalSmall", "BOTTOMLEFT", 190, 9)
  hint:SetText("Kattints egy slotra, majd: tárgy (Shift+katt vagy ID), honnan esik")
  edit[1], edit[2], edit[3], edit[4], edit[5] = item, source, set, clear, hint

  local function insert(link) if item:IsVisible() and link then item:SetText(link) end end
  if hooksecurefunc then
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
      hooksecurefunc(ChatFrameUtil, "InsertLink", function(l) if item:HasFocus() then insert(l) end end)
    elseif ChatEdit_InsertLink then
      hooksecurefunc("ChatEdit_InsertLink", function(l) if item:HasFocus() then insert(l) end end)
    end
  end

  -- a tárgyadatok egyenként érkeznek: összevonva rajzolunk újra
  local waiting
  p:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  p:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
  p:SetScript("OnEvent", function()
    if waiting or not p:IsVisible() then return end
    waiting = true
    C_Timer.After(0.2, function() waiting = false; if p:IsVisible() then draw() end end)
  end)
  firstSpec()
  p:SetScript("OnShow", function() BC.UpdateRanks(); draw(); BC.RequestSync() end)
  BC.RefreshBiS = function() if p:IsVisible() then draw() end end
end
