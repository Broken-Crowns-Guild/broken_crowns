local _, BC = ...

local MEDIA = "Interface\\AddOns\\BrokenCrowns\\Media\\"
local ART = { ["Molten Core"] = "mc", ["Onyxia's Lair"] = "onyxia", ["Blackwing Lair"] = "bwl",
  ["Zul'Gurub"] = "zg", ["Hyjal Summit"] = "hyjal", ["Barrow Deeps"] = "barrow", ["Upper Blackrock Spire"] = "ubrs" }
local RAIDS = { "Barrow Deeps", "Hyjal Summit", "Molten Core", "Onyxia's Lair", "Blackwing Lair",
  "Upper Blackrock Spire", "Zul'Gurub" }
local COLUMNS = { { "TANK", "Tank" }, { "HEAL", "Healer" }, { "MELEE", "Melee" }, { "RANGED", "Ranged" } }

local function classInfo(classFile)
  local c = classFile and RAID_CLASS_COLORS[classFile]
  local coords = classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
  local icon = ""
  if coords then
    icon = string.format("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:14:14:0:0:256:256:%d:%d:%d:%d|t ",
      coords[1] * 256, coords[2] * 256, coords[3] * 256, coords[4] * 256)
  end
  return icon, c and c.colorStr
end

function BC.BuildRaid(p)
  local cards, draw = {}, nil
  local scroll = CreateFrame("ScrollFrame", nil, p)
  scroll:SetPoint("TOPLEFT", 12, -10)
  scroll:SetSize(804, 408)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(804, 408)
  scroll:SetScrollChild(child)
  local empty = BC.Text(p, "GameFontDisableLarge", "CENTER", 0, 20)
  empty:SetText("Még nincs kiírt raid.")
  local offset, height = 0, 0

  local function card(i)
    if cards[i] then return cards[i] end
    local c = CreateFrame("Frame", nil, child)
    c:SetWidth(804)
    c.art = c:CreateTexture(nil, "BACKGROUND")
    c.art:SetAllPoints()
    local veil = c:CreateTexture(nil, "BORDER")
    veil:SetPoint("TOPLEFT", 3, -48)
    veil:SetPoint("BOTTOMRIGHT", -3, 3)
    veil:SetColorTexture(0, 0, 0, 0.55)
    c.title = c:CreateFontString(nil, "OVERLAY")
    c.title:SetFont("Fonts\\MORPHEUS.TTF", 24, "OUTLINE")
    c.title:SetPoint("TOPLEFT", 14, -8)
    c.title:SetTextColor(1, 0.9, 0.6)
    c.when = BC.Text(c, "GameFontHighlight", "TOPLEFT", 16, -34)
    c.count = BC.Text(c, "GameFontNormal", "TOPRIGHT", -14, -14)
    c.columns = {}
    for n = 1, 4 do
      local head = BC.Text(c, "GameFontNormal", "TOPLEFT", 16 + (n - 1) * 198, -54)
      local list = BC.Text(c, "GameFontHighlightSmall", "TOPLEFT", 16 + (n - 1) * 198, -72)
      list:SetJustifyH("LEFT")
      list:SetSpacing(3)
      c.columns[n] = { head = head, list = list }
    end
    c.no = BC.Text(c, "GameFontDisableSmall", "BOTTOMLEFT", 16, 34)
    c.no:SetWidth(770)
    c.no:SetJustifyH("LEFT")
    c.no:SetWordWrap(false)
    local all = { { "TANK", "Tank" }, { "HEAL", "Healer" }, { "MELEE", "Melee" }, { "RANGED", "Ranged" }, { "NO", "Nem jön" } }
    for n, role in ipairs(all) do
      local b = BC.Button(c, role[2], 120, function() BC.SignUp(c.id, role[1]); draw() end)
      b:SetPoint("BOTTOMLEFT", 14 + (n - 1) * 102, 9)
    end
    c.del = BC.Button(c, "Törlés", 110, function() StaticPopup_Show("BC_UNEVENT", c.title:GetText(), nil, c.id) end)
    c.del:SetPoint("BOTTOMRIGHT", -12, 9)
    cards[i] = c
    return c
  end

  draw = function()
    local events, signups = BC.db.events or {}, BC.db.signups or {}
    local class = {}
    for i = 1, (GetNumGuildMembers() or 0) do
      local name, _, _, _, _, _, _, _, _, _, classFile = GetGuildRosterInfo(i)
      if name then class[BC.Name(name)] = classFile end
    end
    local ids = {}
    for id, e in pairs(events) do
      if not e.deleted then ids[#ids + 1] = id end
    end
    table.sort(ids, function(a, b) return a > b end)
    height = 0
    for i, id in ipairs(ids) do
      local e, c = events[id], card(i)
      c.id = id
      local roles = { TANK = {}, HEAL = {}, MELEE = {}, RANGED = {}, NO = {} }
      for name, s in pairs(signups[id] or {}) do
        local role = s.role == "DPS" and "MELEE" or s.role
        if roles[role] then table.insert(roles[role], name) end
      end
      local rows, total = 1, 0
      local function line(name)
        local icon, col = classInfo(class[name])
        return icon .. (col and ("|c" .. col .. name .. "|r") or name)
      end
      for n, col in ipairs(COLUMNS) do
        local names = roles[col[1]]
        table.sort(names)
        local lines = {}
        for k, name in ipairs(names) do lines[k] = line(name) end
        c.columns[n].head:SetText(col[2] .. " (" .. #names .. ")")
        c.columns[n].list:SetText(table.concat(lines, "\n"))
        rows, total = math.max(rows, #names), total + #names
      end
      local no = {}
      for k, name in ipairs(roles.NO) do no[k] = line(name) end
      c.no:SetText(#no > 0 and ("Nem jön (" .. #no .. "): " .. table.concat(no, ", ")) or "")
      -- a kártya a jelentkezök számával együtt nö
      local h = 72 + rows * 17 + (#no > 0 and 20 or 0) + 38
      c:SetHeight(h)
      c.art:SetTexture(MEDIA .. "raid_" .. (ART[e.title] or "ubrs"))
      c.title:SetText(e.title)
      c.when:SetText(e.when)
      c.count:SetText(total .. " jelentkezö")
      c.del:SetShown(BC.CanRaid())
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", 0, -height)
      c:Show()
      height = height + h + 10
    end
    for i = #ids + 1, #cards do cards[i]:Hide() end
    child:SetHeight(math.max(408, height))
    offset = math.max(0, math.min(offset, height - 408))
    scroll:SetVerticalScroll(offset)
    empty:SetShown(#ids == 0)
  end

  -- új esemény ablak
  local picker = CreateFrame("Frame", nil, p, "BackdropTemplate")
  picker:SetSize(380, 330)
  picker:SetPoint("CENTER")
  picker:SetFrameStrata("DIALOG")
  picker:EnableMouse(true)
  BC.Skin(picker)
  BC.Text(picker, "GameFontNormalLarge", "TOP", 0, -18):SetText("Új raid esemény")
  local choice, choices = nil, {}
  for i, raid in ipairs(RAIDS) do
    local b = BC.Button(picker, raid, 210, function()
      choice = raid
      for n, other in ipairs(choices) do other:SetAlpha(RAIDS[n] == choice and 1 or 0.45) end
    end)
    b:SetPoint("TOPLEFT", i % 2 == 1 and 18 or 196, -52 - math.floor((i - 1) / 2) * 34)
    choices[i] = b
  end
  BC.Text(picker, "GameFontNormalSmall", "TOPLEFT", 22, -198):SetText("Idöpont (pl. 01.05 20:00)")
  local when = BC.Input(picker, 340)
  when:SetPoint("TOPLEFT", 20, -216)
  local ok = BC.Button(picker, "Létrehoz", 170, function()
    if not choice then BC.Print("Válassz raidet.") return end
    if BC.CreateEvent(choice, when:GetText()) then when:SetText(""); picker:Hide(); offset = 0; draw() end
  end)
  ok:SetPoint("BOTTOMLEFT", 30, 22)
  local cancel = BC.Button(picker, "Mégse", 170, function() picker:Hide() end)
  cancel:SetPoint("BOTTOMRIGHT", -30, 22)
  picker:Hide()
  local add = BC.Button(p, "Létrehozás", 180, function()
    choice = nil
    for _, b in ipairs(choices) do b:SetAlpha(1) end
    picker:Show()
  end)
  add:SetPoint("BOTTOMLEFT", 14, 14)

  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, math.min(offset - delta * 50, height - 408))
    scroll:SetVerticalScroll(offset)
  end)
  p:SetScript("OnShow", function() BC.UpdateRanks(); add:SetShown(BC.CanRaid()); draw(); BC.RequestSync() end)
  BC.RefreshRaid = function() if p:IsVisible() then add:SetShown(BC.CanRaid()); draw() end end
end

StaticPopupDialogs.BC_UNEVENT = {
  text = "Törlöd ezt az eseményt: %s?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, id) BC.DeleteEvent(id) end,
}
