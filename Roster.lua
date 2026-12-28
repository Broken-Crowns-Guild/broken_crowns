local _, BC = ...

local ROWS, offset, members, selected = 20, 0, {}, nil
local win, search, rows, status

function BC.SetMain(alt, main)
  if not BC.IsManager() then BC.Print("Alt-main párosításhoz officer rang kell.") return end
  local alts = BC.db.alts
  -- ha a kiválasztott main maga is alt, az ö mainjéhez kötjük
  if main then main = alts[main] or main end
  if main == alt then main = nil end
  alts[alt] = main
  BC.ShareAlt(alt)
  if main then
    for a, m in pairs(alts) do
      if m == alt then alts[a] = main; BC.ShareAlt(a) end
    end
  end
  BC.Print(main and (alt .. " → " .. main) or (alt .. " párosítása törölve"))
  if BC.Refresh then BC.Refresh() end
  if BC.RefreshDKP then BC.RefreshDKP() end
end

local function collect()
  wipe(members)
  local query = search:GetText():lower()
  for i = 1, (GetNumGuildMembers() or 0) do
    local full, rank, rankIndex, level, class, zone, note, _, online, _, classFile = GetGuildRosterInfo(i)
    if full then
      local name = BC.Name(full)
      local main = BC.db.alts[name]
      local text = table.concat({ name, rank or "", class or "", note or "", main or "" }, " "):lower()
      if query == "" or text:find(query, 1, true) then
        members[#members + 1] = { name = name, rank = rank, rankIndex = rankIndex, level = level,
          classFile = classFile, zone = zone, online = online, main = main }
      end
    end
  end
  table.sort(members, function(a, b)
    if a.online ~= b.online then return a.online and true or false end
    if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
    return a.name < b.name
  end)
end

local function draw()
  offset = math.max(0, math.min(offset, #members - ROWS))
  for i, row in ipairs(rows) do
    local m = members[i + offset]
    row.member = m
    row:SetShown(m ~= nil)
    if m then
      local c = RAID_CLASS_COLORS[m.classFile] or NORMAL_FONT_COLOR
      row.cols[1]:SetText(m.name)
      row.cols[1]:SetTextColor(c.r, c.g, c.b)
      local warned = BC.IsWarned and BC.IsWarned(m.name)
      if warned then row.cols[1]:SetTextColor(1, 0.12, 0.1) end
      if not row.warn then
        row.warn = row:CreateTexture(nil, "BORDER")
        row.warn:SetAllPoints()
        row.warn:SetColorTexture(0.7, 0.05, 0.03, 0.28)
      end
      row.warn:SetShown(warned and true or false)
      row.cols[2]:SetText(m.level)
      row.cols[3]:SetText(m.rank)
      row.cols[4]:SetText(m.main or "")
      row.cols[5]:SetText(m.online and (m.zone or "online") or "offline")
      row:SetAlpha(m.online and 1 or 0.5)
      row.dot:SetShown(m.online and true or false)
      row.sel:SetShown(selected == m.name)
    end
  end
  status:SetText(#members .. " tag | kattints egy altra, majd Shift+katt a mainre | jobb katt: törlés")
end

function BC.Refresh()
  if win and win:IsVisible() then
    collect()
    draw()
  end
end

local function onClick(row, button)
  local name = row.member.name
  if button == "RightButton" then
    BC.SetMain(name, nil)
  elseif IsShiftKeyDown() and selected and selected ~= name then
    local alt = selected
    selected = nil
    BC.SetMain(alt, name)
  else
    selected = name
    draw()
  end
end

function BC.BuildRoster(panel)
  win = panel

  search = BC.Input(win, 240)
  search:SetPoint("TOPLEFT", 15, -2)
  search:SetScript("OnTextChanged", function() offset = 0; BC.Refresh() end)

  local hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", search, "RIGHT", 10, 0)
  hint:SetText("Keresés: név, class, rang, jegyzet, main")

  local x = { 6, 200, 260, 430, 590 }
  local w = { 185, 40, 160, 150, 200 }
  local function columns(parent, font)
    local cols = {}
    for i = 1, 5 do
      local fs = parent:CreateFontString(nil, "OVERLAY", font)
      fs:SetPoint("LEFT", x[i], 0)
      fs:SetWidth(w[i])
      fs:SetJustifyH("LEFT")
      fs:SetWordWrap(false)
      cols[i] = fs
    end
    return cols
  end

  local header = CreateFrame("Frame", nil, win)
  header:SetSize(798, 18)
  header:SetPoint("TOPLEFT", 15, -34)
  for i, fs in ipairs(columns(header, "GameFontNormal")) do
    fs:SetText(({ "Név", "Szint", "Rang", "Main", "Hely" })[i])
  end

  rows = {}
  for i = 1, ROWS do
    local row = BC.Row(win, 630, -36 - i * 19, i)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.cols = columns(row, "GameFontHighlightSmall")
    row.cols[1]:SetPoint("LEFT", 22, 0)
    row.dot = row:CreateTexture(nil, "ARTWORK")
    row.dot:SetSize(14, 14)
    row.dot:SetPoint("LEFT", 3, 0)
    row.dot:SetTexture("Interface\\COMMON\\Indicator-Green")
    row:SetScript("OnClick", onClick)
    rows[i] = row
  end

  status = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  status:SetPoint("BOTTOM", 0, 12)

  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta * 3
    draw()
  end)
  win:SetScript("OnShow", function()
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    BC.Refresh()
  end)
end
