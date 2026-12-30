local _, BC = ...

local function short(n) return BC.Name(n) end

function BC.InitConfig()
  local d = BC.db
  d.cfg = d.cfg or { time = 0, boss = d.boss or 10, raid = 20, start = 5, bench = 100 }
  d.perm = d.perm or { time = 0, ranks = { [0] = true, [1] = true }, names = {} }
end

local function isGM()
  local _, _, rankIndex = GetGuildInfo("player")
  return BC.IsMember() and rankIndex == 0
end

local function keys(t)
  local list = {}
  for k in pairs(t) do list[#list + 1] = tostring(k) end
  return table.concat(list, ",")
end

function BC.EncodeValues()
  local c = BC.db.cfg
  return table.concat({ "V", c.time, c.boss, c.raid, c.start, c.bench }, "^")
end

function BC.EncodePerm()
  local p = BC.db.perm
  return table.concat({ "P", p.time, keys(p.ranks), keys(p.names) }, "^")
end

function BC.ReceiveValues(record)
  local time, boss, raid, start, bench = record:match("^V%^(%d+)%^(%d+)%^(%d+)%^(%d+)%^(%d+)$")
  if time and tonumber(time) > BC.db.cfg.time then
    local own = BC.db.cfg
    BC.db.cfg = { minbid = own.minbid, sec = own.sec, time = tonumber(time), boss = tonumber(boss), raid = tonumber(raid),
      start = tonumber(start), bench = tonumber(bench) }
  end
end

-- jogosultságot csak a guild master vagy az 1. rang küldhet
function BC.ReceivePerm(record, senderRank)
  local time, ranks, names = record:match("^P%^(%d+)%^([%d,]*)%^(.*)$")
  if not time or not senderRank or senderRank > 1 or tonumber(time) <= BC.db.perm.time then return end
  local p = { time = tonumber(time), ranks = { [0] = true }, names = {} }
  for r in ranks:gmatch("%d+") do p.ranks[tonumber(r)] = true end
  for n in names:gmatch("[^,]+") do p.names[n] = true end
  BC.db.perm = p
end

local function permChanged()
  BC.db.perm.time = GetServerTime()
  BC.Push(BC.EncodePerm())
end

-- Rangok fül
function BC.BuildRanks(p)
  local rows, nameBox, nameList = {}, nil, nil
  local info = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  info:SetPoint("TOPLEFT", 15, -8)
  info:SetText("DKP módosítási jog. Csak a guild master állíthatja.")

  local function update()
    local count = {}
    for i = 1, (GetNumGuildMembers() or 0) do
      local _, _, r = GetGuildRosterInfo(i)
      if r then count[r] = (count[r] or 0) + 1 end
    end
    local n = GuildControlGetNumRanks() or 0
    for i, row in ipairs(rows) do
      local rank = i - 1
      row:SetShown(i <= n)
      if i <= n then
        row.name:SetText(GuildControlGetRankName(i) .. "  (" .. (count[rank] or 0) .. " fö)")
        row.check:SetChecked(rank == 0 or BC.db.perm.ranks[rank] == true)
        row.check:SetEnabled(rank > 0 and isGM())
      end
    end
    local names = {}
    for name in pairs(BC.db.perm.names) do names[#names + 1] = name end
    nameList:SetText("Külön jogosultak: " .. (#names > 0 and table.concat(names, ", ") or "nincs"))
  end

  for i = 1, 10 do
    local row = BC.Row(p, 630, -10 - i * 24, i)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetPoint("LEFT", 8, 0)
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(24, 24)
    row.check:SetPoint("RIGHT", -10, 0)
    row.check:SetScript("OnClick", function(self)
      if isGM() then
        local on = self:GetChecked() and true or nil
        BC.db.perm.ranks[i - 1] = on
        permChanged()
        BC.Log("jog " .. (on and "adva" or "elvéve") .. ", rang: " .. GuildControlGetRankName(i))
      end
      update()
    end)
    rows[i] = row
  end

  nameBox = BC.Input(p, 180)
  nameBox:SetPoint("BOTTOMLEFT", 15, 40)
  local add = BC.Button(p, "Hozzáad / elvesz", 150, function()
    local name = short(nameBox:GetText():match("^%s*(.-)%s*$"))
    if not isGM() then BC.Print("Ezt csak a guild master állíthatja.") return end
    if name == "" then return end
    BC.db.perm.names[name] = not BC.db.perm.names[name] or nil
    nameBox:SetText("")
    permChanged()
    BC.Log("jog " .. (BC.db.perm.names[name] and "adva: " or "elvéve: ") .. name)
    update()
  end)
  add:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
  nameList = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  nameList:SetPoint("BOTTOMLEFT", 15, 16)
  nameList:SetWidth(620)
  nameList:SetJustifyH("LEFT")
  p:SetScript("OnShow", update)
end

-- Beállítások fül
function BC.BuildSettings(p)
  local fields = {
    { "boss", "Boss kill (DKP)" },
    { "raid", "Teljes raid végigvitele (DKP)" },
    { "start", "Pontos kezdés (DKP)" },
    { "bench", "Kispad: a raid pontjainak hány %-a" },
  }
  local boxes = {}
  for i, def in ipairs(fields) do
    local label = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", 30, -i * 40)
    label:SetText(def[2])
    local e = BC.Input(p, 80)
    e:SetPoint("TOPLEFT", 360, -i * 40 + 5)
    e:SetNumeric(true)
    boxes[def[1]] = e
  end
  local function update()
    for k, e in pairs(boxes) do e:SetText(tostring(BC.db.cfg[k])) end
  end
  local save = BC.Button(p, "Mentés", 140, function()
    if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
    for k, e in pairs(boxes) do
      local v = tonumber(e:GetText())
      if v and v ~= BC.db.cfg[k] then
        BC.Log("beállítás " .. k .. ": " .. BC.db.cfg[k] .. " -> " .. v)
        BC.db.cfg[k] = v
      end
    end
    BC.db.cfg.time = GetServerTime()
    BC.Push(BC.EncodeValues())
    update()
    BC.Print("Beállítások mentve.")
  end)
  save:SetPoint("TOPLEFT", 30, -220)
  p:SetScript("OnShow", update)
end

-- felugró ablak boss kill után
local popup
function BC.ShowBoss(boss)
  if not popup then
    popup = CreateFrame("Frame", "BrokenCrownsBossFrame", UIParent, "BackdropTemplate")
    popup:SetSize(340, 150)
    popup:SetPoint("TOP", 0, -180)
    popup:SetFrameStrata("DIALOG")
    BC.Skin(popup)
    BC.Border(popup, 340, 150, 18)
    popup.title = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    popup.title:SetPoint("TOP", 0, -18)
    popup.title:SetWidth(310)
    local l = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    l:SetPoint("TOP", -40, -62)
    l:SetText("DKP fejenként:")
    popup.amount = BC.Input(popup, 60)
    popup.amount:SetPoint("LEFT", l, "RIGHT", 10, 0)
    popup.amount:SetNumeric(true)
    local ok = BC.Button(popup, "Kiosztom", 130, function()
      local n = tonumber(popup.amount:GetText())
      if n and n > 0 then BC.AwardRaid(n, "Boss: " .. popup.boss) end
      popup:Hide()
    end)
    ok:SetPoint("BOTTOMLEFT", 24, 18)
    local no = BC.Button(popup, "Nem", 130, function() popup:Hide() end)
    no:SetPoint("BOTTOMRIGHT", -24, 18)
  end
  -- ha még nyitva van az elözö boss, azt is jelezzük
  if popup:IsShown() then BC.Print("Kimaradt kiosztás: " .. popup.boss) end
  popup.boss = boss
  popup.title:SetText(boss .. " legyözve!")
  popup.amount:SetText(tostring(BC.BossValue(boss)))
  popup:Show()
end
