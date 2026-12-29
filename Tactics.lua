local _, BC = ...

local MEDIA = "Interface\\AddOns\\BrokenCrowns\\Media\\"
local COLORS = { {1,1,1}, {0.93,0.11,0.14}, {1,0.5,0.15}, {1,0.95,0}, {0.13,0.69,0.3}, {0,0.64,0.91},
  {0.25,0.28,0.8}, {0.64,0.29,0.64}, {1,0.68,0.79}, {0.73,0.48,0.34}, {0.5,0.5,0.5}, {0,0,0} }
local RAIDS = {
  { "Hyjal Summit", { "Bandalar", "Ancient of Decay", "Time-Lost Battalion", "Sylvestris Dusksong", "Old Gloomlurker",
    "Gharalis the Abyssal", "Kathris the Haunted", "Anara Chillwind", "Elder Minderel", "Tracker Stillwind",
    "Council of Thorns", "Nythus the Dreambound", "The Wild King" } },
  { "Barrow Deeps", { "Chillhowl", "Elder Tangleclaw", "Khalith & Arrax", "Well of Sorrow", "Amethrax",
    "Del'lynar Songwood", "Ravus and Darlissa", "Sonya Darkhallow", "Umbrinoth" } },
  { "Onyxia's Lair", { "Onyxia" } },
}
-- saját bossképek: { fájl, szélesség/magasság }
local IMAGES = { ["Khalith & Arrax"] = { "khalith_arrax", 1.7768 } }
-- a célpont neve -> melyik taktika
local ALIAS = { ["Khalith the Dreadspinner"] = "Khalith & Arrax", ["Khalith"] = "Khalith & Arrax",
  ["Arrax"] = "Khalith & Arrax" }
local function db() BC.db.tactics = BC.db.tactics or {}; return BC.db.tactics end
local function clean(s) return (tostring(s or ""):gsub("[%^~|;,\n]", " ")):sub(1, 40) end
local function secret(v) return issecretvalue and issecretvalue(v) end

-- egy rajz szöveggé: térkép;<fajta><szín>,<vastagság>,x,y,...
local function pack(t)
  local parts = { tostring(t.map or 0) }
  for _, o in ipairs(t.items) do
    local s = o.k .. o.c .. "," .. o.w .. "," .. table.concat(o.pts, ",")
    if o.k == "T" then s = s .. "," .. o.text end
    parts[#parts + 1] = s
  end
  return table.concat(parts, ";")
end

local function unpackDrawing(text)
  local t = { map = 0, items = {} }
  for part in text:gmatch("[^;]+") do
    local kind, rest = part:sub(1, 1), part:sub(2)
    if kind:match("%d") then
      t.map = tonumber(part) or 0
    else
      local fields = {}
      for v in rest:gmatch("[^,]+") do fields[#fields + 1] = v end
      local o = { k = kind, pts = {} }
      if kind == "S" or kind == "M" then
        -- a 0.26-os formátum: S szín,pontok és M jel,x,y
        o.k, o.c, o.w = kind == "S" and "P" or "M", tonumber(fields[1]) or 1, 3
        for i = 2, #fields do o.pts[#o.pts + 1] = tonumber(fields[i]) end
      else
        o.c, o.w = tonumber(fields[1]) or 1, tonumber(fields[2]) or 3
        local last = #fields
        if kind == "T" then o.text, last = fields[last], last - 1 end
        for i = 3, last do o.pts[#o.pts + 1] = tonumber(fields[i]) end
      end
      if #o.pts >= 2 then t.items[#t.items + 1] = o end
    end
  end
  return t
end

-- vászon: 0..1000 közötti koordináták, így bármilyen méretben kirajzolható
local function canvas(parent, w, h)
  local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  c:SetSize(w, h)
  BC.Skin(c)
  if c.SetClipsChildren then c:SetClipsChildren(true) end
  local tiles, pools, used = {}, { line = {}, tex = {}, text = {} }, {}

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

  local function take(kind, make)
    used[kind] = (used[kind] or 0) + 1
    local o = pools[kind][used[kind]] or make()
    pools[kind][used[kind]] = o
    o:Show()
    return o
  end
  local function px(x, y) return x * w / 1000, -y * h / 1000 end

  function c:Segment(color, width, x1, y1, x2, y2)
    local line = take("line", function() return self:CreateLine(nil, "ARTWORK") end)
    local rgb = COLORS[color] or COLORS[1]
    line:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
    line:SetThickness(width * w / 600)
    line:SetStartPoint("TOPLEFT", self, px(x1, y1))
    line:SetEndPoint("TOPLEFT", self, px(x2, y2))
  end

  local function shape(file, x, y, sw, sh, color, alpha)
    local t = take("tex", function() return c:CreateTexture(nil, "ARTWORK", nil, -1) end)
    local rgb = COLORS[color] or COLORS[1]
    t:SetTexture(file)
    t:SetVertexColor(rgb[1], rgb[2], rgb[3], alpha)
    t:SetSize(sw, sh)
    t:ClearAllPoints()
    t:SetPoint("CENTER", c, "TOPLEFT", x, y)
  end

  function c:Item(o)
    local p = o.pts
    if o.k == "P" or o.k == "L" then
      for i = 1, #p - 3, 2 do self:Segment(o.c, o.w, p[i], p[i + 1], p[i + 2], p[i + 3]) end
    elseif (o.k == "C" or o.k == "D") and #p >= 4 then
      local dx, dy = (p[3] - p[1]) * w / 1000, (p[4] - p[2]) * h / 1000
      local r = math.sqrt(dx * dx + dy * dy)
      if o.k == "D" then
        local x, y = px(p[1], p[2])
        shape(MEDIA .. "disc", x, y, r * 2, r * 2, o.c, 0.5)
      else
        for i = 0, 31 do
          local a, b = i / 32 * 2 * math.pi, (i + 1) / 32 * 2 * math.pi
          self:Segment(o.c, o.w, p[1] + r * math.cos(a) * 1000 / w, p[2] + r * math.sin(a) * 1000 / h,
            p[1] + r * math.cos(b) * 1000 / w, p[2] + r * math.sin(b) * 1000 / h)
        end
      end
    elseif o.k == "R" and #p >= 4 then
      local x, y = px((p[1] + p[3]) / 2, (p[2] + p[4]) / 2)
      shape("Interface\\Buttons\\WHITE8X8", x, y, math.max(2, math.abs(p[3] - p[1]) * w / 1000),
        math.max(2, math.abs(p[4] - p[2]) * h / 1000), o.c, 0.45)
    elseif o.k == "M" then
      local x, y = px(p[1], p[2])
      local size = (14 + o.w * 2) * w / 600
      shape("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. o.c, x, y, size, size, 1, 1)
    elseif o.k == "T" then
      local t = take("text", function() return c:CreateFontString(nil, "OVERLAY") end)
      local rgb = COLORS[o.c] or COLORS[1]
      t:SetFont("Fonts\\FRIZQT__.TTF", math.max(8, (9 + o.w) * w / 600), "OUTLINE")
      t:SetTextColor(rgb[1], rgb[2], rgb[3])
      t:SetText(o.text or "")
      t:ClearAllPoints()
      t:SetPoint("CENTER", self, "TOPLEFT", px(p[1], p[2]))
    end
  end

  local picture
  function c:Draw(t, boss)
    local img = IMAGES[boss or ""]
    -- saját kép esetén a térkép helyett az látszik, torzítás nélkül
    background(img and 0 or (t.map or 0))
    if img then
      if not picture then picture = self:CreateTexture(nil, "BORDER") end
      local pw, ph = w, w / img[2]
      if ph > h then pw, ph = h * img[2], h end
      picture:SetTexture(MEDIA .. "bosses\\" .. img[1])
      picture:SetSize(pw, ph)
      picture:ClearAllPoints()
      picture:SetPoint("CENTER")
      picture:Show()
    elseif picture then
      picture:Hide()
    end
    for kind, pool in pairs(pools) do
      used[kind] = 0
      for _, o in ipairs(pool) do o:Hide() end
    end
    for _, o in ipairs(t.items) do self:Item(o) end
  end
  return c
end

-- a játék saját térképei a raid neve alapján
local found = {}
local function mapsFor(raid)
  if found[raid] then return found[raid] end
  local list, seen = {}, {}
  if C_Map and C_Map.GetMapInfo then
    local function add(info)
      if info and not seen[info.mapID] and C_Map.GetMapArtLayers(info.mapID) then
        seen[info.mapID] = true
        list[#list + 1] = { id = info.mapID, name = info.name }
      end
    end
    for id = 1, 3000 do
      local info = C_Map.GetMapInfo(id)
      if info and info.name == raid then
        add(info)
        for _, child in ipairs(C_Map.GetMapChildrenInfo and C_Map.GetMapChildrenInfo(id) or {}) do add(child) end
      end
    end
  end
  found[raid] = list
  return list
end

local popup, lastShown = nil, {}
function BC.ShowTactic(boss)
  local data = db()[boss]
  if not data or data.drawing == "-" then return end -- törölt rajz
  if not popup then
    popup = CreateFrame("Frame", "BrokenCrownsTacticFrame", UIParent, "BackdropTemplate")
    popup:SetSize(830, 594)
    popup:SetPoint("TOP", 0, -60)
    popup:SetFrameStrata("DIALOG")
    popup:SetMovable(true)
    popup:EnableMouse(true)
    popup:RegisterForDrag("LeftButton")
    popup:SetScript("OnDragStart", popup.StartMoving)
    popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
    BC.Skin(popup)
    popup.title = BC.Text(popup, "GameFontNormalLarge", "TOP", 0, -14)
    popup.canvas = canvas(popup, 810, 540)
    popup.canvas:SetPoint("TOPLEFT", 10, -44)
    local x = BC.Button(popup, "X", 24, function() popup:Hide() end)
    x:SetPoint("TOPRIGHT", -8, -8)
  end
  popup.title:SetText("Taktika: " .. boss)
  popup.canvas:Draw(unpackDrawing(data.drawing), boss)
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
  local raid, boss = 1, 1
  local drawing = { map = 0, items = {} }
  local tool, color, width, mark = "P", 2, 3, 8
  local current, last, clipboard, dirty = nil, nil, nil, false
  local board = canvas(p, 594, 396)
  board:SetPoint("TOPLEFT", 10, -66)
  board:EnableMouse(true)

  local function bossName() return RAIDS[raid][2][boss] end
  local function redraw() board:Draw(drawing, RAIDS[raid][2][boss]) end
  local tools, refresh = {}, nil

  -- eszköztár
  local TOOLS = { { "P", "Toll" }, { "L", "Vonal" }, { "C", "Kör" }, { "D", "Folt" }, { "R", "Négyzet" },
    { "T", "Szöveg" }, { "M", "Jel" }, { "E", "Radír" }, { "V", "Mozgat" } }
  local toolButtons = {}
  for i, def in ipairs(TOOLS) do
    local b = BC.Button(p, def[2], 76, function() tool = def[1]; refresh() end)
    b:SetPoint("TOPLEFT", 10 + (i - 1) * 62, -8)
    toolButtons[def[1]] = b
    tools[#tools + 1] = b
  end
  local swatches = {}
  for i, rgb in ipairs(COLORS) do
    local s = CreateFrame("Button", nil, p)
    s:SetSize(22, 22)
    s:SetPoint("TOPLEFT", 10 + (i - 1) * 25, -36)
    local ring = s:CreateTexture(nil, "BACKGROUND")
    ring:SetPoint("TOPLEFT", -2, 2)
    ring:SetPoint("BOTTOMRIGHT", 2, -2)
    ring:SetColorTexture(1, 0.85, 0.4, 1)
    local face = s:CreateTexture(nil, "ARTWORK")
    face:SetAllPoints()
    face:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
    s:SetScript("OnClick", function() color = i; refresh() end)
    swatches[i] = ring
    tools[#tools + 1] = s
  end
  local size = BC.Text(p, "GameFontNormalSmall", "TOPLEFT", 344, -41)
  local function small(text, x, fn)
    local b = BC.Button(p, text, 24, fn)
    b:SetPoint("TOPLEFT", x, -37)
    tools[#tools + 1] = b
  end
  small("-", 316, function() width = math.max(1, width - 1); refresh() end)
  small("+", 406, function() width = math.min(12, width + 1); refresh() end)
  local marks = {}
  for i = 1, 8 do
    local b = CreateFrame("Button", nil, p)
    b:SetSize(20, 20)
    b:SetPoint("TOPLEFT", 436 + (i - 1) * 21, -37)
    local ring = b:CreateTexture(nil, "BACKGROUND")
    ring:SetAllPoints()
    ring:SetColorTexture(1, 0.85, 0.4, 0.5)
    local pic = b:CreateTexture(nil, "ARTWORK")
    pic:SetAllPoints()
    pic:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i)
    b:SetScript("OnClick", function() mark, tool = i, "M"; refresh() end)
    marks[i] = ring
    tools[#tools + 1] = b
  end

  -- legördülö menü
  local open
  local function dropdown(y, items, pick)
    local head = BC.Button(p, "", 260, function() end)
    head:SetPoint("TOPLEFT", 614, y)
    local list = CreateFrame("Frame", nil, p, "BackdropTemplate")
    list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    list:SetFrameStrata("DIALOG")
    list:EnableMouse(true)
    BC.Skin(list)
    list:Hide()
    local entries = {}
    head:SetScript("OnClick", function()
      if list:IsShown() then list:Hide() return end
      if open then open:Hide() end
      open = list
      local data = items()
      for i, d in ipairs(data) do
        local b = entries[i]
        if not b then
          b = CreateFrame("Button", nil, list)
          b:SetSize(194, 19)
          b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 19)
          b.label = BC.Text(b, "GameFontHighlightSmall", "LEFT", 6, 0, 186)
          local hl = b:CreateTexture(nil, "HIGHLIGHT")
          hl:SetAllPoints()
          hl:SetColorTexture(1, 0.8, 0.3, 0.3)
          entries[i] = b
        end
        b.label:SetText((db()[d.text] and "|cff5fd98a" or "") .. d.text .. (db()[d.text] and "|r" or ""))
        b:SetScript("OnClick", function() list:Hide(); pick(d.value) end)
        b:Show()
      end
      for i = #data + 1, #entries do entries[i]:Hide() end
      list:SetSize(202, #data * 19 + 8)
      list:Show()
    end)
    return head
  end

  local function load()
    local d = db()[bossName()]
    drawing = d and unpackDrawing(d.drawing) or { map = drawing.map, items = {} }
    current, dirty = nil, false
    redraw()
    refresh()
  end

  local raidHead = dropdown(-8, function()
    local t = {}
    for i, r in ipairs(RAIDS) do t[i] = { text = r[1], value = i } end
    return t
  end, function(i)
    raid, boss = i, 1
    drawing = { map = (mapsFor(RAIDS[i][1])[1] or {}).id or 0, items = {} }
    load()
  end)
  local bossHead = dropdown(-36, function()
    local t = {}
    for i, name in ipairs(RAIDS[raid][2]) do t[i] = { text = name, value = i } end
    return t
  end, function(i) boss = i; load() end)
  local mapHead = dropdown(-66, function()
    local t = { { text = "Üres tábla", value = 0 } }
    for i, m in ipairs(mapsFor(RAIDS[raid][1])) do t[#t + 1] = { text = i .. ". " .. m.name, value = m.id } end
    t[#t + 1] = { text = "Ahol most állok", value = -1 }
    return t
  end, function(id)
    if id == -1 then
      id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or 0
    end
    drawing.map, dirty = id, true
    redraw()
    refresh()
  end)

  local textLabel = BC.Text(p, "GameFontNormalSmall", "TOPLEFT", 618, -98)
  textLabel:SetText("Felirat a Szöveg eszközhöz")
  local note = BC.Input(p, 200)
  note:SetPoint("TOPLEFT", 614, -114)
  tools[#tools + 1] = note
  tools[#tools + 1] = textLabel

  -- rajzolás
  local function cursor()
    local x, y = GetCursorPosition()
    local s = board:GetEffectiveScale()
    local cx = (x / s - board:GetLeft()) / board:GetWidth() * 1000
    local cy = (board:GetTop() - y / s) / board:GetHeight() * 1000
    return math.floor(math.max(0, math.min(1000, cx))), math.floor(math.max(0, math.min(1000, cy)))
  end
  local function nearest(x, y)
    local best, dist = nil, 45 * 45
    for i, o in ipairs(drawing.items) do
      for k = 1, #o.pts - 1, 2 do
        local d = (o.pts[k] - x) ^ 2 + (o.pts[k + 1] - y) ^ 2
        if d <= dist then best, dist = i, d end
      end
    end
    return best
  end
  board:SetScript("OnMouseDown", function()
    if open then open:Hide() end
    if not BC.CanRaid() then return end
    local x, y = cursor()
    if tool == "E" then
      local i = nearest(x, y)
      if i then table.remove(drawing.items, i); dirty = true; redraw() end
      return
    end
    if tool == "V" then
      local i = nearest(x, y)
      current, last = i and drawing.items[i], { x, y }
      return
    end
    if #drawing.items >= 150 then BC.Print("Túl sok elem a rajzon.") return end
    local o = { k = tool, c = tool == "M" and mark or color, w = width, pts = { x, y } }
    if tool == "T" then
      o.text = clean(note:GetText()):match("^%s*(.-)%s*$")
      if o.text == "" then BC.Print("Elöbb írd be a feliratot.") return end
    end
    drawing.items[#drawing.items + 1] = o
    dirty = true
    if tool == "T" or tool == "M" then redraw() else current = o end
  end)
  board:SetScript("OnMouseUp", function() current = nil end)
  local tick = 0
  board:SetScript("OnUpdate", function(_, elapsed)
    if not current then return end
    tick = tick + (elapsed or 1)
    if tick < 0.03 then return end
    tick = 0
    local x, y = cursor()
    local pts = current.pts
    if tool == "V" then
      for k = 1, #pts - 1, 2 do pts[k], pts[k + 1] = pts[k] + x - last[1], pts[k + 1] + y - last[2] end
      for k = 1, #pts do pts[k] = math.max(0, math.min(1000, pts[k])) end
      last, dirty = { x, y }, true
      redraw()
    elseif current.k == "P" then
      local n = #pts
      if (x - pts[n - 1]) ^ 2 + (y - pts[n]) ^ 2 < 150 or n > 120 then return end
      pts[n + 1], pts[n + 2] = x, y
      board:Segment(current.c, current.w, pts[n - 1], pts[n], x, y)
    else
      pts[3], pts[4] = x, y
      redraw()
    end
  end)

  local function button(text, y, fn, x, w)
    local b = BC.Button(p, text, w or 260, fn)
    b:SetPoint("TOPLEFT", x or 614, y)
    tools[#tools + 1] = b
    return b
  end
  button("Visszavonás", -148, function() table.remove(drawing.items); dirty = true; redraw() end, 614, 126)
  button("Mindent töröl", -148, function() drawing.items, dirty = {}, true; redraw() end, 716, 126)
  button("Másolás", -174, function() clipboard = pack(drawing); BC.Print("Rajz lemásolva.") end, 614, 126)
  button("Beillesztés", -174, function()
    if not clipboard then return end
    drawing, dirty = unpackDrawing(clipboard), true
    redraw()
  end, 716, 126)

  local function save()
    local name = bossName()
    local d = { time = math.max(GetServerTime(), db()[name] and db()[name].time + 1 or 0), drawing = pack(drawing) }
    if #d.drawing > 3500 then BC.Print("A rajz túl nagy a küldéshez, törölj belöle.") return end
    db()[name], dirty = d, false
    send(name)
    BC.Print("Taktika mentve és küldve: " .. name)
    refresh()
    return name
  end
  button("Mentés és küldés", -214, save)
  button("Megmutatom a raidnek", -240, function()
    if not IsInRaid() then BC.Print("Nem vagy raidben.") return end
    local name = save()
    if name then BC.Push("s^" .. name); BC.ShowTactic(name) end
  end)
  button("Taktika törlése", -280, function()
    local d = db()[bossName()]
    if not d then return end
    d.drawing, d.time, drawing.items = "-", math.max(GetServerTime(), d.time + 1), {}
    send(bossName())
    redraw()
  end)
  local status = BC.Text(p, "GameFontDisableSmall", "TOPLEFT", 618, -320, 196)
  status:SetWordWrap(true)

  refresh = function()
    raidHead:SetText(RAIDS[raid][1] .. "  v")
    bossHead:SetText(bossName() .. "  v")
    local mapName = "Üres tábla"
    for i, m in ipairs(mapsFor(RAIDS[raid][1])) do
      if m.id == drawing.map then mapName = "Térkép " .. i end
    end
    if drawing.map > 0 and mapName == "Üres tábla" then mapName = "Saját térkép" end
    mapHead:SetText(mapName .. "  v")
    for key, b in pairs(toolButtons) do b:SetAlpha(key == tool and 1 or 0.55) end
    for i, ring in ipairs(swatches) do ring:SetShown(i == color) end
    for i, ring in ipairs(marks) do ring:SetShown(i == mark and tool == "M") end
    size:SetText("Méret " .. width)
    for _, w in ipairs(tools) do w:SetShown(BC.CanRaid()) end
    status:SetText((db()[bossName()] and "Van mentett taktika." or "Még nincs mentett taktika.") ..
      (#mapsFor(RAIDS[raid][1]) == 0 and " A játék nem ad térképet ehhez a raidhez." or ""))
  end
  BC.RefreshTactics = function()
    if not p:IsVisible() then return end
    -- szerkesztés közben a beérkezö szinkron nem írja felül a rajzot
    if not dirty and not current then load() end
  end
  p:SetScript("OnShow", function()
    BC.UpdateRanks()
    if drawing.map == 0 and not dirty then drawing.map = (mapsFor(RAIDS[raid][1])[1] or {}).id or 0 end
    if not dirty then load() else refresh(); redraw() end
    BC.RequestSync()
  end)
end

-- a boss célba vételekor, harcon kívül felugrik a mentett rajz
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:SetScript("OnEvent", function(_, event)
  if event ~= "PLAYER_TARGET_CHANGED" or not BC.db or not BC.IsMember() then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if not IsInRaid() and not IsInGroup() then return end
  local target = UnitName("target")
  if not target or secret(target) then return end
  target = ALIAS[target] or target
  if not db()[target] then return end
  if GetTime() - (lastShown[target] or -1000) < 300 then return end
  lastShown[target] = GetTime()
  BC.ShowTactic(target)
end)
