local _, BC = ...

-- A guild bank csak a bankárnál nyitható meg. Ilyenkor az addon elmenti a tartalmát,
-- és elküldi a guildnek, így távolról is megnézhetö.
local function db() BC.db.bank = BC.db.bank or {}; return BC.db.bank end
local function refresh() if BC.RefreshBank then BC.RefreshBank() end end

local function send(tab, data)
  local chunks, current = {}, ""
  for pair in data.items:gmatch("[^,]+") do
    if #current + #pair > 170 then chunks[#chunks + 1] = current; current = "" end
    current = current == "" and pair or (current .. "," .. pair)
  end
  chunks[#chunks + 1] = current
  for i, chunk in ipairs(chunks) do
    BC.Push(table.concat({ "J", data.time, tab, i, #chunks, chunk }, "^"))
  end
end

local function scan()
  if not (GetNumGuildBankTabs and GetGuildBankItemLink) or not BC.IsMember() then return end
  for tab = 1, GetNumGuildBankTabs() do
    local _, _, viewable = GetGuildBankTabInfo(tab)
    if viewable then
      local count, order, found = {}, {}, false
      for slot = 1, 98 do
        local link = GetGuildBankItemLink(tab, slot)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then
          local _, n = GetGuildBankItemInfo(tab, slot)
          if not count[id] then order[#order + 1] = id end
          count[id] = (count[id] or 0) + (n or 1)
          found = true
        end
      end
      local parts = {}
      for _, id in ipairs(order) do parts[#parts + 1] = id .. ":" .. count[id] end
      local items = table.concat(parts, ",")
      local old = db()[tab]
      -- üres eredményt csak akkor mentünk, ha még nincs adat (a lap lehet, hogy még töltödik)
      if (found or not old) and (not old or old.items ~= items) then
        db()[tab] = { time = GetServerTime(), items = items }
        send(tab, db()[tab])
      end
    end
  end
  refresh()
end

local incoming = {}
local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    C_Timer.After(math.random(8, 30), function()
      if BC.IsManager() then
        for tab, data in pairs(db()) do send(tab, data) end
      end
    end)
    return
  end
  local t, tab, i, n, items = record:match("^J%^(%d+)%^(%d+)%^(%d+)%^(%d+)%^([%d:,]*)$")
  t, tab, i, n = tonumber(t), tonumber(tab), tonumber(i), tonumber(n)
  if not t or not BC.IsGuildie(sender) or (db()[tab] and db()[tab].time >= t) then return end
  local key = sender .. tab .. ":" .. t
  incoming[key] = incoming[key] or {}
  incoming[key][i] = items
  for part = 1, n do
    if not incoming[key][part] then return end
  end
  db()[tab] = { time = t, items = table.concat(incoming[key], ",", 1, n) }
  incoming[key] = nil
  refresh()
end

function BC.BuildBank(p)
  local rows, offset = {}, 0
  local search = BC.Input(p, 220)
  search:SetPoint("TOPLEFT", 15, -10)
  local info = BC.Text(p, "GameFontDisableSmall", "TOPRIGHT", -20, -16)
  local empty = BC.Text(p, "GameFontDisable", "CENTER", 0, 0)
  empty:SetText("Nincs még adat. Valaki nyissa meg a guild bankot a bankárnál.")

  local function draw()
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    local list, newest, q = {}, 0, search:GetText():lower()
    for tab, data in pairs(db()) do
      newest = math.max(newest, data.time)
      for sid, n in data.items:gmatch("(%d+):(%d+)") do
        local id = tonumber(sid)
        local name, link = getInfo(id)
        if q == "" or (name and name:lower():find(q, 1, true)) then
          list[#list + 1] = { id = id, n = n, tab = tab, link = link or ("item " .. id) }
        end
      end
    end
    table.sort(list, function(a, b)
      if a.tab ~= b.tab then return a.tab < b.tab end
      return a.id < b.id
    end)
    offset = math.max(0, math.min(offset, #list - #rows))
    for i, row in ipairs(rows) do
      local d = list[i + offset]
      row.d = d
      row:SetShown(d ~= nil)
      if d then
        row.icon:SetTexture(getIcon and getIcon(d.id))
        row.name:SetText(d.link)
        row.count:SetText("x" .. d.n .. "   |cff888888" .. d.tab .. ". lap|r")
      end
    end
    empty:SetShown(newest == 0)
    info:SetText(newest > 0 and ("Frissítve: " .. date("%Y.%m.%d %H:%M", newest)) or "")
  end

  for i = 1, 16 do
    local row = BC.Row(p, 630, -18 - i * 26, i)
    row:SetHeight(25)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 4, 0)
    row.name = BC.Text(row, "GameFontHighlight", "LEFT", 34, 0, 600)
    row.count = BC.Text(row, "GameFontNormal", "RIGHT", -10, 0)
    row:SetScript("OnEnter", function(self)
      if not self.d then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink("item:" .. self.d.id)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = row
  end

  search:SetScript("OnTextChanged", function() offset = 0; draw() end)
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 3; draw() end)
  p:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  p:SetScript("OnEvent", function() if p:IsVisible() then draw() end end)
  p:SetScript("OnShow", function() draw(); BC.RequestSync() end)
  BC.RefreshBank = function() if p:IsVisible() then draw() end end
end

local f = CreateFrame("Frame")
if GetNumGuildBankTabs then
  f:RegisterEvent("GUILDBANKBAGSLOTS_CHANGED")
  f:RegisterEvent("GUILDBANK_UPDATE_TABS")
end
local pending
f:SetScript("OnEvent", function(_, event)
  if event == "GUILDBANK_UPDATE_TABS" then
    for tab = 1, GetNumGuildBankTabs() do QueryGuildBankTab(tab) end
  elseif event == "GUILDBANKBAGSLOTS_CHANGED" and not pending then
    pending = true
    C_Timer.After(3, function() pending = false; scan() end)
  end
end)
