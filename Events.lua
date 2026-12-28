local _, BC = ...

local MEDIA = "Interface\\AddOns\\BrokenCrowns\\Media\\"
local function db() BC.db.happenings = BC.db.happenings or {}; return BC.db.happenings end
local function me() return BC.UnitFullName("player") end
local function clean(s, max) return (tostring(s or ""):gsub("[%^~|\n]", " ")):sub(1, max) end
local function refresh() if BC.RefreshEvents then BC.RefreshEvents() end end

local function encode(id, e)
  return table.concat({ "e", e.time, id, e.deleted and 1 or 0, e.title, e.when, e.desc }, "^")
end
local function encodeSign(id, name, s) return table.concat({ "g", s.time, id, name, s.yes and 1 or 0 }, "^") end

function BC.CreateHappening(title, when, desc)
  if not BC.CanRaid() then BC.Print("Ehhez Esemény jog kell.") return end
  title, when, desc = clean(title, 40), clean(when, 30), clean(desc, 90)
  if title == "" or when == "" then BC.Print("Add meg a nevet és az idöpontot.") return end
  local id = tostring(GetServerTime()) .. math.random(100, 999)
  db()[id] = { time = GetServerTime(), title = title, when = when, desc = desc, signs = {} }
  BC.Push(encode(id, db()[id]))
  refresh()
  return id
end

function BC.DeleteHappening(id)
  local e = db()[id]
  if not e or not BC.CanRaid() then return end
  e.deleted, e.time = true, math.max(GetServerTime(), e.time + 1)
  BC.Push(encode(id, e))
  refresh()
end

function BC.JoinHappening(id, yes)
  local e = db()[id]
  if not e then return end
  local old = e.signs[me()]
  e.signs[me()] = { time = math.max(GetServerTime(), old and old.time + 1 or 0), yes = yes }
  BC.Push(encodeSign(id, me(), e.signs[me()]))
  refresh()
end

local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    C_Timer.After(math.random(4, 14), function()
      local all = BC.CanRaid()
      for id, e in pairs(db()) do
        if all and e.title then BC.Push(encode(id, e)) end
        for name, s in pairs(e.signs) do
          if all or name == me() then BC.Push(encodeSign(id, name, s)) end
        end
      end
    end)
    return
  end
  local t, id, del, title, when, desc = record:match("^e%^(%d+)%^(%d+)%^([01])%^([^%^]*)%^([^%^]*)%^([^%^]*)$")
  if t then
    local old = db()[id]
    if not BC.CanRaid(sender) or (old and old.time >= tonumber(t)) then return end
    db()[id] = { time = tonumber(t), deleted = del == "1", title = title, when = when, desc = desc,
      signs = old and old.signs or {} }
    refresh()
    return
  end
  local st, eid, name, yes = record:match("^g%^(%d+)%^(%d+)%^([^%^]+)%^([01])$")
  if st and db()[eid] and (name == sender or BC.CanRaid(sender)) then
    local old = db()[eid].signs[name]
    if not old or old.time < tonumber(st) then
      db()[eid].signs[name] = { time = tonumber(st), yes = yes == "1" }
      refresh()
    end
  end
end

function BC.BuildEvents(p)
  local cards, offset, height, draw = {}, 0, 0, nil
  local scroll = CreateFrame("ScrollFrame", nil, p)
  scroll:SetPoint("TOPLEFT", 12, -10)
  scroll:SetSize(804, 408)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(804, 408)
  scroll:SetScrollChild(child)
  local empty = BC.Text(p, "GameFontDisableLarge", "CENTER", 0, 20)
  empty:SetText("Még nincs kiírt esemény.")

  local function card(i)
    if cards[i] then return cards[i] end
    local c = CreateFrame("Frame", nil, child)
    c:SetWidth(804)
    local back = c:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetTexture(MEDIA .. "scroll")
    local function ink(font, point, x, y, r, g, b, w)
      local t = BC.Text(c, font, point, x, y)
      t:SetTextColor(r, g, b)
      t:SetShadowOffset(0, 0)
      t:SetJustifyH("LEFT")
      if w then t:SetWidth(w) end
      return t
    end
    c.title = ink("GameFontNormalLarge", "TOPLEFT", 24, -10, 0.35, 0.08, 0.05)
    c.when = ink("GameFontNormal", "TOPRIGHT", -24, -12, 0.36, 0.26, 0.12)
    c.desc = ink("GameFontNormal", "TOPLEFT", 24, -34, 0.13, 0.08, 0.02, 750)
    c.yes = ink("GameFontNormal", "TOPLEFT", 24, -62, 0.05, 0.32, 0.08, 750)
    c.no = ink("GameFontNormal", "BOTTOMLEFT", 24, 34, 0.45, 0.08, 0.05, 750)
    local join = BC.Button(c, "Jövök", 130, function() BC.JoinHappening(c.id, true); draw() end)
    join:SetPoint("BOTTOMLEFT", 22, 9)
    local skip = BC.Button(c, "Nem jövök", 130, function() BC.JoinHappening(c.id, false); draw() end)
    skip:SetPoint("LEFT", join, "RIGHT", 8, 0)
    c.del = BC.Button(c, "Törlés", 110, function() StaticPopup_Show("BC_UNHAPPEN", nil, nil, c.id) end)
    c.del:SetPoint("BOTTOMRIGHT", -18, 9)
    cards[i] = c
    return c
  end

  draw = function()
    local ids = {}
    for id, e in pairs(db()) do
      if not e.deleted then ids[#ids + 1] = id end
    end
    table.sort(ids, function(a, b) return a > b end)
    height = 0
    for i, id in ipairs(ids) do
      local e, c = db()[id], card(i)
      c.id = id
      local yes, no = {}, {}
      for name, s in pairs(e.signs) do table.insert(s.yes and yes or no, name) end
      table.sort(yes)
      table.sort(no)
      -- a sorok számát a névlista hosszából becsüljük
      local text = "Jön (" .. #yes .. "): " .. table.concat(yes, ", ")
      local rows = math.max(1, math.ceil(#text / 100))
      local h = 62 + rows * 17 + (#no > 0 and 20 or 0) + 40
      c:SetHeight(h)
      c.title:SetText(e.title)
      c.when:SetText(e.when)
      c.desc:SetText(e.desc)
      c.yes:SetText(text)
      c.no:SetText(#no > 0 and ("Nem jön: " .. table.concat(no, ", ")) or "")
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

  local form = CreateFrame("Frame", nil, p, "BackdropTemplate")
  form:SetSize(440, 260)
  form:SetPoint("CENTER")
  form:SetFrameStrata("DIALOG")
  form:EnableMouse(true)
  BC.Skin(form)
  BC.Text(form, "GameFontNormalLarge", "TOP", 0, -18):SetText("Új esemény")
  local inputs = {}
  for i, label in ipairs({ "Név (pl. Bújócska event)", "Idöpont (pl. 01.05 20:00)", "Leírás (nem kötelezö)" }) do
    BC.Text(form, "GameFontNormalSmall", "TOPLEFT", 24, -52 - (i - 1) * 50):SetText(label)
    inputs[i] = BC.Input(form, 392)
    inputs[i]:SetPoint("TOPLEFT", 24, -68 - (i - 1) * 50)
  end
  inputs[3]:SetMaxBytes(90)
  local ok = BC.Button(form, "Létrehoz", 170, function()
    if BC.CreateHappening(inputs[1]:GetText(), inputs[2]:GetText(), inputs[3]:GetText()) then
      for _, e in ipairs(inputs) do e:SetText("") end
      form:Hide(); offset = 0; draw()
    end
  end)
  ok:SetPoint("BOTTOMLEFT", 40, 20)
  local cancel = BC.Button(form, "Mégse", 170, function() form:Hide() end)
  cancel:SetPoint("BOTTOMRIGHT", -40, 20)
  form:Hide()
  local add = BC.Button(p, "Új esemény", 180, function() form:Show() end)
  add:SetPoint("BOTTOMLEFT", 14, 14)

  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, math.min(offset - delta * 50, height - 408))
    scroll:SetVerticalScroll(offset)
  end)
  p:SetScript("OnShow", function() BC.UpdateRanks(); add:SetShown(BC.CanRaid()); draw(); BC.RequestSync() end)
  BC.RefreshEvents = function() if p:IsVisible() then add:SetShown(BC.CanRaid()); draw() end end
end

StaticPopupDialogs.BC_UNHAPPEN = {
  text = "Törlöd ezt az eseményt?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, id) BC.DeleteHappening(id) end,
}
