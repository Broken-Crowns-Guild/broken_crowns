local _, BC = ...

local COLORS = { { 1, 1, 1 }, { 1, 0.15, 0.1 }, { 0.2, 1, 0.3 }, { 0.25, 0.6, 1 }, { 1, 0.85, 0.1 } }
local COLOR_NAMES = { "Fehér", "Piros", "Zöld", "Kék", "Sárga" }
local function db() BC.db.tactics = BC.db.tactics or {}; return BC.db.tactics end
local function clean(s) return (tostring(s or ""):gsub("[%^~|;\n]", " ")):sub(1, 40) end
local function secret(v) return issecretvalue and issecretvalue(v) end

-- egy rajz szöveggé: térkép;S<szín>,x,y,...;M<jel>,x,y
local function pack(t)
  local parts = { tostring(t.map or 0) }
  for _, s in ipairs(t.strokes) do parts[#parts + 1] = "S" .. s.c .. "," .. table.concat(s.pts, ",") end
  for _, m in ipairs(t.marks) do parts[#parts + 1] = "M" .. m.n .. "," .. m.x .. "," .. m.y end
  return table.concat(parts, ";")
end

local function unpackDrawing(text)
  local t = { map = 0, strokes = {}, marks = {} }
  for part in text:gmatch("[^;]+") do
    local kind = part:sub(1, 1)
    local nums = {}
    for n in part:gmatch("%d+") do nums[#nums + 1] = tonumber(n) end
    if kind == "S" then
      local s = { c = table.remove(nums, 1), pts = nums }
      t.strokes[#t.strokes + 1] = s
    elseif kind == "M" and #nums == 3 then
      t.marks[#t.marks + 1] = { n = nums[1], x = nums[2], y = nums[3] }
    elseif nums[1] then
      t.map = nums[1]
    end
  end
  return t
end

-- rajzvászon: a koordináták 0..1000 közöttiek, így bármilyen méretben kirajzolható
local function canvas(parent, w, h)
  local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  c:SetSize(w, h)
  BC.Skin(c)
  if c.SetClipsChildren then c:SetClipsChildren(true) end
  local tiles, lines, icons = {}, {}, {}
  local used = 0

  local function background(map)
    for _, t in ipairs(tiles) do t:Hide() end
    local layers = map > 0 and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(map)
    local files = layers and C_Map.GetMapArtLayerTextures(map, 1)
    if not files then return end
    local l = layers[1]
    local cols = math.ceil(l.layerWidth / l.tileWidth)
    local sx, sy = w / l.layerWidth, h / l.layerHeight
    for i, file in ipairs(files) do
      local t = tiles[i] or c:CreateTexture(nil, "BORDER")
      tiles[i] = t
      t:SetTexture(file)
      t:SetSize(l.tileWidth * sx, l.tileHeight * sy)
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", ((i - 1) % cols) * l.tileWidth * sx, -math.floor((i - 1) / cols) * l.tileHeight * sy)
      t:Show()
    end
  end

  function c:Segment(color, x1, y1, x2, y2)
    used = used + 1
    local line = lines[used]
    if not line then
      line = self:CreateLine(nil, "ARTWORK")
      lines[used] = line
    end
    local rgb = COLORS[color] or COLORS[1]
    line:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
    line:SetThickness(3)
    line:SetStartPoint("TOPLEFT", self, x1 * w / 1000, -y1 * h / 1000)
    line:SetEndPoint("TOPLEFT", self, x2 * w / 1000, -y2 * h / 1000)
    line:Show()
  end

  function c:Draw(t)
    background(t.map or 0)
    for _, line in ipairs(lines) do line:Hide() end
    used = 0
    for _, s in ipairs(t.strokes) do
      for i = 1, #s.pts - 3, 2 do self:Segment(s.c, s.pts[i], s.pts[i + 1], s.pts[i + 2], s.pts[i + 3]) end
    end
    for i, m in ipairs(t.marks) do
      local icon = icons[i] or self:CreateTexture(nil, "OVERLAY")
      icons[i] = icon
      icon:SetSize(w / 24, w / 24)
      icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. m.n)
      icon:ClearAllPoints()
      icon:SetPoint("CENTER", self, "TOPLEFT", m.x * w / 1000, -m.y * h / 1000)
      icon:Show()
    end
    for i = #t.marks + 1, #icons do icons[i]:Hide() end
  end
  return c
end

local popup, lastShown = nil, {}
function BC.ShowTactic(boss)
  local data = db()[boss]
  if not data then return end
  if not popup then
    popup = CreateFrame("Frame", "BrokenCrownsTacticFrame", UIParent, "BackdropTemplate")
    popup:SetSize(560, 420)
    popup:SetPoint("TOP", 0, -120)
    popup:SetFrameStrata("DIALOG")
    popup:SetMovable(true)
    popup:EnableMouse(true)
    popup:RegisterForDrag("LeftButton")
    popup:SetScript("OnDragStart", popup.StartMoving)
    popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
    BC.Skin(popup)
    popup.title = BC.Text(popup, "GameFontNormalLarge", "TOP", 0, -14)
    popup.canvas = canvas(popup, 540, 360)
    popup.canvas:SetPoint("TOPLEFT", 10, -44)
    local x = BC.Button(popup, "X", 24, function() popup:Hide() end)
    x:SetPoint("TOPRIGHT", -8, -8)
  end
  popup.title:SetText("Taktika: " .. boss)
  popup.canvas:Draw(unpackDrawing(data.drawing))
  popup:Show()
end

local function send(boss)
  local d = db()[boss]
  local text, size = d.drawing, 160
  local n = math.max(1, math.ceil(#text / size))
  for i = 1, n do
    BC.Push(table.concat({ "t", d.time, boss, i, n, text:sub((i - 1) * size + 1, i * size) }, "^"))
  end
end

local incoming, wanted = {}, {}
local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    C_Timer.After(math.random(15, 45), function()
      if not BC.CanRaid() then return end
      for boss in pairs(db()) do send(boss) end
    end)
    return
  end
  local show = record:match("^s%^(.+)$")
  if show then
    if BC.CanRaid(sender) and BC.InMyRaid(sender) then
      -- ha a rajz még úton van, a megérkezésekor nyílik meg
      wanted[show] = true
      BC.ShowTactic(show)
    end
    return
  end
  local t, boss, i, n, chunk = record:match("^t%^(%d+)%^([^%^]+)%^(%d+)%^(%d+)%^(.*)$")
  t, i, n = tonumber(t), tonumber(i), tonumber(n)
  if not t or not BC.CanRaid(sender) or (db()[boss] and db()[boss].time >= t) then return end
  local key = sender .. boss .. t
  incoming[key] = incoming[key] or {}
  incoming[key][i] = chunk
  for part = 1, n do
    if not incoming[key][part] then return end
  end
  db()[boss] = { time = t, drawing = table.concat(incoming[key], "", 1, n) }
  incoming[key] = nil
  if wanted[boss] then BC.ShowTactic(boss) end
  if BC.RefreshTactics then BC.RefreshTactics() end
end

function BC.BuildTactics(p)
  local drawing = { map = 0, strokes = {}, marks = {} }
  local color, mark, stroke, points = 2, 0, nil, 0
  local board = canvas(p, 630, 420)
  board:SetPoint("TOPLEFT", 12, -38)
  board:EnableMouse(true)

  BC.Text(p, "GameFontNormal", "TOPLEFT", 14, -14):SetText("Boss neve:")
  local name = BC.Input(p, 300)
  name:SetPoint("TOPLEFT", 100, -8)

  local function redraw() board:Draw(drawing) end
  local function cursor()
    local x, y = GetCursorPosition()
    local s = board:GetEffectiveScale()
    local px = (x / s - board:GetLeft()) / board:GetWidth() * 1000
    local py = (board:GetTop() - y / s) / board:GetHeight() * 1000
    return math.floor(math.max(0, math.min(1000, px))), math.floor(math.max(0, math.min(1000, py)))
  end
  board:SetScript("OnMouseDown", function()
    if not BC.CanRaid() then return end
    local x, y = cursor()
    if mark > 0 then
      if #drawing.marks < 30 then drawing.marks[#drawing.marks + 1] = { n = mark, x = x, y = y } end
      redraw()
      return
    end
    stroke = { c = color, pts = { x, y } }
    drawing.strokes[#drawing.strokes + 1] = stroke
  end)
  board:SetScript("OnMouseUp", function() stroke = nil end)
  board:SetScript("OnUpdate", function()
    if not stroke then return end
    local x, y = cursor()
    local n = #stroke.pts
    local lx, ly = stroke.pts[n - 1], stroke.pts[n]
    -- ritkított pontok, hogy a küldés gyors maradjon
    if (x - lx) ^ 2 + (y - ly) ^ 2 < 200 or points > 600 then return end
    stroke.pts[n + 1], stroke.pts[n + 2] = x, y
    points = points + 1
    board:Segment(stroke.c, lx, ly, x, y)
  end)

  local tools = {}
  local function button(text, y, fn, w, x)
    local b = BC.Button(p, text, w or 200, fn)
    b:SetPoint("TOPLEFT", x or 654, y)
    tools[#tools + 1] = b
    return b
  end
  local colorButton = button("", -38, function() color = color % #COLORS + 1; mark = 0; BC.RefreshTactics() end)
  for i = 1, 8 do
    local b = CreateFrame("Button", nil, p)
    b:SetSize(32, 32)
    b:SetPoint("TOPLEFT", 654 + ((i - 1) % 4) * 39, -68 - math.floor((i - 1) / 4) * 36)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints()
    t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function() mark = mark == i and 0 or i; BC.RefreshTactics() end)
    tools[#tools + 1] = b
  end
  local mode = BC.Text(p, "GameFontNormalSmall", "TOPLEFT", 654, -142)
  button("Visszavonás", -164, function()
    if #drawing.marks > 0 and mark > 0 then table.remove(drawing.marks) else table.remove(drawing.strokes) end
    redraw()
  end)
  button("Mindent töröl", -190, function() drawing.strokes, drawing.marks, points = {}, {}, 0; redraw() end)
  button("Jelenlegi térkép", -224, function()
    local id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not id then BC.Print("Itt nincs térkép.") return end
    drawing.map = id
    redraw()
  end)
  button("Üres tábla", -250, function() drawing.map = 0; redraw() end)

  local function save()
    local boss = clean(name:GetText()):match("^%s*(.-)%s*$")
    if boss == "" then BC.Print("Írd be a boss nevét (pontosan úgy, ahogy a játékban látod).") return end
    db()[boss] = { time = math.max(GetServerTime(), db()[boss] and db()[boss].time + 1 or 0), drawing = pack(drawing) }
    send(boss)
    BC.Print("Taktika mentve és küldve: " .. boss)
    BC.RefreshTactics()
    return boss
  end
  button("Mentés és küldés", -290, save)
  button("Megmutatom a raidnek", -316, function()
    if not IsInRaid() then BC.Print("Nem vagy raidben.") return end
    local boss = save()
    if boss then BC.Push("s^" .. boss); BC.ShowTactic(boss) end
  end)

  local saved, index = {}, 0
  local list
  list = BC.Button(p, "", 200, function()
    wipe(saved)
    for boss in pairs(db()) do saved[#saved + 1] = boss end
    table.sort(saved)
    if #saved == 0 then BC.Print("Még nincs mentett taktika.") return end
    index = index % #saved + 1
    local boss = saved[index]
    name:SetText(boss)
    drawing = unpackDrawing(db()[boss].drawing)
    redraw()
  end)
  list:SetPoint("TOPLEFT", 654, -356)
  local hint = BC.Text(p, "GameFontDisableSmall", "TOPLEFT", 654, -384, 165)
  hint:SetWordWrap(true)
  hint:SetText("A mentett rajz magától felugrik, ha célba veszed a bosst.")

  BC.RefreshTactics = function()
    if not p:IsVisible() then return end
    local c = COLORS[color]
    colorButton:SetText("Toll: " .. COLOR_NAMES[color])
    colorButton:GetFontString():SetTextColor(c[1], c[2], c[3])
    mode:SetText(mark > 0 and "Jelölö lerakása (katt újra: toll)" or "Rajzolás")
    list:SetText("Mentett taktikák")
    for _, b in ipairs(tools) do b:SetShown(BC.CanRaid()) end
  end
  p:SetScript("OnShow", function() BC.UpdateRanks(); BC.RefreshTactics(); redraw(); BC.RequestSync() end)
end

-- a boss célba vételekor, harcon kívül felugrik a mentett rajz
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:SetScript("OnEvent", function(_, event)
  if event ~= "PLAYER_TARGET_CHANGED" or not BC.db or not BC.IsMember() then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if not IsInRaid() and not IsInGroup() then return end
  local target = UnitName("target")
  if not target or secret(target) or not db()[target] then return end
  if GetTime() - (lastShown[target] or -1000) < 300 then return end
  lastShown[target] = GetTime()
  BC.ShowTactic(target)
end)
