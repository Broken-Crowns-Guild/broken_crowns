local _, BC = ...

local auction          -- amit én vezetek
local view             -- amire licitálni lehet
local popup
local waiting = {}

local function secret(v) return issecretvalue and issecretvalue(v) end
local function me() return BC.UnitFullName("player") end
local function balance(name) return BC.Balances()[BC.MainOf(name)] or 0 end

local function say(text)
  if not IsInRaid() then return end
  local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  fn(text, "RAID")
end

-- DKP csak a raiden belül: aki nincs a raidben, nem kap ablakot és nem licitálhat
function BC.InMyRaid(name)
  if not IsInRaid() then return false end
  if name == me() then return true end
  for i = 1, 40 do
    local full = BC.UnitFullName("raid" .. i)
    local roster = GetRaidRosterInfo(i)
    if full == name or (roster and BC.Name(roster) == name) then return true end
  end
  return false
end

local function itemInfo(item)
  local id = tonumber(item:match("item:(%d+)"))
  local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  return id, id and getIcon and getIcon(id)
end

-- a következö érvényes licit az adott speccel
local function nextBid(spec)
  if view.spec == spec and view.high > 0 then return view.high + 1 end
  return view.min
end

local function draw()
  if not popup or not view then return end
  local bal = balance(me())
  popup.info:SetText("Nyílt licit  ·  min. " .. view.min .. "  ·  " .. view.starter)
  if view.high > 0 then
    popup.high:SetText(view.high .. " DKP" .. (view.spec == 2 and " (off)" or ""))
    popup.leader:SetText(view.leader)
  else
    popup.high:SetText("Még nincs licit")
    popup.leader:SetText("Minimum licit " .. view.min .. " DKP")
  end
  popup.have:SetText("egyenleged: " .. bal .. " DKP")
  popup.value = math.max(popup.value or 0, nextBid(popup.spec))
  popup.quick:SetText("Licit " .. popup.value)
  popup.main:SetAlpha(popup.spec == 1 and 1 or 0.5)
  popup.off:SetAlpha(popup.spec == 2 and 1 or 0.5)
  popup.left:SetText(popup.value <= bal and ("Ha " .. popup.value .. " DKP-val nyersz, " .. (bal - popup.value) .. " DKP marad.")
    or "Ehhez nincs elég DKP-d.")
end

local function takeBid(id, name, amount, spec)
  amount, spec = tonumber(amount), tonumber(spec) or 1
  if not auction or auction.id ~= id or not amount or (spec ~= 1 and spec ~= 2) then return end
  if not BC.IsGuildie(name) or not BC.InMyRaid(name) then return end
  if amount ~= math.floor(amount) or amount < auction.min or amount > balance(name) then return end
  -- main spec mindig megelözi az off specet
  if auction.spec == 1 and spec == 2 then return end
  if auction.spec == spec and amount <= auction.high then return end
  auction.high, auction.spec, auction.leader = amount, spec, BC.MainOf(name)
  auction.bidder = name
  say(name .. " licitál: " .. amount .. " DKP" .. (spec == 2 and " (off spec)" or ""))
  -- az utolsó másodpercekben érkezö licit kitolja az idöt
  local o = BC.db.opt
  local rest = auction.ends - GetTime()
  if o.snipe > 0 and rest <= o.snipe then
    rest = rest + o.extend
    auction.ends = GetTime() + rest
  end
  local left = math.ceil(rest)
  BC.Push(table.concat({ "U", id, amount, spec, left, auction.leader }, "^"), true)
  if view and view.id == id then
    view.high, view.spec, view.leader, view.ends = amount, spec, auction.leader, auction.ends
    view.total = math.max(view.total, left)
    draw()
  end
end

function BC.Bid(amount, spec)
  amount = tonumber(amount)
  if not view or not amount then return end
  if amount > balance(me()) then BC.Print("Nincs ennyi DKP-d.") return end
  if auction and auction.id == view.id then
    takeBid(view.id, me(), amount, spec)
  else
    BC.Push(table.concat({ "B", view.id, math.floor(amount), spec }, "^"), true)
    BC.Print("Licit elküldve: " .. math.floor(amount))
  end
end

local function build()
  popup = CreateFrame("Frame", "BrokenCrownsLootFrame", UIParent, "BackdropTemplate")
  popup:SetSize(360, 340)
  popup:SetPoint("CENTER", 300, 40)
  popup:SetFrameStrata("DIALOG")
  popup:SetMovable(true)
  popup:EnableMouse(true)
  popup:RegisterForDrag("LeftButton")
  popup:SetScript("OnDragStart", popup.StartMoving)
  popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
  BC.Skin(popup)
  BC.Border(popup, 360, 340, 14)

  local item = CreateFrame("Button", nil, popup)
  item:SetSize(300, 48)
  item:SetPoint("TOPLEFT", 16, -16)
  popup.icon = item:CreateTexture(nil, "ARTWORK")
  popup.icon:SetSize(48, 48)
  popup.icon:SetPoint("LEFT")
  popup.name = BC.Text(item, "GameFontNormalLarge", "TOPLEFT", 58, -6, 242)
  popup.info = BC.Text(item, "GameFontDisableSmall", "TOPLEFT", 58, -30, 242)
  item:SetScript("OnEnter", function(self)
    if not view then return end
    local link = view.item:match("|H(item:[^|]+)|h") or view.item:match("item:%d+")
    if not link then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetHyperlink(link)
    GameTooltip:Show()
  end)
  item:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local x = BC.Button(popup, "X", 24, function() popup:Hide() end)
  x:SetPoint("TOPRIGHT", -12, -12)

  local bar = CreateFrame("StatusBar", nil, popup)
  bar:SetSize(280, 9)
  bar:SetPoint("TOPLEFT", 16, -76)
  bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  bar:SetStatusBarColor(0.9, 0.7, 0.25)
  local back = bar:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0, 0, 0, 0.6)
  popup.bar = bar
  popup.time = BC.Text(popup, "GameFontHighlight", "TOPRIGHT", -16, -73)

  local box = CreateFrame("Frame", nil, popup, "BackdropTemplate")
  box:SetSize(328, 52)
  box:SetPoint("TOP", 0, -94)
  BC.Skin(box)
  popup.high = BC.Text(box, "GameFontNormalLarge", "TOPLEFT", 12, -8)
  popup.leader = BC.Text(box, "GameFontDisableSmall", "BOTTOMLEFT", 12, 8)
  popup.have = BC.Text(box, "GameFontHighlightSmall", "TOPRIGHT", -12, -10)

  local function button(text, width, bx, y, fn, height)
    local b = BC.Button(popup, text, width, fn)
    b:SetPoint("TOPLEFT", bx, y)
    if height then b:SetHeight(height) end
    return b
  end
  popup.main = button("Main spec", 162, 16, -154, function() popup.spec = 1; popup.value = 0; draw() end)
  popup.off = button("Off spec", 162, 182, -154, function() popup.spec = 2; popup.value = 0; draw() end)
  button("-", 46, 16, -184, function() popup.value = math.max(nextBid(popup.spec), popup.value - 1); draw() end, 38)
  popup.quick = button("Licit", 224, 68, -184, function() BC.Bid(popup.value, popup.spec) end, 38)
  button("+", 46, 298, -184, function() popup.value = popup.value + 1; draw() end, 38)
  popup.amount = BC.Input(popup, 160)
  popup.amount:SetPoint("TOPLEFT", 16, -230)
  popup.amount:SetHeight(28)
  popup.amount:SetNumeric(true)
  button("Licit ezzel", 160, 184, -230, function()
    BC.Bid(popup.amount:GetText(), popup.spec)
    popup.amount:SetText("")
  end, 28)
  button("ALL IN", 100, 16, -270, function() BC.Bid(balance(me()), popup.spec) end)
  button("Passz", 100, 244, -270, function() popup:Hide() end)
  popup.left = BC.Text(popup, "GameFontDisableSmall", "BOTTOMLEFT", 18, 18)

  popup:SetScript("OnUpdate", function()
    if not view then return end
    local rest = math.max(0, view.ends - GetTime())
    popup.bar:SetMinMaxValues(0, view.total)
    popup.bar:SetValue(rest)
    popup.time:SetText(math.ceil(rest) .. " mp")
    if rest <= 0 then popup:Hide() end
  end)
end

local function show(id, item, duration, min, starter)
  if not popup then build() end
  view = { id = id, item = item, min = min, starter = starter, high = 0, spec = 0, leader = "",
    total = duration, ends = GetTime() + duration }
  local _, icon = itemInfo(item)
  popup.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  popup.name:SetText(item)
  popup.spec, popup.value = 1, 0
  popup.amount:SetText("")
  draw()
  popup:Show()
end

local function finish(id)
  if not auction or auction.id ~= id then return end
  if GetTime() < auction.ends then
    C_Timer.After(auction.ends - GetTime() + 0.5, function() finish(id) end)
    return
  end
  local a = auction
  auction = nil
  BC.Push("X^" .. id, true)
  if popup and view and view.id == id then popup:Hide() end
  if a.high == 0 then
    say("Nincs licit: " .. a.item)
  else
    say(a.leader .. " nyerte: " .. a.item .. " (" .. a.high .. " DKP" .. (a.spec == 2 and ", off spec" or "") .. ")")
    if BC.GiveItem then BC.GiveItem(a.bidder or a.leader, a.item) end
    StaticPopup_Show("BC_WIN", a.leader, a.high, { name = a.leader, amount = a.high, item = a.item })
  end
  if waiting[1] then C_Timer.After(3, function() BC.StartAuction(table.remove(waiting, 1)) end) end
end

function BC.StartAuction(item, duration)
  if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
  if not IsInRaid() then BC.Print("Aukciót csak raidben lehet indítani.") return end
  if auction then waiting[#waiting + 1] = item; BC.Print("Sorba állítva: " .. item) return end
  duration = math.max(10, math.min(duration or BC.db.cfg.sec or 30, 120))
  local min = math.max(1, BC.db.cfg.minbid or 1)
  local id = tostring(GetServerTime()) .. math.random(999)
  auction = { id = id, item = item, min = min, high = 0, spec = 0, ends = GetTime() + duration }
  BC.Push("S^" .. id .. "^" .. duration .. "^" .. min .. "^" .. item, true)
  say("Aukció: " .. item .. " – " .. duration .. " mp. Licit az addonban, vagy whisper: !bid 50")
  show(id, item, duration, min, me())
  C_Timer.After(duration + 1, function() finish(id) end)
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
    if id and BC.IsManager(sender) and BC.InMyRaid(sender) then show(id, item, tonumber(duration), tonumber(min), sender) end
  elseif kind == "B" then
    local id, amount, spec = record:match("^B%^(%d+)%^(%d+)%^([12])$")
    if id then takeBid(id, sender, amount, spec) end
  elseif kind == "U" then
    local id, high, spec, left, leader = record:match("^U%^(%d+)%^(%d+)%^([12])%^(%d+)%^(.+)$")
    if id and view and view.id == id and sender == view.starter then
      view.high, view.spec, view.leader = tonumber(high), tonumber(spec), leader
      view.ends = GetTime() + tonumber(left)
      view.total = math.max(view.total, tonumber(left))
      draw()
    end
  elseif kind == "X" then
    if view and record == "X^" .. view.id and sender == view.starter and popup then popup:Hide() end
  end
end

-- addon nélkül: !bid 50 (main) vagy !bid 50 off
local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_WHISPER")
f:RegisterEvent("CHAT_MSG_RAID")
f:RegisterEvent("CHAT_MSG_RAID_LEADER")
f:SetScript("OnEvent", function(_, event, text, sender)
  if not auction or (event ~= "CHAT_MSG_WHISPER" and event ~= "CHAT_MSG_RAID" and event ~= "CHAT_MSG_RAID_LEADER") then return end
  if secret(text) or secret(sender) then return end
  local amount, rest = text:match("^!bid%s+(%d+)%s*(%a*)%s*$")
  if amount then takeBid(auction.id, BC.Name(sender), amount, rest:lower() == "off" and 2 or 1) end
end)

StaticPopupDialogs.BC_WIN = {
  text = "%s nyerte %s DKP-ért. Levonom?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, d)
    local item = tostring(d.item)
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
  if not (IsInRaid() and UnitIsGroupLeader("player") and BC.IsManager() and BC.DKPEnabled(BC.lastBoss)) then return end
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
