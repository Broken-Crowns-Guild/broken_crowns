local _, BC = ...

local function fs(p, font, point, x, y, w)
  local t = p:CreateFontString(nil, "OVERLAY", font)
  t:SetPoint(point, x, y)
  if w then t:SetWidth(w); t:SetJustifyH("LEFT"); t:SetWordWrap(false) end
  return t
end
BC.Text = fs

-- al-fülek arany aláhúzással
function BC.SubTabs(p, names)
  local frames, buttons = {}, {}
  local function pick(i)
    for n, f in ipairs(frames) do
      f:SetShown(n == i)
      buttons[n].line:SetShown(n == i)
    end
  end
  for i, name in ipairs(names) do
    local b = BC.Button(p, name, #name > 16 and 260 or 130, function() pick(i) end)
    b:SetPoint("TOPLEFT", 15 + (i - 1) * 136, -8)
    b.line = b:CreateTexture(nil, "OVERLAY")
    b.line:SetPoint("BOTTOMLEFT", 2, -3)
    b.line:SetPoint("BOTTOMRIGHT", -2, -3)
    b.line:SetHeight(3)
    b.line:SetColorTexture(1, 0.82, 0.35, 1)
    buttons[i] = b
    local f = CreateFrame("Frame", nil, p)
    f:SetPoint("TOPLEFT", 0, -40)
    f:SetPoint("BOTTOMRIGHT")
    f:Hide()
    f.button = b
    frames[i] = f
  end
  pick(1)
  frames.pick = pick
  return frames
end

-- tárgy azonosító a tételböl; régi bejegyzésnél a név alapján keressük meg
function BC.LootID(reason)
  local id = reason:match("^loot:(%d+):")
  if id then return tonumber(id) end
  local name = reason:match("^loot: ?(.+)$")
  if not name then return end
  for itemID, info in pairs(BC.BIS_ITEMS or {}) do
    if info:match("^([^|]*)") == name then return itemID end
  end
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local link = get and select(2, get(name))
  return link and tonumber(link:match("item:(%d+)"))
end

function BC.ItemTooltip(row)
  row:SetScript("OnEnter", function(self)
    if not self.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. self.itemID)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- loot indok: "loot:itemID:minöség:név"
function BC.LootInfo(reason)
  local id, q, name = reason:match("^loot:(%d+):(%d+):(.*)$")
  if not id then return end
  local c = ({ [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" })[tonumber(q)] or "ffffff"
  local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  return "|cff" .. c .. "[" .. name .. "]|r", getIcon and getIcon(tonumber(id))
end

local function classes()
  local t = {}
  for i = 1, (GetNumGuildMembers() or 0) do
    local name, rank, _, _, _, _, _, _, online, _, classFile = GetGuildRosterInfo(i)
    if name then t[BC.Name(name)] = { rank = rank, online = online, class = classFile } end
  end
  return t
end

local function colored(name, info)
  local c = info and info.class and RAID_CLASS_COLORS[info.class]
  if not c or not c.colorStr then return name end
  return "|c" .. c.colorStr .. name .. "|r"
end

local function wheel(frame, fn)
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta) fn(-delta * 3) end)
end

local function standings(p)
  local rows, list, selected, offset, filter = {}, {}, {}, 0, 1
  local FILTERS = { "Teljes guild", "Akinek van DKP", "Parti / raid" }
  local members, draw = {}, nil
  local search = BC.Input(p, 210)
  search:SetPoint("TOPLEFT", 15, -4)
  local filterButton = BC.Button(p, FILTERS[1], 160, function() filter = filter % 3 + 1; offset = 0; draw() end)
  filterButton:SetPoint("LEFT", search, "RIGHT", 8, 0)
  local count = fs(p, "GameFontDisableSmall", "TOPRIGHT", -20, -10)
  fs(p, "GameFontNormalSmall", "TOPLEFT", 36, -36):SetText("JÁTÉKOS")
  fs(p, "GameFontNormalSmall", "TOPLEFT", 450, -36):SetText("RANG")
  fs(p, "GameFontNormalSmall", "TOPRIGHT", -70, -36):SetText("DKP")

  draw = function()
    members = classes()
    local bal, raid = BC.Balances(), {}
    for _, n in ipairs((BC.RaidNames())) do raid[n] = true end
    local names = {}
    for n in pairs(members) do names[BC.MainOf(n)] = true end
    for n in pairs(bal) do names[n] = true end
    wipe(list)
    local q = search:GetText():lower()
    for n in pairs(names) do
      local ok = filter == 1 or (filter == 2 and (bal[n] or 0) ~= 0) or (filter == 3 and raid[n])
      if ok and n:lower():find(q, 1, true) then list[#list + 1] = { name = n, dkp = bal[n] or 0, group = raid[n] } end
    end
    table.sort(list, function(a, b)
      -- a csoportban lévök mindig elöl
      if (raid[a.name] or false) ~= (raid[b.name] or false) then return raid[a.name] == true end
      if a.dkp ~= b.dkp then return a.dkp > b.dkp end
      return a.name < b.name
    end)
    offset = math.max(0, math.min(offset, #list - #rows))
    for i, row in ipairs(rows) do
      local d = list[i + offset]
      row.data = d
      row:SetShown(d ~= nil)
      if d then
        local m = members[d.name]
        row.dot:SetColorTexture(0.3, 0.85, 0.45, (m and m.online) and 1 or 0.12)
        row.name:SetText(colored(d.name, m) .. (d.group and "  |cff66ccff[parti]|r" or "") .. (BC.db.bench[d.name] and "  (kispad)" or ""))
        row.rank:SetText(m and m.rank or "")
        row.dkp:SetText(d.dkp)
        row.sel:SetShown(selected[d.name] == true)
      end
    end
    filterButton:SetText(FILTERS[filter])
    count:SetText(#list .. " játékos")
  end

  -- a "..." gomb menüje
  local menu = CreateFrame("Frame", nil, p, "BackdropTemplate")
  menu:SetSize(130, 30)
  menu:SetFrameStrata("DIALOG")
  BC.Skin(menu)
  local entry = BC.Button(menu, "History", 140, function()
    menu:Hide()
    BC.ShowHistory(menu.name)
  end)
  entry:SetPoint("CENTER")
  menu:Hide()
  p:HookScript("OnHide", function() menu:Hide() end)

  for i = 1, 12 do
    local row = BC.Row(p, 630, -30 - i * 22, i)
    row:SetHeight(22)
    row.dot = row:CreateTexture(nil, "ARTWORK")
    row.dot:SetSize(8, 8)
    row.dot:SetPoint("LEFT", 6, 0)
    row.name = fs(row, "GameFontHighlight", "LEFT", 22, 0, 390)
    row.rank = fs(row, "GameFontDisable", "LEFT", 435, 0, 220)
    row.dkp = fs(row, "GameFontHighlightLarge", "RIGHT", -52, 0)
    local more = CreateFrame("Button", nil, row)
    more:SetSize(34, 20)
    more:SetPoint("RIGHT", -6, 0)
    local dots = fs(more, "GameFontNormalLarge", "CENTER", 0, 4)
    dots:SetText("...")
    local shine = more:CreateTexture(nil, "HIGHLIGHT")
    shine:SetAllPoints()
    shine:SetColorTexture(1, 0.85, 0.4, 0.2)
    more:SetScript("OnClick", function(self)
      if menu:IsShown() and menu.name == row.data.name then menu:Hide() return end
      menu.name = row.data.name
      menu:ClearAllPoints()
      menu:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -2)
      menu:Show()
    end)
    row:SetScript("OnClick", function(self)
      local n = self.data.name
      selected[n] = not selected[n] or nil
      draw()
    end)
    rows[i] = row
  end

  local amount = BC.Input(p, 70)
  amount:SetPoint("BOTTOMLEFT", 90, 42)
  local reason = BC.Input(p, 520)
  reason:SetPoint("BOTTOMLEFT", 225, 42)
  reason:SetMaxLetters(30)
  fs(p, "GameFontNormalSmall", "BOTTOMLEFT", 15, 48):SetText("DKP (+/-)")
  fs(p, "GameFontNormalSmall", "BOTTOMLEFT", 175, 48):SetText("Indok")

  local function values()
    local n = tonumber(amount:GetText())
    if not n or n ~= math.floor(n) or n == 0 then BC.Print("Adj meg egy egész számot.") return end
    local r = reason:GetText()
    return n, r ~= "" and r or "kézi"
  end
  local function button(text, x, y, fn)
    local b = BC.Button(p, text, 154, fn)
    b:SetPoint("BOTTOMLEFT", x, y)
  end
  for i, q in ipairs({ { "boss", "Boss kill" }, { "raid", "Teljes raid" }, { "start", "Pontos kezdés" } }) do
    button(q[2], 15 + (i - 1) * 161, 76, function() BC.AwardRaid(BC.db.cfg[q[1]], q[2]) end)
  end
  button("Parti kijelölése", 498, 76, function()
    local group = BC.RaidNames()
    if #group == 0 then BC.Print("Nem vagy csoportban.") return end
    -- ha már mind ki van jelölve, a gomb törli a kijelölést
    local all = true
    for _, n in ipairs(group) do all = all and selected[n] == true end
    for _, n in ipairs(group) do selected[n] = not all or nil end
    offset = 0
    draw()
  end)
  button("Kijelölteknek", 15, 8, function()
    local n, r = values()
    local names = {}
    for name in pairs(selected) do names[#names + 1] = name end
    if n and #names > 0 then BC.AwardList(names, n, r); wipe(selected); draw() end
  end)
  button("Egész raidnek", 176, 8, function()
    local n, r = values()
    if n then BC.AwardRaid(n, r) end
  end)

  search:SetScript("OnTextChanged", function() offset = 0; draw() end)
  wheel(p, function(d) offset = offset + d; draw() end)
  p:SetScript("OnShow", draw)
  p:RegisterEvent("GROUP_ROSTER_UPDATE")
  p:SetScript("OnEvent", function() if p:IsVisible() then draw() end end)
  return draw
end

local function history(p)
  local rows, list, offset = {}, {}, 0
  local draw
  local search = BC.Input(p, 260)
  search:SetPoint("TOPLEFT", 15, -4)
  local count = fs(p, "GameFontDisableSmall", "TOPRIGHT", -20, -10)
  local chip = BC.Button(p, "", 260, function() BC.historyFilter = nil; offset = 0; draw() end)
  chip:SetPoint("LEFT", search, "RIGHT", 10, 0)

  draw = function()
    local filter = BC.historyFilter
    chip:SetShown(filter ~= nil)
    chip:SetText(filter and (filter .. "   (x)") or "")
    local members = classes()
    local entries, groups = {}, {}
    for _, e in pairs(BC.db.ledger) do entries[#entries + 1] = e end
    table.sort(entries, function(a, b)
      if a.time ~= b.time then return a.time > b.time end
      return a.id > b.id
    end)
    wipe(list)
    local q = search:GetText():lower()
    for _, e in ipairs(entries) do
      local author = BC.Author(e)
      if (e.player .. " " .. e.reason .. " " .. author):lower():find(q, 1, true) then
        -- az egyszerre kiosztott azonos tételek egy sorba kerülnek
        local key = e.time .. author .. e.amount .. e.reason
        local g = groups[key]
        if g then g.n = g.n + 1
        else
          g = { e = e, n = 1, author = author }
          groups[key] = g
          list[#list + 1] = g
        end
        if filter and BC.MainOf(e.player) == filter then g.has = true end
      end
    end
    -- játékosra szürve a csoportos tétel a teljes létszámmal látszik
    if filter then
      for i = #list, 1, -1 do
        if not list[i].has then table.remove(list, i) end
      end
    end
    offset = math.max(0, math.min(offset, #list - #rows))
    for i, row in ipairs(rows) do
      local g = list[i + offset]
      row.data = g
      row:SetShown(g ~= nil)
      if g then
        local e = g.e
        row.itemID = BC.LootID(e.reason)
        local link, icon = BC.LootInfo(e.reason)
        local who = colored(e.player, members[e.player])
        local what = e.reason:find("^undo ") and "visszavonás" or e.reason
        if link then
          what = link .. "  »  " .. who
        elseif e.amount ~= 0 and g.n == 1 then
          what = what .. "  »  " .. who
        end
        row.icon:SetTexture(icon or (e.reason:find("^Boss") and "Interface\\Icons\\Spell_Fire_Fire") or (e.amount > 0 and "Interface\\Icons\\INV_Misc_Coin_01" or "Interface\\Icons\\INV_Misc_Note_01"))
        row.top:SetText(what)
        row.sub:SetText((g.n > 1 and (g.n .. " játékos  ·  ") or "") .. date("%Y.%m.%d %H:%M", e.time) .. "  ·  " .. g.author)
        local color = e.amount > 0 and "|cff5fd98a+" or "|cffee6a6a"
        row.value:SetText(e.amount == 0 and "" or (color .. e.amount .. (g.n > 1 and " fejenként" or "") .. "|r"))
      end
    end
    count:SetText(#list .. " bejegyzés")
  end

  for i = 1, 9 do
    local row = BC.Row(p, 630, 6 - i * 42, i)
    row:SetHeight(41)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(32, 32)
    row.icon:SetPoint("LEFT", 5, 0)
    row.top = fs(row, "GameFontHighlight", "TOPLEFT", 46, -6, 620)
    row.sub = fs(row, "GameFontDisableSmall", "BOTTOMLEFT", 46, 6, 620)
    row.value = fs(row, "GameFontNormalLarge", "RIGHT", -12, 0)
    -- visszavonás csak egyedi tételnél
    row:SetScript("OnClick", function(self)
      local g = self.data
      if g.n == 1 and g.e.amount ~= 0 and BC.IsManager() then
        StaticPopup_Show("BC_UNDO", g.e.player .. " " .. g.e.amount, nil, g.e.id)
      elseif g.n > 1 then
        BC.Print("Csoportos tétel: keress rá a játékos nevére, és vond vissza egyenként.")
      end
    end)
    BC.ItemTooltip(row)
    rows[i] = row
  end

  search:SetScript("OnTextChanged", function() offset = 0; draw() end)
  wheel(p, function(d) offset = offset + d; draw() end)
  p:SetScript("OnShow", draw)
  return draw
end

function BC.BuildDKP(p)
  local frames = BC.SubTabs(p, { "Állás", "Log", "Beállítások" })
  local a, b = standings(frames[1]), history(frames[2])
  function BC.ShowHistory(name)
    BC.historyFilter = name
    frames.pick(2)
    b()
  end
  BC.BuildOptions(frames[3])
  -- kézi frissítés
  -- szöveges, arany gomb
  local sync = CreateFrame("Button", nil, p)
  sync:SetSize(110, 24)
  sync:SetPoint("TOPRIGHT", -18, -7)
  local face = sync:CreateTexture(nil, "BACKGROUND")
  face:SetAllPoints()
  face:SetTexture("Interface\\AddOns\\BrokenCrowns\\Media\\button_on")
  local label = sync:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetPoint("CENTER")
  label:SetTextColor(0.16, 0.09, 0.01)
  label:SetShadowOffset(0, 0)
  label:SetText("Frissítés")
  local glow = sync:CreateTexture(nil, "HIGHLIGHT")
  glow:SetPoint("TOPLEFT", 6, -2)
  glow:SetPoint("BOTTOMRIGHT", -6, 2)
  glow:SetColorTexture(1, 1, 1, 0.22)
  sync:SetScript("OnMouseDown", function() label:SetPoint("CENTER", 1, -1) end)
  sync:SetScript("OnMouseUp", function() label:SetPoint("CENTER", 0, 0) end)
  sync:SetScript("OnClick", function()
    BC.UpdateRanks()
    BC.RequestSync(true)
    a(); b()
    BC.Print("DKP frissítés kérve. Néhány másodperc, amíg megérkezik.")
  end)
  sync:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("DKP frissítése")
    GameTooltip:Show()
  end)
  sync:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local function access()
    local allowed = BC.CanSettings()
    frames[3].button:SetShown(allowed)
    if not allowed and frames[3]:IsShown() then frames.pick(1) end
  end
  p:SetScript("OnShow", function() BC.UpdateRanks(); access(); a(); b(); BC.RequestSync() end)
  BC.RefreshDKP = function()
    access()
    if frames[1]:IsVisible() then a() end
    if frames[2]:IsVisible() then b() end
  end
end

-- Aukció fül
function BC.BuildAuction(p)
  local rows, offset = {}, 0
  local card = CreateFrame("Frame", nil, p, "BackdropTemplate")
  card:SetPoint("TOPLEFT", 15, -10)
  card:SetSize(798, 126)
  BC.Skin(card)
  fs(card, "GameFontNormalLarge", "TOPLEFT", 14, -12):SetText("Tárgy aukciója")
  fs(card, "GameFontDisableSmall", "TOPLEFT", 14, -34):SetText("Shift+katt egy tárgyra a mezöbe, vagy Alt+katt bármelyik tárgyra (táska, loot, chat)")
  local box = BC.Input(card, 600)
  box:SetPoint("TOPLEFT", 14, -52)
  box:SetHeight(28)
  local start = BC.Button(card, "Aukció indítása", 160, function()
    if box:GetText() ~= "" then BC.StartAuction(box:GetText()); box:SetText("") end
  end)
  start:SetPoint("LEFT", box, "RIGHT", 10, 0)
  start:SetHeight(28)
  local inputs = {}
  for i, def in ipairs({ { "minbid", "Minimum licit" }, { "sec", "Idö (mp)" } }) do
    local x = 14 + (i - 1) * 190
    fs(card, "GameFontNormalSmall", "TOPLEFT", x, -96):SetText(def[2])
    local e = BC.Input(card, 60)
    e:SetPoint("TOPLEFT", x + 100, -90)
    e:SetNumeric(true)
    e:SetScript("OnTextChanged", function(self)
      local v = tonumber(self:GetText())
      if v and v > 0 then BC.db.cfg[def[1]] = v end
    end)
    inputs[def[1]] = e
  end
  local stop = BC.Button(card, "Leállítás", 100, function() BC.StopAuction() end)
  stop:SetPoint("TOPRIGHT", -14, -90)

  local function fill(link) if box:IsVisible() then box:SetText(link) end end
  if hooksecurefunc then
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
      hooksecurefunc(ChatFrameUtil, "InsertLink", function(link) if box:HasFocus() then fill(link) end end)
    elseif ChatEdit_InsertLink then
      hooksecurefunc("ChatEdit_InsertLink", function(link) if box:HasFocus() then fill(link) end end)
    end
    if HandleModifiedItemClick then
      hooksecurefunc("HandleModifiedItemClick", function(link) if link and IsAltKeyDown() then fill(link) end end)
    end
  end

  fs(p, "GameFontNormal", "TOPLEFT", 18, -148):SetText("LEGUTÓBB KIOSZTVA")
  local function draw()
    local members, list = classes(), {}
    for _, e in pairs(BC.db.ledger) do
      if e.amount < 0 and e.reason:find("^loot") then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) return a.time > b.time end)
    offset = math.max(0, math.min(offset, #list - #rows))
    for i, row in ipairs(rows) do
      local e = list[i + offset]
      row:SetShown(e ~= nil)
      if e then
        row.itemID = BC.LootID(e.reason)
        local link, icon = BC.LootInfo(e.reason)
        row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_Note_01")
        row.item:SetText(link or e.reason:gsub("^loot: ?", ""))
        row.who:SetText(colored(e.player, members[e.player]) .. "  " .. date("%m.%d.", e.time))
        row.value:SetText(-e.amount .. " DKP")
      end
    end
  end
  for i = 1, 10 do
    local row = BC.Row(p, 630, -140 - i * 29, i)
    row:SetHeight(28)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("LEFT", 4, 0)
    row.item = fs(row, "GameFontHighlight", "LEFT", 36, 0, 420)
    row.who = fs(row, "GameFontHighlight", "LEFT", 480, 0, 220)
    row.value = fs(row, "GameFontNormal", "RIGHT", -12, 0)
    BC.ItemTooltip(row)
    rows[i] = row
  end
  wheel(p, function(d) offset = offset + d; draw() end)
  p:SetScript("OnShow", function()
    for k, e in pairs(inputs) do e:SetText(tostring(BC.db.cfg[k] or (k == "sec" and 30 or 1))) end
    draw()
  end)
end
