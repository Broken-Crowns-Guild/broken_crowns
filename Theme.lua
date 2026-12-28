local _, BC = ...

BC.LOGO = "Interface\\AddOns\\BrokenCrowns\\Media\\logo"
local GOLD, NAVY, DEEP = { 0.80, 0.66, 0.30 }, { 0.07, 0.13, 0.30 }, { 0.03, 0.05, 0.12 }
local FLAT = "Interface\\Buttons\\WHITE8X8"

local function skin(f, bg, alpha, edge)
  f:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = edge or 1 })
  f:SetBackdropColor(bg[1], bg[2], bg[3], alpha or 1)
  f:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.8)
end

BC.Skin = function(f) skin(f, DEEP, 0.97, 2) end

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
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(width > 50 and math.floor(width * 0.78) or width, 19)
  local face = b:CreateTexture(nil, "BACKGROUND")
  face:SetAllPoints()
  face:SetTexture("Interface\\AddOns\\BrokenCrowns\\Media\\button")
  b.face = face
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  fs:SetPoint("CENTER")
  b:SetFontString(fs)
  b:SetText(text)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.2)
  b:SetScript("OnClick", fn)
  -- a bezáró X piros
  if text == "X" then
    face:SetTexture("Interface\\AddOns\\BrokenCrowns\\Media\\close")
    b:SetSize(24, 24)
    b:SetText("")
  end
  return b
end

function BC.Input(parent, width)
  local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
  e:SetSize(width, 22)
  skin(e, DEEP)
  e:SetFontObject(GameFontHighlightSmall)
  e:SetTextInsets(6, 6, 0, 0)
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
local embers
local panels, tabs = {}, {}
local MEDIA = "Interface\\AddOns\\BrokenCrowns\\Media\\"
local W, H = 1040, 730

local function select(i)
  if i == 4 and not BC.CanSettings() then i = 1 end
  current = i
  for n, p in pairs(panels) do
    p:SetShown(n == i)
    tabs[n].face:SetTexture(MEDIA .. (n == i and "nav_on" or "nav"))
    if n == i then
      tabs[n].label:SetTextColor(0.12, 0.08, 0.02)
    else
      tabs[n].label:SetTextColor(1, 0.83, 0.31)
    end
  end
end

local function art(parent, file, w, h, x, y, layer, sub)
  local tx = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
  tx:SetSize(w, h)
  tx:SetPoint("TOPLEFT", x, y)
  tx:SetTexture(MEDIA .. file)
  return tx
end

local function navButton(i, name, icon, y)
  local b = CreateFrame("Button", nil, main)
  b:SetSize(134, 27)
  b:SetPoint("TOPLEFT", 31, y)
  b.face = b:CreateTexture(nil, "BACKGROUND")
  b.face:SetAllPoints()
  b.face:SetTexture(MEDIA .. "nav")
  local pic = b:CreateTexture(nil, "ARTWORK")
  pic:SetSize(18, 18)
  pic:SetPoint("LEFT", 8, 0)
  pic:SetTexture("Interface\\Icons\\" .. icon)
  pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("LEFT", 33, 0)
  b.label:SetText(name)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.85, 0.4, 0.18)
  b:SetScript("OnClick", function() select(i) end)
  return b
end

-- a logó mögötti lassan lüktetö fény
local function pulse(tx)
  if not tx.CreateAnimationGroup then return end
  local group = tx:CreateAnimationGroup()
  group:SetLooping("BOUNCE")
  local a = group:CreateAnimation("Alpha")
  a:SetFromAlpha(0.25)
  a:SetToAlpha(0.75)
  a:SetDuration(2.2)
  group:Play()
end

-- lassan felszálló arany szikrák
function embers(parent)
  for i = 1, 26 do
    local e = parent:CreateTexture(nil, "OVERLAY")
    local size = math.random(5, 12)
    e:SetSize(size, size)
    local left = i % 2 == 0
    e:SetPoint("BOTTOMLEFT", left and math.random(0, 190) or math.random(W - 190, W), math.random(10, 420))
    e:SetTexture(MEDIA .. "glow")
    e:SetBlendMode("ADD")
    e:SetAlpha(0)
    if e.CreateAnimationGroup then
      local group = e:CreateAnimationGroup()
      group:SetLooping("REPEAT")
      local time = math.random(40, 80) / 10
      local move = group:CreateAnimation("Translation")
      move:SetOffset(math.random(-30, 30), math.random(70, 170))
      move:SetDuration(time)
      local show = group:CreateAnimation("Alpha")
      show:SetFromAlpha(0)
      show:SetToAlpha(0.8)
      show:SetDuration(time / 2)
      show:SetSmoothing("IN_OUT")
      local hide = group:CreateAnimation("Alpha")
      hide:SetFromAlpha(0.8)
      hide:SetToAlpha(0)
      hide:SetStartDelay(time / 2)
      hide:SetDuration(time / 2)
      group:Play()
    end
  end
end

-- kisebb képernyön arányosan kicsinyít
local function fit()
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  if type(sw) == "number" and type(sh) == "number" and sw > 0 and sh > 0 then
    main:SetScale(math.min(1.12, (sw - 80) / W, (sh - 80) / H))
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
  skin(main, DEEP, 0.98, 2)
  art(main, "bg", W - 4, H - 4, 2, -2, "BACKGROUND", 1)
  art(main, "header", W - 4, 136, 2, -2, "BORDER")
  art(main, "banner", 176, 446, 10, -118, "BORDER")

  local border = BC.Border(main, W, H, 28)
  local top = CreateFrame("Frame", nil, main)
  top:SetAllPoints()
  top:SetFrameLevel(border:GetFrameLevel() + 1)
  pulse(art(top, "glow", 260, 260, -70, 74, "ARTWORK"))
  art(top, "logo", 170, 170, -24, 30, "OVERLAY")

  -- lüktetö fény a cím mögött
  pulse(art(main, "glow", 520, 110, (W - 520) / 2, 12, "ARTWORK", -1))
  -- címer a felsö kereten
  art(top, "crest", 74, 74, (W - 74) / 2, 50, "OVERLAY", 2)
  local shade = main:CreateTexture(nil, "BACKGROUND", nil, -8)
  shade:SetPoint("TOPLEFT", -74, 74)
  shade:SetPoint("BOTTOMRIGHT", 74, -74)
  shade:SetTexture(MEDIA .. "shadow")
  embers(top)

  local title = main:CreateFontString(nil, "OVERLAY")
  title:SetFont("Fonts\\MORPHEUS.TTF", 46, "OUTLINE")
  title:SetPoint("TOP", 0, -20)
  title:SetTextColor(0.98, 0.86, 0.52)
  title:SetText("Broken Crowns")

  local who = main:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  who:SetPoint("TOPLEFT", 200, -82)
  local mode = main:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  mode:SetPoint("TOPLEFT", 200, -106)

  local box = CreateFrame("Frame", nil, main)
  box:SetSize(156, 39)
  box:SetPoint("TOPRIGHT", -52, -84)
  local badge = box:CreateTexture(nil, "BACKGROUND")
  badge:SetAllPoints()
  badge:SetTexture(MEDIA .. "badge")
  local dkp = box:CreateFontString(nil, "OVERLAY")
  dkp:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
  dkp:SetPoint("CENTER")
  dkp:SetTextColor(0.98, 0.86, 0.52)
  -- díszvonal a cím alatt
  art(main, "divider", 420, 16, (W - 420) / 2, -66, "ARTWORK")
  art(main, "wing_l", 150, 38, W / 2 - 320, -24, "ARTWORK")
  art(main, "wing_r", 150, 38, W / 2 + 170, -24, "ARTWORK")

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

  local close = BC.Button(main, "X", 24, function() main:Hide() end)
  close:SetPoint("TOPRIGHT", -20, -18)

  -- a sorszám a fül azonosítója, a lista sorrendje a menü sorrendje
  local menu = {
    { 1, "Guild", "INV_Shirt_GuildTabard_01", BC.BuildRoster },
    { 10, "Üzenöfal", "INV_Letter_15", BC.BuildBoard },
    { 2, "DKP", "INV_Misc_Coin_01", BC.BuildDKP },
    { 9, "Aukció", "INV_Misc_Bag_10", BC.BuildAuction },
    { 5, "Raid", "Ability_Warrior_BattleShout", BC.BuildRaid },
    { 6, "Proffok", "Trade_BlackSmithing", BC.BuildProfs },
    { 7, "Gear", "INV_Chest_Plate01", BC.BuildGear },
    { 11, "BiS", "INV_Sword_39", BC.BuildBiS },
    { 8, "Warn", "INV_Misc_Note_01", BC.BuildWarns },
    { 13, "Marketplace", "INV_Misc_Note_02", BC.BuildMarket },
    { 12, "Guildbank", "INV_Misc_Bag_07", BC.BuildBank },
    { 4, "Beállítások", "Trade_Engineering", BC.BuildSettings },
  }
  for pos, def in ipairs(menu) do
    local i = def[1]
    -- a Beállítások legalul, kis térközzel
    tabs[i] = navButton(i, def[2], def[3], -156 - (pos - 1) * 32 - (pos == #menu and 4 or 0))
    local p = CreateFrame("Frame", nil, main)
    p:SetPoint("TOPLEFT", 196, -148)
    p:SetPoint("BOTTOMRIGHT", -16, 112)
    p:Hide()
    panels[i] = p
    local inset = CreateFrame("Frame", nil, p, "BackdropTemplate")
    inset:SetPoint("TOPLEFT", 2, 0)
    inset:SetPoint("BOTTOMRIGHT", -2, 0)
    inset:SetFrameLevel(p:GetFrameLevel())
    skin(inset, DEEP, 0.45, 1)
    for _, c in ipairs({ { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }) do
      local f = inset:CreateTexture(nil, "OVERLAY")
      f:SetSize(34, 34)
      f:SetPoint(c[1])
      f:SetTexture(MEDIA .. "flourish")
      f:SetTexCoord(c[2], c[3], c[4], c[5])
    end
    def[4](p)
  end

  local motd = CreateFrame("Frame", nil, main, "BackdropTemplate")
  motd:SetSize(992, 82)
  motd:SetPoint("BOTTOM", 0, 20)
  skin(motd, DEEP, 1, 2)
  local back = motd:CreateTexture(nil, "BORDER")
  back:SetPoint("TOPLEFT", 2, -2)
  back:SetPoint("BOTTOMRIGHT", -2, 2)
  back:SetTexture(MEDIA .. "motd")
  BC.Border(motd, 992, 82, 8)
  for _, x in ipairs({ -285, 285 }) do
    local line = motd:CreateTexture(nil, "ARTWORK")
    line:SetSize(240, 14)
    line:SetPoint("TOP", x, -12)
    line:SetTexture(MEDIA .. "divider")
  end
  local head = motd:CreateFontString(nil, "OVERLAY")
  head:SetFont("Fonts\\MORPHEUS.TTF", 20, "OUTLINE")
  head:SetPoint("TOP", 0, -9)
  head:SetTextColor(0.98, 0.86, 0.52)
  head:SetText("Guild Message of the Day")
  local message = motd:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  message:SetPoint("TOP", 0, -34)
  message:SetSize(950, 42)
  message:SetJustifyV("MIDDLE")
  local function update()
    local get = (C_GuildInfo and C_GuildInfo.GetMOTD) or GetGuildRosterMOTD
    local text = get and get()
    if issecretvalue and issecretvalue(text) then return end
    message:SetText((text and text ~= "") and text or "Nincs napi üzenet.")
  end
  motd:RegisterEvent("GUILD_MOTD")
  motd:RegisterEvent("GUILD_ROSTER_UPDATE")
  motd:SetScript("OnEvent", function(_, event, text)
    if event == "GUILD_MOTD" and text and not (issecretvalue and issecretvalue(text)) then
      message:SetText(text)
    else
      update()
    end
  end)
  motd:SetScript("OnShow", update)
  update()
  -- olvasatlan üzenetek jelzése
  local badge = CreateFrame("Frame", nil, tabs[10])
  badge:SetSize(20, 20)
  badge:SetPoint("TOPRIGHT", 6, 7)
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
