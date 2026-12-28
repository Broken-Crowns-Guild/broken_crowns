local _, BC = ...

local MEDIA = "Interface\\AddOns\\BrokenCrowns\\Media\\"
local function db() BC.db.market = BC.db.market or {}; return BC.db.market end
local function me() return BC.UnitFullName("player") end
local function clean(s, max) return (tostring(s or ""):gsub("[%^~|\n]", " ")):sub(1, max) end
local function refresh() if BC.RefreshMarket then BC.RefreshMarket() end end

local function encode(id, e)
  return table.concat({ "Z", e.time, id, e.deleted and 1 or 0, e.author, e.taker or "-", e.takenAt or 0, e.text }, "^")
end

local function save(id)
  local e = db()[id]
  e.time = math.max(GetServerTime(), e.time + 1)
  BC.Push(encode(id, e))
  refresh()
end

-- kérést bárki létrehozhat, az igénylö mindig a saját karakter
function BC.CreateRequest(text)
  text = clean(text, 130):match("^%s*(.-)%s*$")
  if text == "" then BC.Print("Írd be, mire van szükséged.") return end
  local id = tostring(GetServerTime()) .. math.random(100, 999)
  db()[id] = { time = GetServerTime(), author = me(), text = text }
  BC.Push(encode(id, db()[id]))
  refresh()
  return id
end

function BC.TakeRequest(id)
  local e = db()[id]
  if not e or e.deleted or e.author == me() then return end
  if e.taker then BC.Print("Ezt már elvállalta: " .. e.taker) return end
  e.taker, e.takenAt = me(), GetServerTime()
  save(id)
end

function BC.ReleaseRequest(id)
  local e = db()[id]
  if not e or e.taker ~= me() then return end
  e.taker, e.takenAt = nil, nil
  save(id)
end

-- törölni csak DKP joggal lehet
function BC.DeleteRequest(id)
  local e = db()[id]
  if not e or not BC.IsManager() then BC.Print("Törölni csak DKP joggal lehet.") return end
  e.deleted = true
  save(id)
end

local function receive(record, sender)
  local t, id, del, author, taker, takenAt, text =
    record:match("^Z%^(%d+)%^(%d+)%^([01])%^([^%^]+)%^([^%^]+)%^(%d+)%^(.*)$")
  t, takenAt = tonumber(t), tonumber(takenAt)
  if not t or not BC.IsGuildie(sender) then return end
  if taker == "-" then taker, takenAt = nil, nil end
  local old, manager = db()[id], BC.IsManager(sender)
  if del == "1" then
    if manager then db()[id] = { time = t, deleted = true, author = author, text = text }; refresh() end
    return
  end
  if not old then
    if sender ~= author and sender ~= taker and not manager then return end
    db()[id] = { time = t, author = author, taker = taker, takenAt = takenAt, text = text }
  else
    if old.deleted or t <= old.time then
      -- egyszerre elvállalt kérésnél az elsö nyer
      if not (not old.deleted and taker == sender and old.taker and takenAt and takenAt < old.takenAt) then return end
    end
    -- más vállalását nem lehet felülírni, csak a korábbi idöponttal
    if old.taker and taker and taker ~= old.taker and takenAt >= old.takenAt then return end
    if old.taker ~= taker and sender ~= taker and sender ~= old.taker and not manager then return end
    if old.author == me() and taker and old.taker ~= taker then
      BC.Print(taker .. " elvállalta a kérésedet: " .. old.text)
    end
    old.time, old.taker, old.takenAt = math.max(t, old.time), taker, takenAt
  end
  refresh()
end

local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    C_Timer.After(math.random(5, 18), function()
      local all = BC.IsManager()
      for id, e in pairs(db()) do
        if all or (not e.deleted and (e.author == me() or e.taker == me())) then BC.Push(encode(id, e)) end
      end
    end)
  elseif record:sub(1, 2) == "Z^" then
    receive(record, sender)
  end
end

function BC.BuildMarket(p)
  local cards, offset = {}, 0
  local draw

  local empty = BC.Text(p, "GameFontDisableLarge", "CENTER", 0, 0)
  empty:SetText("Még nincs kérés a piacon.")

  -- kitöltendö ürlap
  local form = CreateFrame("Frame", nil, p, "BackdropTemplate")
  form:SetSize(440, 210)
  form:SetPoint("CENTER")
  form:SetFrameStrata("DIALOG")
  form:EnableMouse(true)
  BC.Skin(form)
  BC.Border(form, 440, 210, 14)
  BC.Text(form, "GameFontNormalLarge", "TOP", 0, -20):SetText("Új kérés")
  local who = BC.Text(form, "GameFontHighlight", "TOPLEFT", 24, -56)
  BC.Text(form, "GameFontNormalSmall", "TOPLEFT", 24, -88):SetText("Mire van szükséged?")
  local input = BC.Input(form, 392)
  input:SetPoint("TOPLEFT", 24, -108)
  input:SetHeight(28)
  input:SetMaxBytes(130)
  local ok = BC.Button(form, "Létrehoz", 170, function()
    if BC.CreateRequest(input:GetText()) then input:SetText(""); form:Hide(); offset = 0; draw() end
  end)
  ok:SetPoint("BOTTOMLEFT", 40, 22)
  local cancel = BC.Button(form, "Mégse", 170, function() form:Hide() end)
  cancel:SetPoint("BOTTOMRIGHT", -40, 22)
  input:SetScript("OnEnterPressed", function() ok:Click() end)
  form:Hide()

  local add = BC.Button(p, "Új kérés", 180, function()
    who:SetText("Igénylö: " .. me())
    form:Show()
    input:SetFocus()
  end)
  add:SetPoint("BOTTOMLEFT", 15, 14)
  local info = BC.Text(p, "GameFontDisableSmall", "BOTTOMRIGHT", -20, 20)

  for i = 1, 4 do
    local c = CreateFrame("Frame", nil, p)
    c:SetSize(798, 90)
    c:SetPoint("TOPLEFT", 15, -8 - (i - 1) * 94)
    local back = c:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetTexture(MEDIA .. "scroll")
    local seal = c:CreateTexture(nil, "ARTWORK")
    seal:SetSize(62, 62)
    seal:SetPoint("LEFT", 10, 0)
    seal:SetTexture(BC.LOGO)
    local function ink(font, x, y, r, g, b)
      local t = BC.Text(c, font, "TOPLEFT", x, y)
      t:SetTextColor(r, g, b)
      t:SetShadowOffset(0, 0)
      t:SetJustifyH("LEFT")
      return t
    end
    c.author = ink("GameFontNormalLarge", 84, -9, 0.35, 0.08, 0.05)
    c.date = ink("GameFontNormalSmall", 420, -13, 0.36, 0.26, 0.12)
    c.text = ink("GameFontNormal", 84, -36, 0.13, 0.08, 0.02)
    c.text:SetSize(520, 28)
    c.text:SetJustifyV("TOP")
    c.check = c:CreateTexture(nil, "ARTWORK")
    c.check:SetSize(22, 22)
    c.check:SetPoint("BOTTOMLEFT", 82, 4)
    c.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    c.taken = ink("GameFontNormal", 108, -68, 0.05, 0.35, 0.08)
    c.take = BC.Button(c, "Elvállalom", 150, function() BC.TakeRequest(c.id); draw() end)
    c.take:SetPoint("BOTTOMRIGHT", -14, 12)
    c.release = BC.Button(c, "Visszaadom", 150, function() BC.ReleaseRequest(c.id); draw() end)
    c.release:SetPoint("BOTTOMRIGHT", -14, 12)
    c.del = BC.Button(c, "X", 22, function() StaticPopup_Show("BC_UNREQUEST", nil, nil, c.id) end)
    c.del:SetPoint("TOPRIGHT", -8, -7)
    cards[i] = c
  end

  draw = function()
    local ids = {}
    for id, e in pairs(db()) do
      if not e.deleted then ids[#ids + 1] = id end
    end
    -- a nyitott kérések elöl, azon belül a legújabb
    table.sort(ids, function(a, b)
      local x, y = db()[a].taker and 1 or 0, db()[b].taker and 1 or 0
      if x ~= y then return x < y end
      return a > b
    end)
    offset = math.max(0, math.min(offset, #ids - 4))
    local name, manager = me(), BC.IsManager()
    for i, c in ipairs(cards) do
      local id = ids[i + offset]
      c.id = id
      c:SetShown(id ~= nil)
      if id then
        local e = db()[id]
        c.author:SetText(e.author)
        c.date:SetText(date("%Y.%m.%d %H:%M", tonumber(id:sub(1, -4))))
        c.text:SetText(e.text)
        c.check:SetShown(e.taker ~= nil)
        c.taken:SetText(e.taker and ("Elvállalta: " .. e.taker) or "")
        c.take:SetShown(not e.taker and e.author ~= name)
        c.release:SetShown(e.taker == name)
        c.del:SetShown(manager)
      end
    end
    empty:SetShown(#ids == 0)
    info:SetText(#ids .. " kérés  ·  görgess a többihez")
  end

  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta; draw() end)
  p:SetScript("OnShow", function() BC.UpdateRanks(); draw(); BC.RequestSync() end)
  BC.RefreshMarket = function() if p:IsVisible() then draw() end end
end

StaticPopupDialogs.BC_UNREQUEST = {
  text = "Törlöd ezt a kérést?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, id) BC.DeleteRequest(id) end,
}
