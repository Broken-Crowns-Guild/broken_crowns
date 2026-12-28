local _, BC = ...

local MEDIA = "Interface\\AddOns\\BrokenCrowns\\Media\\"
local function db() BC.db.board = BC.db.board or {}; return BC.db.board end
local function clean(s, max) return (tostring(s or ""):gsub("[%^~|\n]", " ")):sub(1, max) end

local function encode(id, m)
  return table.concat({ "M", m.time, id, m.deleted and 1 or 0, m.author, m.text }, "^")
end

-- a nem törölt üzenetek, a legújabb elöl
local function sorted()
  local t = {}
  for id, m in pairs(db()) do
    if not m.deleted then t[#t + 1] = id end
  end
  table.sort(t, function(a, b) return a > b end)
  return t
end

local function read() BC.db.boardRead = BC.db.boardRead or {}; return BC.db.boardRead end

function BC.UnreadCount()
  local n = 0
  for id, m in pairs(db()) do
    if not m.deleted and not read()[id] then n = n + 1 end
  end
  return n
end

local function markRead()
  for id in pairs(db()) do read()[id] = true end
  if BC.UpdateBadge then BC.UpdateBadge() end
end

local function refresh()
  if BC.RefreshBoard then BC.RefreshBoard() end
  if BC.UpdateBadge then BC.UpdateBadge() end
end

function BC.PostMessage(text)
  if not BC.CanBoard() then BC.Print("Üzenetet csak Üzenöfal joggal lehet kiírni.") return end
  text = clean(text, 160):match("^%s*(.-)%s*$")
  if text == "" then return end
  local id = tostring(GetServerTime()) .. math.random(100, 999)
  db()[id] = { time = GetServerTime(), author = BC.UnitFullName("player"), text = text }
  BC.Push(encode(id, db()[id]))
  read()[id] = true
  refresh()
  return id
end

function BC.DeleteMessage(id)
  local m = db()[id]
  if not m or not BC.CanBoard() then return end
  m.deleted, m.time = true, math.max(GetServerTime(), m.time + 1)
  BC.Push(encode(id, m))
  refresh()
end

-- a szinkron üzeneteket a meglévö elosztóra kötjük rá
local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    C_Timer.After(math.random(4, 12), function()
      if not BC.CanBoard() then return end
      local ids = sorted()
      for i = 1, math.min(#ids, 30) do BC.Push(encode(ids[i], db()[ids[i]])) end
      for id, m in pairs(db()) do
        if m.deleted then BC.Push(encode(id, m)) end
      end
    end)
    return
  end
  local t, id, del, author, text = record:match("^M%^(%d+)%^(%d+)%^([01])%^([^%^]+)%^(.*)$")
  t = tonumber(t)
  if not t or not BC.CanBoard(sender) then return end
  local old = db()[id]
  if old and old.time >= t then return end
  db()[id] = { time = t, deleted = del == "1", author = author, text = text }
  if not old and del == "0" and GetServerTime() - t < 120 then
    BC.Print("Új üzenet az üzenöfalon (" .. author .. ")")
  end
  refresh()
end

function BC.BuildBoard(p)
  local cards, offset = {}, 0
  local input, post, hint, empty, draw

  empty = BC.Text(p, "GameFontDisableLarge", "CENTER", 0, 20)
  empty:SetText("Még nincs üzenet a falon.")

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
    seal:SetTexture(BC.LOGO or (MEDIA .. "logo"))
    local function ink(font, point, x, y, r, g, b)
      local t = BC.Text(c, font, point, x, y)
      t:SetTextColor(r, g, b)
      t:SetShadowOffset(0, 0)
      t:SetJustifyH("LEFT")
      return t
    end
    c.author = ink("GameFontNormalLarge", "TOPLEFT", 84, -9, 0.35, 0.08, 0.05)
    c.date = ink("GameFontNormalSmall", "TOPRIGHT", -40, -13, 0.36, 0.26, 0.12)
    c.text = ink("GameFontNormal", "TOPLEFT", 84, -38, 0.13, 0.08, 0.02)
    c.text:SetSize(696, 46)
    c.text:SetJustifyV("TOP")
    c.del = BC.Button(c, "X", 22, function() StaticPopup_Show("BC_UNPOST", nil, nil, c.id) end)
    c.del:SetPoint("TOPRIGHT", -8, -7)
    cards[i] = c
  end

  input = BC.Input(p, 660)
  input:SetPoint("BOTTOMLEFT", 15, 16)
  input:SetHeight(28)
  input:SetMaxBytes(160)
  post = BC.Button(p, "Kiírás a falra", 128, function()
    if BC.PostMessage(input:GetText()) then input:SetText(""); offset = 0; draw() end
  end)
  post:SetPoint("LEFT", input, "RIGHT", 10, 0)
  post:SetHeight(28)
  hint = BC.Text(p, "GameFontNormalSmall", "BOTTOMLEFT", 15, 50)
  hint:SetText("Új üzenet (rövid, kb. 150 karakter)")
  input:SetScript("OnEnterPressed", function() post:Click() end)

  draw = function()
    local ids, manager = sorted(), BC.CanBoard()
    offset = math.max(0, math.min(offset, #ids - 4))
    for i, c in ipairs(cards) do
      local id = ids[i + offset]
      c.id = id
      c:SetShown(id ~= nil)
      if id then
        local m = db()[id]
        c.author:SetText(m.author)
        c.date:SetText(date("%Y.%m.%d %H:%M", m.time))
        c.text:SetText(m.text)
        c.del:SetShown(manager)
      end
    end
    empty:SetShown(#ids == 0)
    for _, w in ipairs({ input, post, hint }) do w:SetShown(manager) end
  end

  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta; draw() end)
  p:SetScript("OnShow", function() BC.UpdateRanks(); draw(); markRead(); BC.RequestSync() end)
  BC.RefreshBoard = function() if p:IsVisible() then draw(); markRead() end end
end

StaticPopupDialogs.BC_UNPOST = {
  text = "Törlöd ezt az üzenetet?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, id) BC.DeleteMessage(id) end,
}
