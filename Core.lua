local addonName, BC = ...

local function secret(v) return issecretvalue and issecretvalue(v) end

-- Foreverben nincs realm, a nevek "Keresztnév Vezetéknév" alakúak
function BC.Name(n)
  return (n:gsub("%-$", ""):gsub("%-", " "))
end

local ownName
local function rosterName()
  if ownName or not UnitGUID then return ownName end
  local guid = UnitGUID("player")
  for i = 1, (GetNumGuildMembers() or 0) do
    local name = GetGuildRosterInfo(i)
    if name and select(17, GetGuildRosterInfo(i)) == guid then
      ownName = BC.Name(name)
      break
    end
  end
  return ownName
end

function BC.UnitFullName(unit)
  if unit == "player" and rosterName() then return ownName end
  local first, last = UnitName(unit)
  if not first then return end
  if last and last ~= "" and last ~= (GetRealmName and GetRealmName()) then
    first = first .. " " .. last
  end
  return BC.Name(first)
end

function BC.Print(msg)
  print("|cffd4af37Broken Crowns:|r " .. msg)
end

local GUILD_NAME = "Broken Crowns"

function BC.IsMember()
  return GetGuildInfo("player") == GUILD_NAME
end

local function send(text)
  local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  fn(text, "GUILD")
end

local joinPattern
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
f:RegisterEvent("CHAT_MSG_SYSTEM")
f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == addonName then
    BrokenCrownsDB = BrokenCrownsDB or {}
    local db = BrokenCrownsDB
    db.alts = db.alts or {}
    db.welcomeText = db.welcomeText or "Üdv a Broken Crownsban, %s!"
    if db.welcome == nil then db.welcome = false end
    BC.db = db
  elseif event == "PLAYER_LOGIN" then
    local p = ERR_GUILD_JOIN_S:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)")
    joinPattern = "^" .. p .. "$"
  elseif event == "GUILD_ROSTER_UPDATE" then
    if BC.Refresh then BC.Refresh() end
  elseif event == "CHAT_MSG_SYSTEM" then
    if not (BC.db and BC.db.welcome and joinPattern and BC.IsMember()) or secret(arg1) then return end
    local name = arg1:match(joinPattern)
    if name and BC.Name(name) ~= BC.UnitFullName("player") then
      C_Timer.After(3, function()
        send((BC.db.welcomeText:gsub("%%s", function() return name end)))
      end)
    end
  end
end)

SLASH_BROKENCROWNS1 = "/bc"
SlashCmdList.BROKENCROWNS = function(input)
  if not BC.IsMember() then
    BC.Print("Ez az addon csak a " .. GUILD_NAME .. " guild tagjainak müködik.")
    return
  end
  local cmd, rest = input:match("^(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  if cmd == "" then
    BC.Toggle()
  elseif cmd == "welcome" then
    if rest == "on" or rest == "off" then
      BC.db.welcome = rest == "on"
    elseif rest ~= "" then
      BC.db.welcomeText = rest
    end
    BC.Print("Üdvözlés: " .. (BC.db.welcome and "BE" or "KI") .. " | " .. BC.db.welcomeText)
  elseif cmd == "dkp" then
    BC.ToggleDKP()
  elseif cmd == "news" then
    BC.ShowNews()
  elseif cmd == "loot" then
    if rest == "stop" then
      BC.StopAuction()
    else
      local item, sec = rest:match("^(.-)%s+(%d+)$")
      item = item or rest
      if item == "" then BC.Print("Használat: /bc loot [item] 30") else BC.StartAuction(item, tonumber(sec)) end
    end
  elseif cmd == "config" then
    BC.Toggle(4)
  elseif cmd == "bench" and rest ~= "" then
    if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
    BC.db.bench[rest] = not BC.db.bench[rest] or nil
    BC.Log("kispad " .. (BC.db.bench[rest] and "+ " or "- ") .. rest)
    BC.Print(rest .. (BC.db.bench[rest] and " a benchen" or " levéve a benchröl"))
    BC.RefreshDKP()
  elseif cmd == "decay" and tonumber(rest) and tonumber(rest) > 0 and tonumber(rest) <= 100 then
    if BC.IsManager() then StaticPopup_Show("BC_DECAY", rest, nil, tonumber(rest)) end
  elseif cmd == "alt" then
    local alt, main = rest:match("^%s*(.-)%s*,%s*(.-)%s*$")
    if alt and alt ~= "" and main ~= "" and alt ~= main then
      BC.SetMain(alt, main)
    else
      BC.Print("Használat: /bc alt Alt Teljes Neve, Main Teljes Neve")
    end
  elseif cmd == "unalt" and rest ~= "" then
    BC.SetMain(rest, nil)
  else
    BC.Print("/bc | /bc dkp | /bc news | /bc config | /bc loot [item] 30 | /bc bench Név | /bc decay 10 | /bc welcome on/off/<szöveg, %s = név> | /bc alt Alt, Main | /bc unalt Alt")
  end
end
