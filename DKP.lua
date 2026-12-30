local _, BC = ...

local PREFIX = "BrokenCrowns"
local queue, ranks, counter, lastRequest = {}, {}, 0, 0
local rankNames, fullLeft = {}, 0
local slow, tokens = {}, 8
local FAST = { E = true, A = true, V = true, P = true, H = true, O = true, Y = true, S = true, B = true, U = true, X = true, R = true }

local function secret(v) return issecretvalue and issecretvalue(v) end
local function short(n) return BC.Name(n) end
local function clean(s, max) return (tostring(s or ""):gsub("[%^~|\n]", " ")):sub(1, max or 60) end
local function me() return BC.UnitFullName("player") end

function BC.UpdateRanks()
  wipe(ranks)
  for i = 1, (GetNumGuildMembers() or 0) do
    local name, rankName, rankIndex = GetGuildRosterInfo(i)
    if name then
      ranks[short(name)] = rankIndex
      rankNames[short(name)] = rankName
    end
  end
end

-- warn: guild master, 1. rang, vagy "officer"/"vezet" nevü rang
function BC.IsWarner(name)
  local rankName, r
  if not name or name == me() then
    local _, own, index = GetGuildInfo("player")
    rankName, r = own, index
  else
    rankName, r = rankNames[name], ranks[name]
  end
  if not BC.IsMember() or not r then return false end
  local low = (rankName or ""):lower()
  return r <= 1 or low:find("officer") ~= nil or low:find("vezet") ~= nil
end

-- ha az üzenetben csak keresztnév jön, a listából egészítjük ki
local function resolve(name)
  if ranks[name] then return name end
  local found
  for full in pairs(ranks) do
    if full:sub(1, #name + 1) == name .. " " then
      if found then return name end
      found = full
    end
  end
  return found or name
end

function BC.IsManager(name)
  local r
  if not name or name == me() then
    -- a saját rangot közvetlenül a játéktól kérjük, nem név alapján
    local _, _, own = GetGuildInfo("player")
    r = own
  else
    r = ranks[name]
  end
  local p = BC.db.perm
  return BC.IsMember() and r ~= nil and (r == 0 or p.ranks[r] or p.names[name or me()]) == true or (BC.IsMember() and r == 0)
end

function BC.RankOf(name) return ranks[name] end

function BC.IsGuildie(name) return ranks[name] ~= nil end

-- a tétel azonosítója a szerzö nevével kezdödik
function BC.Author(e) return e.id:match("^([^%-]+)%-") or "?" end

-- pontot nem érintö változás (beállítás, jog, kispad) a logban
function BC.Log(text)
  local me = BC.UnitFullName("player")
  BC.Add(me, 0, text)
end

function BC.MainOf(name) return BC.db.alts[name] or name end

function BC.Balances()
  local t = {}
  for _, e in pairs(BC.db.ledger) do
    local m = BC.MainOf(e.player)
    t[m] = (t[m] or 0) + e.amount
  end
  return t
end

local function refresh()
  if BC.RefreshHeader then BC.RefreshHeader() end
  if BC.Refresh then BC.Refresh() end
  if BC.RefreshDKP then BC.RefreshDKP() end
end

local function encode(e)
  return table.concat({ "E", e.id, e.time, e.player, e.amount, e.reason }, "^")
end

local function push(record, urgent)
  if urgent then table.insert(queue, 1, record)
  elseif FAST[record:sub(1, 1)] then queue[#queue + 1] = record
  else slow[#slow + 1] = record end
end
BC.Push = push

-- raid szintü kiosztás: a kispad a beállított százalékot kapja
function BC.AwardRaid(amount, reason)
  if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
  if not BC.DKPEnabled() then BC.Print("Ebben az instában a DKP ki van kapcsolva.") return end
  local inRaid, benched = BC.RaidNames()
  for _, n in ipairs(inRaid) do BC.Add(n, amount, reason) end
  local share = math.floor(amount * BC.db.cfg.bench / 100)
  if share > 0 then
    for _, n in ipairs(benched) do BC.Add(n, share, reason .. " (kispad)") end
  end
  BC.Print(reason .. ": " .. #inRaid .. " raider +" .. amount .. ", " .. #benched .. " kispados +" .. share)
end

function BC.Add(player, amount, reason)
  if not BC.IsManager() then BC.Print("Ehhez officer rang kell.") return end
  counter = counter + 1
  local now = GetServerTime()
  local e = { id = me() .. "-" .. now .. "-" .. counter .. "-" .. math.random(999),
    time = now, player = player, amount = amount, reason = clean(reason, 60) }
  BC.db.ledger[e.id] = e
  push(encode(e))
  refresh()
  return e
end

function BC.ShareAlt(alt)
  local d = BC.db
  d.altTime[alt] = GetServerTime()
  push(table.concat({ "A", d.altTime[alt], alt, d.alts[alt] or "" }, "^"))
end

function BC.RaidNames()
  local seen, inRaid, benched = {}, {}, {}
  local function add(list, n)
    local m = BC.MainOf(n)
    if ranks[n] and not seen[m] then seen[m] = true; list[#list + 1] = m end
  end
  for i = 1, (IsInRaid() and GetNumGroupMembers() or 0) do
    local n = BC.UnitFullName("raid" .. i)
    if n and not ranks[n] then
      local alt = GetRaidRosterInfo(i)
      if alt then n = short(alt) end
    end
    if n then add(inRaid, n) end
  end
  if not IsInRaid() and IsInGroup() then
    for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
      local n = BC.UnitFullName(unit)
      if n then add(inRaid, n) end
    end
  end
  if #inRaid > 0 then
    for n in pairs(BC.db.bench) do add(benched, n) end
  end
  return inRaid, benched
end

function BC.AwardList(names, amount, reason)
  if not BC.IsManager() then BC.Print("Ehhez officer rang kell.") return end
  for _, n in ipairs(names) do BC.Add(n, amount, reason) end
  BC.Print(amount .. " DKP, " .. #names .. " játékos (" .. reason .. ")")
end

function BC.Undo(id)
  local e = BC.db.ledger[id]
  if not e or e.amount == 0 or not BC.IsManager() then return end
  for _, o in pairs(BC.db.ledger) do
    if o.reason == "undo " .. id then BC.Print("Ez már vissza van vonva.") return end
  end
  BC.Add(e.player, -e.amount, "undo " .. id)
end

function BC.Decay(pct)
  if not BC.IsManager() then return end
  for name, bal in pairs(BC.Balances()) do
    local cut = math.floor(bal * pct / 100)
    if cut > 0 then BC.Add(name, -cut, "decay " .. pct .. "%") end
  end
end

local function receive(text, sender)
  for record in text:gmatch("[^~]+") do
    local kind = record:sub(1, 1)
    if kind == "E" then
      local id, time, player, amount, reason = record:match("^E%^([^%^]+)%^(%d+)%^([^%^]+)%^(%-?%d+)%^(.*)$")
      if id and not BC.db.ledger[id] then
        BC.db.ledger[id] = { id = id, time = tonumber(time), player = player,
          amount = tonumber(amount), reason = reason }
      end
    elseif kind == "V" then
      BC.ReceiveValues(record)
    elseif kind == "P" then
      BC.ReceivePerm(record, ranks[sender])
    elseif kind == "A" then
      local time, alt, main = record:match("^A%^(%d+)%^([^%^]+)%^(.*)$")
      if time and tonumber(time) >= (BC.db.altTime[alt] or 0) then
        BC.db.altTime[alt] = tonumber(time)
        BC.db.alts[alt] = main ~= "" and main or nil
      end
    end
  end
  refresh()
end

local function sendAll()
  if fullLeft > 0 or not BC.IsManager() then return end
  push(BC.EncodePerm())
  push(BC.EncodeValues())
  for alt, main in pairs(BC.db.alts) do
    push(table.concat({ "A", BC.db.altTime[alt] or 0, alt, main }, "^"))
  end
  for alt, t in pairs(BC.db.altTime) do
    if not BC.db.alts[alt] then push(table.concat({ "A", t, alt, "" }, "^")) end
  end
  for _, e in pairs(BC.db.ledger) do push(encode(e)) end
  fullLeft = #queue
end

-- másodpercenként egy üzenet, több rekorddal; ha a játék blokkolja, késöbb újra próbálja
local function sendOne()
  local q = #queue > 0 and queue or slow
  if #q == 0 then return end
  local msg, n = q[1], 1
  while q[n + 1] and #msg + #q[n + 1] + 1 <= 250 do
    n = n + 1
    msg = msg .. "~" .. q[n]
  end
  local r = C_ChatInfo.SendAddonMessage(PREFIX, msg, "GUILD")
  if not (r == nil or r == true or r == 0) then return end
  for _ = 1, n do table.remove(q, 1) end
  if q == queue then fullLeft = math.max(0, fullLeft - n) end
  return true
end

-- a játék kb. 10 üzenetet enged egyszerre, utána másodpercenként egyet
local function flush()
  tokens = math.min(8, tokens + 0.25)
  if not BC.IsMember() then return end
  while tokens >= 1 and (#queue > 0 or #slow > 0) do
    if not sendOne() then tokens = 0 return end
    tokens = tokens - 1
  end
end

-- fix azonosítójú tétel (heti decay)
function BC.AddRaw(id, player, amount, reason)
  local e = { id = id, time = GetServerTime(), player = player, amount = amount, reason = reason }
  BC.db.ledger[id] = e
  push(encode(e))
  refresh()
end

function BC.RequestSync(force)
  if GetTime() - lastRequest < (force and 3 or 10) then return end
  lastRequest = GetTime()
  push("H")
end

local f = CreateFrame("Frame")
for _, ev in ipairs({ "PLAYER_LOGIN", "GUILD_ROSTER_UPDATE", "CHAT_MSG_ADDON", "CHAT_MSG_WHISPER", "ENCOUNTER_END" }) do
  f:RegisterEvent(ev)
end
f:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if event == "PLAYER_LOGIN" then
    local d = BC.db
    d.ledger, d.altTime, d.bench = d.ledger or {}, d.altTime or {}, d.bench or {}
    BC.InitConfig()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    C_Timer.NewTicker(0.25, flush)
    C_Timer.After(3, BC.RequestSync)
  elseif not (BC.db and BC.db.ledger) then
    return
  elseif event == "GUILD_ROSTER_UPDATE" then
    BC.UpdateRanks()
    refresh()
  elseif event == "CHAT_MSG_ADDON" then
    local prefix, text, channel, sender = a1, a2, a3, a4
    if secret(text) or secret(sender) or prefix ~= PREFIX or channel ~= "GUILD" then return end
    sender = resolve(short(sender))
    if sender == me() or not BC.IsMember() then return end
    for record in text:gmatch("[^~]+") do
      if record == "H" then
        C_Timer.After(math.random(5, 20) / 10, sendAll)
        BC.SocialRecord(record, sender)
        BC.ExtraRecord(record, sender)
        BC.InstanceRecord(record, sender)
      else
        BC.ExtraRecord(record, sender)
        BC.InstanceRecord(record, sender)
        BC.SocialRecord(record, sender)
        BC.AuctionRecord(record, sender)
      end
    end
    if BC.IsManager(sender) then
      receive(text, sender)
    end
  elseif event == "CHAT_MSG_WHISPER" then
    if secret(a1) or secret(a2) or a1:lower() ~= "!dkp" or not BC.IsManager() then return end
    local name = short(a2)
    if ranks[name] then
      local fn = C_ChatInfo.SendChatMessage or SendChatMessage
      fn("DKP egyenleged: " .. (BC.Balances()[BC.MainOf(name)] or 0), "WHISPER", nil, a2)
    end
  elseif event == "ENCOUNTER_END" then
    local boss, success = a2, a5
    if secret(boss) or secret(success) or success ~= 1 then return end
    BC.lastKill, BC.lastBoss = GetTime(), boss
    if IsInRaid() and UnitIsGroupLeader("player") and BC.IsManager() and BC.DKPEnabled(boss) then
      C_Timer.After(3, function() BC.ShowBoss(boss) end)
    end
  end
end)

StaticPopupDialogs.BC_UNDO = {
  text = "Visszavonod ezt a tételt?\n%s",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, id) BC.Undo(id) end,
}
StaticPopupDialogs.BC_DECAY = {
  text = "%s%% decay minden pozitív egyenlegre?",
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, pct) BC.Decay(pct) end,
}
