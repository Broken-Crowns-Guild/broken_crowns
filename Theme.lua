local _, BC = ...

BC.LOGO = "Interface\\AddOns\\BrokenCrowns\\Media\\logo"
local GOLD, NAVY, DEEP = { 0.80, 0.66, 0.30 }, { 0.07, 0.13, 0.30 }, { 0.03, 0.05, 0.12 }
local FLAT = "Interface\\Buttons\\WHITE8X8"

local ART = "Interface\\AddOns\\BrokenCrowns\\Media\\"

-- lekerekített téglalap 9 darabból, bármilyen méretre
local function rounded(f, file, radius, layer, sub)
  local parts, c = {}, 24 / 64
  local u = { { 0, c }, { c, 1 - c }, { 1 - c, 1 } }
  local function part(col, row)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(ART .. file)
    t:SetTexCoord(u[col][1], u[col][2], u[row][1], u[row][2])
    if col ~= 2 then t:SetWidth(radius) end
    if row ~= 2 then t:SetHeight(radius) end
    local v = ({ "TOP", "", "BOTTOM" })[row]
    local hz = ({ "LEFT", "", "RIGHT" })[col]
    if col ~= 2 and row ~= 2 then
      t:SetPoint(v .. hz)
    elseif col == 2 and row ~= 2 then
      t:SetPoint(v .. "LEFT", radius, 0)
      t:SetPoint(v .. "RIGHT", -radius, 0)
    elseif row == 2 and col ~= 2 then
      t:SetPoint("TOP" .. hz, 0, -radius)
      t:SetPoint("BOTTOM" .. hz, 0, radius)
    else
      t:SetPoint("TOPLEFT", radius, -radius)
      t:SetPoint("BOTTOMRIGHT", -radius, radius)
    end
    parts[#parts + 1] = t
  end
  for col = 1, 3 do
    for row = 1, 3 do part(col, row) end
  end
  function parts:Color(r, g, b, a)
    for _, t in ipairs(self) do t:SetVertexColor(r, g, b, a) end
  end
  return parts
end

-- kapszula forma 3 darabból: a végek nem torzulnak
local function capsule(f, file, cap, layer, sub)
  local parts = {}
  local u = { { 0, 0.125 }, { 0.125, 0.875 }, { 0.875, 1 } }
  for i = 1, 3 do
    local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetTexCoord(u[i][1], u[i][2], 0, 1)
    if i == 1 then
      t:SetPoint("TOPLEFT"); t:SetPoint("BOTTOMLEFT"); t:SetWidth(cap)
    elseif i == 3 then
      t:SetPoint("TOPRIGHT"); t:SetPoint("BOTTOMRIGHT"); t:SetWidth(cap)
    else
      t:SetPoint("TOPLEFT", cap, 0); t:SetPoint("BOTTOMRIGHT", -cap, 0)
    end
    parts[i] = t
  end
  function parts:Set(name)
    for _, t in ipairs(self) do t:SetTexture(ART .. name) end
  end
  function parts:Show(on)
    for _, t in ipairs(self) do t:SetShown(on) end
  end
  parts:Set(file)
  return parts
end

local function skin(f, bg, alpha, edge, radius, lineAlpha)
  radius = radius or 12
  if not f.fill then
    f.fill = rounded(f, "round", radius, "BACKGROUND", -6)
    f.line = rounded(f, "roundline", radius, "BORDER", 1)
  end
  f.fill:Color(bg[1], bg[2], bg[3], alpha or 1)
  f.line:Color(0.86, 0.70, 0.38, lineAlpha or 0.75)
end

BC.Skin = function(f) skin(f, DEEP, 0.97, 2, 16, 0.9) end

-- rúnás keret a logó gyürüjéböl
function BC.Border(f, w, h, t)
  local media = "Interface\\AddOns\\BrokenCrowns\\Media\\"
  local b = CreateFrame("Frame", nil, f)
  b:SetAllPoints()
  b:SetFrameLevel(f:GetFrameLevel() + 5)
  local function tex(file, tw, th, point, x, y)
    local x1 = b:CreateTexture(nil, file == "corner" and "OVERLAY" or "ARTWORK")
    x1:SetTexture(media .. file)
    x1:SetSize(tw, th)
    x1:SetPoint(point, f, "TOPLEFT", x, y)
  end
  local nx, ny = math.max(1, math.floor(w / 130 + 0.5)), math.max(1, math.floor(h / 130 + 0.5))
  local sw, sh = w / nx, h / ny
  for i = 0, nx - 1 do
    tex("border_top", sw, t, "BOTTOMLEFT", i * sw, -4)
    tex("border_bottom", sw, t, "TOPLEFT", i * sw, -h + 4)
  end
  for i = 0, ny - 1 do
    tex("border_left", t, sh, "TOPRIGHT", 4, -i * sh)
    tex("border_right", t, sh, "TOPLEFT", w - 4, -i * sh)
  end
  local c = t * 1.8
  for _, p in ipairs({ { 0, 0 }, { w, 0 }, { 0, -h }, { w, -h } }) do
    tex("corner", c, c, "CENTER", p[1], p[2])
  end
  return b
end

function BC.Button(parent, text, width, fn)
  local b = CreateFrame("Button", nil, parent)
  local w = width > 50 and math.floor(width * 0.78) or width
  b:SetSize(w, 21)
  local face
  if text == "X" then
    face = b:CreateTexture(nil, "BACKGROUND")
    face:SetAllPoints()
  else
    capsule(b, "button", 10)
  end
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  fs:SetPoint("CENTER")
  b:SetFontString(fs)
  b:SetText(text)
  if text ~= "X" then
    for _, part in ipairs(capsule(b, "button", 10, "HIGHLIGHT")) do
      part:SetBlendMode("ADD")
      part:SetAlpha(0.6)
    end
  end
  b:SetScript("OnClick", fn)
  -- a bezáró X piros
  if text == "X" then
    face:SetTexture(ART .. "close")
    b:SetSize(24, 24)
    b:SetText("")
  end
  return b
end

function BC.Input(parent, width)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetSize(width, 22)
  skin(e, DEEP, 0.95, 1, 10, 0.6)
  e:SetFontObject(GameFontHighlightSmall)
  e:SetTextInsets(10, 10, 0, 0)
  e:SetAutoFocus(false)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnEnterPressed", e.ClearFocus)
  return e
end

function BC.Row(parent, width, y, index)
  local row = CreateFrame("Button", nil, parent)
  row:SetSize(width == 630 and 798 or width, 19)
  row:SetPoint("TOPLEFT", 15, y)
  if index % 2 == 0 then
    local stripe = row:CreateTexture(nil, "BACKGROUND")
    stripe:SetAllPoints()
    stripe:SetColorTexture(0.35, 0.50, 0.90, 0.09)
  end
  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.15)
  row.sel = row:CreateTexture(nil, "BORDER")
  row.sel:SetAllPoints()
  row.sel:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.3)
  row.sel:Hide()
  return row
end

local main, current
local panels, tabs, heads = {}, {}, {}
local MEDIA = "Interface\\AddOns\\BrokenCrowns\\Media\\"
local W, H = 1040, 680

local PAGES = {
  [1] = { "Guild", "A klán tagjai" }, [10] = { "Üzenöfal", "Hírek a vezetöségtöl" },
  [13] = { "Adok-Veszek", "Kérések és megbízások" }, [12] = { "Guildbank", "A klán kincstára" },
  [2] = { "DKP", "Pontok, napló, beállítások" }, [9] = { "Aukció", "Loot licit" },
  [14] = { "Események", "Klánprogramok és jelentkezés" }, [15] = { "Taktika", "Boss rajztábla" }, [11] = { "BiS", "A legjobb felszerelés" },
  [6] = { "Proffok", "Ki mit tud gyártani" }, [7] = { "Gear", "Felszerelés és GearScore" },
  [8] = { "Warn", "Figyelmeztetések" }, [4] = { "Beállítások", "Értékek és jogosultságok" },
}

local function select(i)
  if i == 4 and not BC.CanSettings() then i = 1 end
  local changed = current ~= i
  current = i
  for n, p in pairs(panels) do
    local on = n == i
    p:SetShown(on)
    heads[n]:SetShown(on)
    tabs[n].on:Show(on)
    tabs[n].glow:SetShown(on)
    if on then
      tabs[n].label:SetTextColor(0.14, 0.07, 0.01)
      tabs[n].label:SetShadowOffset(0, 0)
    else
      tabs[n].label:SetTextColor(0.80, 0.78, 0.96)
      tabs[n].label:SetShadowOffset(1, -1)
    end
  end
  if changed and UIFrameFadeIn and panels[i] then
    UIFrameFadeIn(panels[i], 0.22, 0, 1)
    UIFrameFadeIn(heads[i], 0.35, 0, 1)
  end
end

local function color(parent, layer, r, g, b, a)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  t:SetColorTexture(r, g, b, a or 1)
  return t
end

local function art(parent, file, w, h, x, y, layer, sub)
  local tx = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
  tx:SetSize(w, h)
  tx:SetPoint("TOPLEFT", x, y)
  tx:SetTexture(MEDIA .. file)
  return tx
end

-- vékony arany keretvonal
local function outline(f, i, alpha)
  local function line(p1, x1, y1, p2, x2, y2, w, h)
    local t = f:CreateTexture(nil, "BORDER")
    t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], alpha)
    t:SetPoint(p1, f, p1, x1, y1)
    t:SetPoint(p2, f, p2, x2, y2)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
  end
  line("TOPLEFT", i, -i, "TOPRIGHT", -i, -i, nil, 1)
  line("BOTTOMLEFT", i, i, "BOTTOMRIGHT", -i, i, nil, 1)
  line("TOPLEFT", i, -i, "BOTTOMLEFT", i, i, 1, nil)
  line("TOPRIGHT", -i, -i, "BOTTOMRIGHT", -i, i, 1, nil)
end

local function animate(tx, from, to, time)
  if not tx.CreateAnimationGroup then return end
  local group = tx:CreateAnimationGroup()
  group:SetLooping("BOUNCE")
  local a = group:CreateAnimation("Alpha")
  a:SetFromAlpha(from)
  a:SetToAlpha(to)
  a:SetDuration(time)
  group:Play()
end

-- lassan felszálló arany szikrák
local function embers(parent)
  for i = 1, 18 do
    local e = parent:CreateTexture(nil, "OVERLAY")
    local size = math.random(4, 10)
    e:SetSize(size, size)
    e:SetPoint("BOTTOMLEFT", i % 2 == 0 and math.random(0, 180) or math.random(W - 40, W), math.random(10, 360))
    e:SetTexture(MEDIA .. "glow")
    e:SetBlendMode("ADD")
    e:SetAlpha(0)
    if e.CreateAnimationGroup then
      local group = e:CreateAnimationGroup()
      group:SetLooping("REPEAT")
      local time = math.random(50, 90) / 10
      local move = group:CreateAnimation("Translation")
      move:SetOffset(math.random(-25, 25), math.random(70, 160))
      move:SetDuration(time)
      local show = group:CreateAnimation("Alpha")
      show:SetFromAlpha(0)
      show:SetToAlpha(0.7)
      show:SetDuration(time / 2)
      local hide = group:CreateAnimation("Alpha")
      hide:SetFromAlpha(0.7)
      hide:SetToAlpha(0)
      hide:SetStartDelay(time / 2)
      hide:SetDuration(time / 2)
      group:Play()
    end
  end
end

local function navButton(i, icon, y)
  local b = CreateFrame("Button", nil, main)
  b:SetSize(166, 28)
  b:SetPoint("TOPLEFT", 15, y)
  capsule(b, "nav", 14)
  b.glow = b:CreateTexture(nil, "BACKGROUND", nil, -2)
  b.glow:SetPoint("TOPLEFT", -22, 12)
  b.glow:SetPoint("BOTTOMRIGHT", 22, -12)
  b.glow:SetTexture(MEDIA .. "glow")
  b.glow:SetBlendMode("ADD")
  b.glow:SetAlpha(0.45)
  b.on = capsule(b, "nav_on", 14, "BACKGROUND", 3)
  local back = b:CreateTexture(nil, "BORDER")
  back:SetSize(26, 26)
  back:SetPoint("LEFT", 2, 0)
  back:SetTexture(MEDIA .. "circle")
  back:SetVertexColor(0.05, 0.05, 0.12, 1)
  local pic = b:CreateTexture(nil, "ARTWORK")
  pic:SetSize(20, 20)
  pic:SetPoint("CENTER", back)
  pic:SetTexture("Interface\\Icons\\" .. icon)
  pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if b.CreateMaskTexture then
    local mask = b:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(pic)
    pic:AddMaskTexture(mask)
  end
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetSize(25, 25)
  ring:SetPoint("CENTER", back)
  ring:SetTexture(MEDIA .. "ring")
  ring:SetVertexColor(0.92, 0.76, 0.4, 1)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  b.label:SetPoint("LEFT", 36, 0)
  b.label:SetText(PAGES[i][1])
  for _, part in ipairs(capsule(b, "nav", 14, "HIGHLIGHT")) do
    part:SetBlendMode("ADD")
    part:SetAlpha(0.6)
  end
  b:SetScript("OnClick", function() select(i) end)
  return b
end

-- kisebb képernyön arányosan kicsinyít
local function fit()
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  if type(sw) == "number" and type(sh) == "number" and sw > 0 and sh > 0 then
    main:SetScale(math.min(1.12, (sw - 60) / W, (sh - 90) / H))
  end
end

local function build()
  main = CreateFrame("Frame", "BrokenCrownsFrame", UIParent, "BackdropTemplate")
  main:SetSize(W, H)
  main:SetPoint("CENTER")
  main:SetFrameStrata("HIGH")
  main:SetClampedToScreen(true)
  main:SetMovable(true)
  main:EnableMouse(true)
  main:RegisterForDrag("LeftButton")
  main:SetScript("OnDragStart", main.StartMoving)
  main:SetScript("OnDragStop", main.StopMovingOrSizing)
  main:Hide()
  tinsert(UISpecialFrames, "BrokenCrownsFrame")

  local shade = main:CreateTexture(nil, "BACKGROUND", nil, -8)
  shade:SetPoint("TOPLEFT", -60, 60)
  shade:SetPoint("BOTTOMRIGHT", 60, -60)
  shade:SetTexture(MEDIA .. "shadow")
  skin(main, DEEP, 1, 2, 24, 1)
  art(main, "bg3", W - 16, H - 16, 8, -8, "BACKGROUND", -4)
  local side = CreateFrame("Frame", nil, main)
  side:SetPoint("TOPLEFT", 8, -86)
  side:SetPoint("BOTTOMLEFT", 8, 8)
  side:SetWidth(180)
  side:SetFrameLevel(main:GetFrameLevel())
  skin(side, { 0.02, 0.02, 0.07 }, 0.6, 1, 16, 0.35)
  local sep = color(main, "BORDER", GOLD[1], GOLD[2], GOLD[3], 0.5)
  sep:SetPoint("TOPLEFT", 8, -80)
  sep:SetSize(W - 16, 1)

  local comet = main:CreateTexture(nil, "ARTWORK")
  comet:SetSize(170, 14)
  comet:SetPoint("TOPLEFT", 8, -73)
  comet:SetTexture(MEDIA .. "glow")
  comet:SetBlendMode("ADD")
  if comet.CreateAnimationGroup then
    local group = comet:CreateAnimationGroup()
    group:SetLooping("BOUNCE")
    local move = group:CreateAnimation("Translation")
    move:SetOffset(W - 190, 0)
    move:SetDuration(6)
    move:SetSmoothing("IN_OUT")
    group:Play()
  end

  local top = CreateFrame("Frame", nil, main)
  top:SetAllPoints()
  top:SetFrameLevel(main:GetFrameLevel() + 20)
  animate(art(main, "glow", 130, 130, -18, 24, "ARTWORK", -1), 0.2, 0.7, 2.4)
  art(main, "logo", 82, 82, 8, 2, "ARTWORK")
  animate(art(main, "glow", 460, 90, (W - 460) / 2, 8, "ARTWORK", -1), 0.25, 0.65, 2.2)
  art(top, "crest", 60, 60, (W - 60) / 2, 34, "OVERLAY", 2)
  embers(top)

  local title = main:CreateFontString(nil, "OVERLAY")
  title:SetFont("Fonts\\MORPHEUS.TTF", 36, "OUTLINE")
  title:SetPoint("TOP", 0, -26)
  title:SetTextColor(0.98, 0.86, 0.52)
  title:SetText("Broken Crowns")
  art(main, "wing_l", 140, 34, W / 2 - 280, -28, "ARTWORK")
  art(main, "wing_r", 140, 34, W / 2 + 140, -28, "ARTWORK")
  art(main, "divider", 340, 12, (W - 340) / 2, -66, "ARTWORK")

  local who = main:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  who:SetPoint("TOPLEFT", 98, -23)
  local mode = main:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  mode:SetPoint("TOPLEFT", 98, -47)
  local box = CreateFrame("Frame", nil, main)
  box:SetSize(156, 39)
  box:SetPoint("TOPRIGHT", -60, -21)
  local badgeArt = box:CreateTexture(nil, "BACKGROUND")
  badgeArt:SetAllPoints()
  badgeArt:SetTexture(MEDIA .. "badge")
  local dkp = box:CreateFontString(nil, "OVERLAY")
  dkp:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
  dkp:SetPoint("CENTER")
  dkp:SetTextColor(0.98, 0.86, 0.52)

  function BC.RefreshHeader()
    local allowed = BC.CanSettings()
    if tabs[4] then tabs[4]:SetShown(allowed) end
    if current == 4 and not allowed then select(1) end
    local name = BC.UnitFullName("player")
    local _, rankName = GetGuildInfo("player")
    who:SetText(name)
    mode:SetText((rankName or "?") .. " mód")
    dkp:SetText(BC.DKPSystemOn() and ("DKP: " .. (BC.Balances()[BC.MainOf(name)] or 0)) or "DKP: KI")
  end
  main:SetScript("OnShow", function()
    BC.RefreshHeader()
    if UIFrameFadeIn then UIFrameFadeIn(main, 0.25, 0, 1) end
  end)
  local close = BC.Button(top, "X", 24, function() main:Hide() end)
  close:SetPoint("TOPRIGHT", -18, -28)

  -- menü csoportokban: { fül sorszáma, ikon, építö }
  local menu = {
    "KLÁN", { 1, "INV_Shirt_GuildTabard_01", BC.BuildRoster }, { 8, "INV_Misc_Note_01", BC.BuildWarns },
    { 10, "INV_Letter_15", BC.BuildBoard }, { 13, "INV_Misc_Note_02", BC.BuildMarket },
    { 12, "INV_Misc_Bag_07", BC.BuildBank },
    "RAID", { 14, "INV_Misc_PocketWatch_01", BC.BuildEvents }, { 15, "INV_Misc_Map_01", BC.BuildTactics },
    { 2, "INV_Misc_Coin_01", BC.BuildDKP }, { 9, "INV_Misc_Bag_10", BC.BuildAuction },
    "TAGOK", { 6, "Trade_BlackSmithing", BC.BuildProfs }, { 7, "INV_Chest_Plate01", BC.BuildGear },
    { 11, "INV_Sword_39", BC.BuildBiS },
    "", { 4, "Trade_Engineering", BC.BuildSettings },
  }
  local y = -92
  for _, def in ipairs(menu) do
    if type(def) == "string" then
      if def == "" then
        y = y - 18
      else
        local label = main:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", 22, y - 4)
        label:SetText(def)
        local rule = color(main, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.3)
        rule:SetPoint("TOPLEFT", 74, y - 10)
        rule:SetSize(106, 1)
        y = y - 20
      end
    else
      local i = def[1]
      tabs[i] = navButton(i, def[2], y)
      y = y - 29

      local head = CreateFrame("Frame", nil, main)
      head:SetSize(828, 44)
      head:SetPoint("TOPLEFT", 196, -86)
      local pic = head:CreateTexture(nil, "BACKGROUND")
      pic:SetAllPoints()
      pic:SetTexture(MEDIA .. "page_" .. i)
      local name = head:CreateFontString(nil, "OVERLAY")
      name:SetFont("Fonts\\MORPHEUS.TTF", 24, "OUTLINE")
      name:SetPoint("LEFT", 16, 0)
      name:SetTextColor(1, 0.92, 0.66)
      name:SetText(PAGES[i][1])
      local sub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      sub:SetPoint("LEFT", name, "RIGHT", 14, -3)
      sub:SetText(PAGES[i][2])
      local shine = head:CreateTexture(nil, "ARTWORK")
      shine:SetSize(220, 44)
      shine:SetPoint("LEFT", 40, 0)
      shine:SetTexture(MEDIA .. "glow")
      shine:SetBlendMode("ADD")
      animate(shine, 0.05, 0.4, 3)
      -- jobb oldali címer: az oldal ikonja arany medálban, díszvonallal
      local line = head:CreateTexture(nil, "ARTWORK")
      line:SetSize(256, 32)
      line:SetPoint("RIGHT", -52, 0)
      line:SetTexture(MEDIA .. "filigree")
      local halo = head:CreateTexture(nil, "ARTWORK")
      halo:SetSize(84, 84)
      halo:SetPoint("CENTER", head, "RIGHT", -30, 0)
      halo:SetTexture(MEDIA .. "glow")
      halo:SetBlendMode("ADD")
      animate(halo, 0.15, 0.55, 2.6)
      local emblem = head:CreateTexture(nil, "OVERLAY")
      emblem:SetSize(32, 32)
      emblem:SetPoint("CENTER", halo)
      emblem:SetTexture("Interface\\Icons\\" .. def[2])
      emblem:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      if head.CreateMaskTexture then
        local round = head:CreateMaskTexture()
        round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        round:SetAllPoints(emblem)
        emblem:AddMaskTexture(round)
      end
      local medal = head:CreateTexture(nil, "OVERLAY", nil, 2)
      medal:SetSize(42, 42)
      medal:SetPoint("CENTER", halo)
      medal:SetTexture(MEDIA .. "medal")

      head:Hide()
      heads[i] = head

      local p = CreateFrame("Frame", nil, main)
      p:SetPoint("TOPLEFT", 196, -136)
      p:SetSize(828, 470)
      p:Hide()
      panels[i] = p
      local inset = CreateFrame("Frame", nil, p, "BackdropTemplate")
      inset:SetPoint("TOPLEFT", 0, 0)
      inset:SetPoint("BOTTOMRIGHT", 0, 0)
      inset:SetFrameLevel(p:GetFrameLevel())
      skin(inset, DEEP, 0.62, 1, 16, 0.4)
      def[3](p)
    end
  end

  -- alsó sáv: a guild napi üzenete
  local motd = CreateFrame("Frame", nil, main)
  motd:SetSize(828, 60)
  motd:SetPoint("TOPLEFT", 196, -612)
  skin(motd, DEEP, 1, 1, 14, 0.7)
  local back = motd:CreateTexture(nil, "BORDER")
  back:SetPoint("TOPLEFT", 1, -1)
  back:SetPoint("BOTTOMRIGHT", -1, 1)
  back:SetTexture(MEDIA .. "motd")
  local head = motd:CreateFontString(nil, "OVERLAY")
  head:SetFont("Fonts\\MORPHEUS.TTF", 15, "OUTLINE")
  head:SetPoint("TOP", 0, -5)
  head:SetTextColor(0.98, 0.86, 0.52)
  head:SetText("Guild Message of the Day")
  local message = motd:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  message:SetPoint("TOP", 0, -23)
  message:SetSize(800, 34)
  message:SetJustifyV("MIDDLE")
  local function update()
    local get = (C_GuildInfo and C_GuildInfo.GetMOTD) or GetGuildRosterMOTD
    local text = get and get()
    if issecretvalue and issecretvalue(text) then return end
    message:SetText((text and text ~= "") and text or "Nincs napi üzenet.")
  end
  motd:RegisterEvent("GUILD_MOTD")
  motd:RegisterEvent("GUILD_ROSTER_UPDATE")
  motd:SetScript("OnEvent", update)
  motd:SetScript("OnShow", update)
  update()

  local version = main:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  version:SetPoint("BOTTOMLEFT", 20, 16)
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  version:SetText("Verzió: " .. ((meta and meta("BrokenCrowns", "Version")) or "?"))

  -- olvasatlan üzenetek jelzése
  local badge = CreateFrame("Frame", nil, tabs[10])
  badge:SetSize(20, 20)
  badge:SetPoint("RIGHT", -6, 0)
  badge:SetFrameLevel(tabs[10]:GetFrameLevel() + 3)
  local dot = badge:CreateTexture(nil, "BACKGROUND")
  dot:SetAllPoints()
  dot:SetTexture(MEDIA .. "dot")
  local count = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  count:SetAllPoints()
  count:SetJustifyH("CENTER")
  count:SetJustifyV("MIDDLE")
  function BC.UpdateBadge()
    local n = BC.UnreadCount()
    count:SetText(n > 9 and "9+" or tostring(n))
    badge:SetShown(n > 0)
  end
  main:HookScript("OnShow", BC.UpdateBadge)
  BC.RefreshHeader()
  BC.UpdateBadge()
  fit()
end

function BC.Toggle(tab)
  if not BC.IsMember() then
    BC.Print("Ez az addon csak a Broken Crowns guild tagjainak müködik.")
    return
  end
  if not main then build() end
  tab = tab or current or 1
  if main:IsShown() and current == tab then
    main:Hide()
  else
    main:Show()
    select(tab)
  end
end

function BC.ToggleDKP() BC.Toggle(2) end

local function minimapButton()
  local b = CreateFrame("Button", "BrokenCrownsMinimapButton", Minimap)
  b:SetSize(36, 36)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexture(BC.LOGO)

  local function place()
    local a = math.rad(BC.db.minimapAngle or 200)
    local r = Minimap:GetWidth() / 2 + 8
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
  end
  local function follow()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    BC.db.minimapAngle = math.deg(math.atan2(py / s - my, px / s - mx))
    place()
  end

  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() b:SetScript("OnUpdate", follow) end)
  b:SetScript("OnDragStop", function() b:SetScript("OnUpdate", nil) end)
  b:SetScript("OnClick", function(_, button) BC.Toggle(button == "RightButton" and 2 or 1) end)
  b:SetScript("OnEnter", function()
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    GameTooltip:AddLine("Broken Crowns")
    GameTooltip:AddLine("Bal katt: guild lista", 1, 1, 1)
    GameTooltip:AddLine("Jobb katt: DKP", 1, 1, 1)
    GameTooltip:AddLine("Húzás: ikon mozgatása", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place()
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", minimapButton)
