local _, BC = ...

local function opt()
  BC.db.opt = BC.db.opt or { time = 0, snipe = 10, extend = 10, decay = false, pct = 10, week = 0 }
  return BC.db.opt
end
local function encode()
  local o = opt()
  return table.concat({ "O", o.time, o.snipe, o.extend, o.decay and 1 or 0, o.pct, o.week }, "^")
end
local function refresh() if BC.RefreshOptions then BC.RefreshOptions() end end
-- heti ciklus, szerdai váltással
local function week() return math.floor((GetServerTime() - 6 * 86400) / 604800) end

local function change(key, value, text)
  if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
  local o = opt()
  o[key] = value
  -- bekapcsoláskor az elsö decay a következö héten jön
  if key == "decay" and value then o.week = week() end
  o.time = math.max(GetServerTime(), o.time + 1)
  BC.Push(encode())
  BC.Log(text)
  refresh()
end

-- heti decay: csak a guild master gépe könyveli, hogy ne legyen dupla
function BC.WeeklyDecay()
  local o = opt()
  local _, _, rank = GetGuildInfo("player")
  if not (BC.IsMember() and rank == 0 and o.decay and BC.DKPSystemOn()) or week() <= o.week then return end
  local w, n = week(), 0
  for name, bal in pairs(BC.Balances()) do
    local cut = math.floor(bal * o.pct / 100)
    local id = "Decay-" .. w .. "-" .. name
    if cut > 0 and not BC.db.ledger[id] then
      BC.AddRaw(id, name, -cut, "heti decay " .. o.pct .. "%")
      n = n + 1
    end
  end
  o.week, o.time = w, math.max(GetServerTime(), o.time + 1)
  BC.Push(encode())
  if n > 0 then BC.Print("Heti decay levonva " .. n .. " játékostól (" .. o.pct .. "%).") end
end

-- a teljes DKP rendszer fökapcsolója (az egyenlegek és a log megmaradnak)
local function system() BC.db.system = BC.db.system or { time = 0, off = false }; return BC.db.system end
function BC.DKPSystemOn() return not system().off end

local function updated()
  if not BC.DKPSystemOn() and BC.StopAuction then BC.StopAuction() end
  refresh()
  if BC.RefreshHeader then BC.RefreshHeader() end
  if BC.RefreshDKP then BC.RefreshDKP() end
end

local function toggleSystem()
  if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
  local s = system()
  s.off, s.time = not s.off, math.max(GetServerTime(), s.time + 1)
  -- visszakapcsoláskor nem könyveljük utólag a kimaradt decayt
  if not s.off then opt().week = week() end
  BC.Push("Y^" .. s.time .. "^" .. (s.off and 1 or 0))
  BC.Log("DKP rendszer " .. (s.off and "kikapcsolva" or "bekapcsolva"))
  updated()
end

local function blocked()
  if BC.DKPSystemOn() then return false end
  BC.Print("A DKP rendszer ki van kapcsolva.")
  return true
end

local baseAdd, baseList, baseRaid, baseAuction, baseEnabled =
  BC.Add, BC.AwardList, BC.AwardRaid, BC.StartAuction, BC.DKPEnabled
-- a 0 pontos log bejegyzések kikapcsolva is bekerülnek
function BC.Add(player, amount, reason)
  if amount ~= 0 and blocked() then return end
  return baseAdd(player, amount, reason)
end
function BC.AwardList(...) if not blocked() then baseList(...) end end
function BC.AwardRaid(...) if not blocked() then baseRaid(...) end end
function BC.StartAuction(...) if not blocked() then baseAuction(...) end end
function BC.DKPEnabled(boss) return BC.DKPSystemOn() and baseEnabled(boss) end

local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  local st, off = record:match("^Y%^(%d+)%^([01])$")
  if st then
    if BC.IsManager(sender) and tonumber(st) > system().time then
      BC.db.system = { time = tonumber(st), off = off == "1" }
      updated()
    end
    return
  end
  if record == "H" then
    C_Timer.After(math.random(2, 5), function()
      if BC.IsManager() and system().time > 0 then BC.Push("Y^" .. system().time .. "^" .. (system().off and 1 or 0)) end
    end)
    C_Timer.After(math.random(3, 9), function()
      if BC.IsManager() and opt().time > 0 then BC.Push(encode()) end
    end)
    return
  end
  local t, snipe, extend, decay, pct, w = record:match("^O%^(%d+)%^(%d+)%^(%d+)%^([01])%^(%d+)%^(%d+)$")
  t = tonumber(t)
  if not t or not BC.IsManager(sender) or t <= opt().time then return end
  BC.db.opt = { time = t, snipe = tonumber(snipe), extend = tonumber(extend), decay = decay == "1",
    pct = tonumber(pct), week = tonumber(w) }
  refresh()
end

function BC.BuildOptions(p)
  local function label(y, text, font)
    local t = BC.Text(p, font or "GameFontNormal", "TOPLEFT", 24, y)
    t:SetText(text)
    return t
  end
  local function button(x, y, width, fn)
    local b = BC.Button(p, "", width, fn)
    b:SetPoint("TOPLEFT", x, y)
    return b
  end
  local function number(x, y, key, max, text)
    local e = BC.Input(p, 60)
    e:SetPoint("TOPLEFT", x, y)
    e:SetNumeric(true)
    e:SetScript("OnEnterPressed", function(self)
      local v = tonumber(self:GetText())
      if v and v >= 1 and v <= max then change(key, v, text .. ": " .. v) end
      self:ClearFocus()
      refresh()
    end)
    return e
  end

  label(-12, "Licit idejének kitolása", "GameFontNormalLarge")
  label(-46, "Ha ennyi idön belül jön licit:")
  local snipe = button(330, -40, 140, function()
    local nextValue = ({ [0] = 5, [5] = 10, [10] = 0 })[opt().snipe] or 10
    change("snipe", nextValue, "licit kitolás ablak: " .. nextValue .. " mp")
  end)
  label(-82, "Ennyivel tolódik ki (mp), Enter:")
  local extend = number(330, -76, "extend", 60, "licit kitolás mértéke")

  label(-136, "Heti decay", "GameFontNormalLarge")
  local toggle = button(24, -166, 200, function()
    change("decay", not opt().decay, "heti decay " .. (opt().decay and "ki" or "be"))
  end)
  label(-204, "Mértéke (%), Enter:")
  local pct = number(330, -198, "pct", 100, "heti decay százalék")
  label(-238, "Szerdánként, a guild master belépésekor vonja le.", "GameFontDisableSmall")

  label(-272, "DKP rendszer", "GameFontNormalLarge")
  local main = button(24, -300, 240, toggleSystem)
  label(-336, "Kikapcsolva nincs pontosztás, aukció, boss ablak és decay. Az egyenlegek megmaradnak.", "GameFontDisableSmall")

  -- pontok mentése és visszatöltése
  local head = BC.Text(p, "GameFontNormalLarge", "TOPLEFT", 500, -12)
  head:SetText("Pontok mentése")
  local win = CreateFrame("Frame", nil, p, "BackdropTemplate")
  win:SetSize(560, 400)
  win:SetPoint("CENTER")
  win:SetFrameStrata("DIALOG")
  win:EnableMouse(true)
  BC.Skin(win)
  BC.Text(win, "GameFontNormalLarge", "TOP", 0, -14):SetText("DKP export / import")
  BC.Text(win, "GameFontHighlightSmall", "TOPLEFT", 18, -40):SetText("Soronként: Név;pont   (másolás: Ctrl+C, beillesztés: Ctrl+V)")
  local scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 18, -62)
  scroll:SetSize(500, 280)
  local edit = CreateFrame("EditBox", nil, scroll)
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  edit:SetFontObject("ChatFontNormal")
  edit:SetWidth(500)
  edit:SetHeight(280)
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  scroll:SetScrollChild(edit)
  local function export()
    local lines = {}
    for name, v in pairs(BC.Balances()) do
      if v ~= 0 then lines[#lines + 1] = name .. ";" .. v end
    end
    table.sort(lines)
    edit:SetText(table.concat(lines, "\n"))
    edit:SetFocus()
    edit:HighlightText()
  end
  local function changes()
    local list, bal = {}, BC.Balances()
    for line in edit:GetText():gmatch("[^\r\n]+") do
      local name = line:match('^%s*"?([^;,\t"]+)')
      local value = line:match('[;,\t]%s*"?(%-?%d+)"?%s*$')
      if name and value then
        name = BC.MainOf((name:gsub("%s+$", "")))
        local diff = tonumber(value) - (bal[name] or 0)
        if diff ~= 0 then list[#list + 1] = { name = name, diff = diff } end
      end
    end
    return list
  end
  local b1 = BC.Button(win, "Export", 180, export)
  b1:SetPoint("BOTTOMLEFT", 18, 16)
  local b2 = BC.Button(win, "Import", 180, function()
    if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
    if not BC.DKPSystemOn() then BC.Print("Importhoz kapcsold be a DKP rendszert.") return end
    local list = changes()
    if #list == 0 then BC.Print("Nincs változás a beillesztett listában.") return end
    StaticPopup_Show("BC_IMPORT", #list, nil, list)
  end)
  b2:SetPoint("BOTTOM", 0, 16)
  local b3 = BC.Button(win, "Bezárás", 180, function() win:Hide() end)
  b3:SetPoint("BOTTOMRIGHT", -18, 16)
  win:Hide()
  local open = button(500, -40, 240, function() win:Show(); export() end)
  open:SetText("Export / Import")

  local function draw()
    local o = opt()
    main:SetText(BC.DKPSystemOn() and "DKP rendszer: BE" or "DKP rendszer: KI")
    snipe:SetText(o.snipe == 0 and "Kikapcsolva" or (o.snipe .. " mp"))
    extend:SetText(tostring(o.extend))
    toggle:SetText(o.decay and "Heti decay: BE" or "Heti decay: KI")
    pct:SetText(tostring(o.pct))
  end
  p:SetScript("OnShow", draw)
  BC.RefreshOptions = function() if p:IsVisible() then draw() end end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event)
  if event ~= "PLAYER_LOGIN" then return end
  opt()
  -- elöbb hagyunk idöt a szinkronra
  C_Timer.After(90, BC.WeeklyDecay)
  C_Timer.NewTicker(1800, BC.WeeklyDecay)
end)

StaticPopupDialogs.BC_IMPORT = {
  text = "%s játékos pontja változik az import szerint. Mehet?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, list)
    for _, c in ipairs(list) do BC.Add(c.name, c.diff, "import") end
    BC.Print("Import kész: " .. #list .. " játékos.")
  end,
}
