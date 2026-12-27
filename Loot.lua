local _, BC = ...

local auction -- amit én vezetek
local seen    -- amire licitálni lehet
local popup
local waiting = {} -- sorban álló tárgyak

local function secret(v) return issecretvalue and issecretvalue(v) end

local function say(text)
  local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  fn(text, IsInRaid() and "RAID" or "GUILD")
end

local function balance(name) return BC.Balances()[BC.MainOf(name)] or 0 end

local function takeBid(id, name, amount)
  amount = tonumber(amount)
  if not auction or auction.id ~= id or not amount then return end
  if amount < auction.min or amount ~= math.floor(amount) or not BC.IsGuildie(name) then return end
  local main = BC.MainOf(name)
  if amount > balance(main) then
    BC.Print(name .. " licitje (" .. amount .. ") több, mint az egyenlege (" .. balance(main) .. ").")
    return
  end
  auction.bids[main] = amount
  BC.Print("Licit: " .. main .. " – " .. amount)
end

local function finish(id)
  if not auction or auction.id ~= id then return end
  local best, winners = 0, {}
  for name, v in pairs(auction.bids) do
    if v > best then best, winners = v, { name }
    elseif v == best then winners[#winners + 1] = name end
  end
  local item = auction.item
  auction = nil
  if waiting[1] then C_Timer.After(3, function() BC.StartAuction(table.remove(waiting, 1)) end) end
  BC.Push("X^" .. id, true)
  if popup and seen and seen.id == id then popup:Hide() end
  if best == 0 then say("Nincs licit: " .. item) return end
  local winner = winners[math.random(#winners)]
  say(winner .. " nyerte: " .. item .. " (" .. best .. " DKP)" .. (#winners > 1 and ", döntetlen után sorsolással" or ""))
  StaticPopup_Show("BC_WIN", winner, best, { name = winner, amount = best, item = item })
end

function BC.Bid(amount)
  if not seen or not tonumber(amount) then return end
  if auction and auction.id == seen.id then
    takeBid(seen.id, BC.UnitFullName("player"), amount)
  else
    BC.Push("B^" .. seen.id .. "^" .. math.floor(tonumber(amount)), true)
    BC.Print("Licit elküldve: " .. amount)
  end
end

local function show(id, item, duration, min)
  seen = { id = id, item = item }
  if not popup then
    popup = CreateFrame("Frame", "BrokenCrownsLootFrame", UIParent, "BackdropTemplate")
    popup:SetSize(340, 160)
    popup:SetPoint("TOP", 0, -360)
    popup:SetFrameStrata("DIALOG")
    BC.Skin(popup)
    BC.Border(popup, 340, 160, 18)
    popup.item = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    popup.item:SetPoint("TOP", 0, -20)
    popup.item:SetWidth(310)
    popup.info = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    popup.info:SetPoint("TOP", 0, -58)
    popup.amount = BC.Input(popup, 80)
    popup.amount:SetPoint("TOP", 0, -84)
    popup.amount:SetNumeric(true)
    local ok = BC.Button(popup, "Licit", 130, function() BC.Bid(popup.amount:GetText()) end)
    ok:SetPoint("BOTTOMLEFT", 24, 16)
    local no = BC.Button(popup, "Passz", 130, function() popup:Hide() end)
    no:SetPoint("BOTTOMRIGHT", -24, 16)
  end
  popup.item:SetText(item)
  popup.info:SetText("Egyenleged: " .. balance(BC.UnitFullName("player")) .. " DKP | minimum: " .. min .. " | " .. duration .. " mp")
  popup.amount:SetText("")
  popup:Show()
  C_Timer.After(duration, function() if seen and seen.id == id then popup:Hide() end end)
end

function BC.StartAuction(item, duration)
  if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
  if auction then waiting[#waiting + 1] = item; BC.Print("Sorba állítva: " .. item) return end
  duration = math.max(10, math.min(duration or BC.db.cfg.sec or 30, 120))
  local min = math.max(1, BC.db.cfg.minbid or 1)
  local id = tostring(GetServerTime()) .. math.random(999)
  auction = { id = id, item = item, bids = {}, min = min }
  BC.Push("S^" .. id .. "^" .. duration .. "^" .. min .. "^" .. item, true)
  say("Aukció: " .. item .. " – " .. duration .. " mp. Licit az addonban, vagy whisper: !bid 50")
  show(id, item, duration, min)
  C_Timer.After(duration + 3, function() finish(id) end)
end

function BC.StopAuction()
  wipe(waiting)
  if not auction then return end
  BC.Push("X^" .. auction.id, true)
  say("Aukció leállítva: " .. auction.item)
  auction = nil
  if popup then popup:Hide() end
end

function BC.AuctionRecord(record, sender)
  local kind = record:sub(1, 1)
  if kind == "S" then
    local id, duration, min, item = record:match("^S%^(%d+)%^(%d+)%^(%d+)%^(.+)$")
    if id and BC.IsManager(sender) then show(id, item, tonumber(duration), tonumber(min)) end
  elseif kind == "B" then
    local id, amount = record:match("^B%^(%d+)%^(%d+)$")
    if id then takeBid(id, sender, amount) end
  elseif kind == "X" then
    if seen and record == "X^" .. seen.id and BC.IsManager(sender) and popup then popup:Hide() end
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_WHISPER")
f:RegisterEvent("CHAT_MSG_RAID")
f:RegisterEvent("CHAT_MSG_RAID_LEADER")
f:SetScript("OnEvent", function(_, event, text, sender)
  if not auction or not event:find("^CHAT_MSG") or event == "CHAT_MSG_ADDON" or event == "CHAT_MSG_SYSTEM" then return end
  if secret(text) or secret(sender) then return end
  local amount = text:match("^!bid%s+(%d+)%s*$")
  if amount then takeBid(auction.id, BC.Name(sender), amount) end
end)

StaticPopupDialogs.BC_WIN = {
  text = "%s nyerte %s DKP-ért. Levonom?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, d) local item = tostring(d.item)
    local id, name = item:match("item:(%d+)"), item:match("%[(.-)%]") or item
    local q = item:match("cnIQ(%d)") or ({ ["1eff00"] = 2, ["0070dd"] = 3, a335ee = 4, ff8000 = 5 })[item:match("|cff(%x%x%x%x%x%x)") or ""] or 4
    BC.Add(d.name, -d.amount, id and ("loot:" .. id .. ":" .. q .. ":" .. name) or ("loot: " .. name))
  end,
}

-- boss után a lootablak megnyitásakor az epic tárgyak aukciója magától indul
local looted = {}
local lf = CreateFrame("Frame")
lf:RegisterEvent("LOOT_OPENED")
lf:SetScript("OnEvent", function(_, event)
  if event ~= "LOOT_OPENED" or not BC.lastKill or GetTime() - BC.lastKill > 300 then return end
  if not (IsInGroup() and UnitIsGroupLeader("player") and BC.IsManager() and BC.DKPEnabled(BC.lastBoss)) then return end
  for slot = 1, (GetNumLootItems() or 0) do
    local _, _, _, _, quality = GetLootSlotInfo(slot)
    local link = GetLootSlotLink(slot)
    local key = link and ((GetLootSourceInfo and GetLootSourceInfo(slot) or "") .. slot .. link)
    if key and quality and quality >= 4 and not looted[key] then
      looted[key] = true
      BC.StartAuction(link)
    end
  end
end)
