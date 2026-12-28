local _, BC = ...

local ROLES = { TANK = "Tank", HEAL = "Healer", MELEE = "Melee", RANGED = "Ranged", DPS = "Melee", NO = "Nem jön" }

local function me() return BC.UnitFullName("player") end
local function clean(s, max) return (tostring(s or ""):gsub("[%^~|\n]", " ")):sub(1, max) end
local function db()
  local d = BC.db
  d.events, d.signups, d.profs = d.events or {}, d.signups or {}, d.profs or {}
  return d
end
local function refresh()
  if BC.RefreshRaid then BC.RefreshRaid() end
  if BC.RefreshProfs then BC.RefreshProfs() end
end

local function encEvent(id, e) return table.concat({ "N", e.time, id, e.deleted and 1 or 0, e.title, e.when }, "^") end
local function encSign(eid, name, s) return table.concat({ "G", s.time, eid, name, s.role }, "^") end
local function encProf(name, p) return table.concat({ "F", p.time, name, p.list }, "^") end

local function readProfs()
  local out, slots = {}, {}
  if GetProfessions then slots = { GetProfessions() } end
  for i = 1, 5 do
    if slots[i] then
      local name, _, skill = GetProfessionInfo(slots[i])
      if name then out[#out + 1] = clean(name, 30) .. " " .. (skill or 0) end
    end
  end
  if #out == 0 and GetNumSkillLines then
    local wanted = false
    for i = 1, GetNumSkillLines() do
      local name, header, _, skill = GetSkillLineInfo(i)
      if header then
        wanted = name == TRADE_SKILLS or name == SECONDARY_SKILLS or (name or ""):find("Profession") ~= nil
      elseif wanted then
        out[#out + 1] = clean(name, 30) .. " " .. (skill or 0)
      end
    end
  end
  return table.concat(out, ", ")
end

local function shareProfs()
  local p = { time = GetServerTime(), list = readProfs() }
  if p.list == "" then return end
  db().profs[me()] = p
  BC.Push(encProf(me(), p))
  refresh()
end

-- szinkron kérésre: mindenki a sajátját küldi, az officer mindent
local function answer()
  local d, all = db(), BC.CanRaid()
  shareProfs()
  if all then
    for id, e in pairs(d.events) do BC.Push(encEvent(id, e)) end
    for name, p in pairs(d.profs) do if name ~= me() then BC.Push(encProf(name, p)) end end
  end
  for eid, list in pairs(d.signups) do
    for name, s in pairs(list) do
      if all or name == me() then BC.Push(encSign(eid, name, s)) end
    end
  end
end

function BC.SocialRecord(record, sender)
  local d = db()
  if record == "H" then
    C_Timer.After(math.random(3, 12), answer)
    return
  end
  local kind = record:sub(1, 1)
  if kind == "N" then
    local t, id, del, title, when = record:match("^N%^(%d+)%^(%d+)%^([01])%^([^%^]*)%^([^%^]*)$")
    t = tonumber(t)
    if t and BC.CanRaid(sender) and t > (d.events[id] and d.events[id].time or 0) then
      d.events[id] = { time = t, deleted = del == "1", title = title, when = when }
    end
  elseif kind == "G" then
    local t, eid, name, role = record:match("^G%^(%d+)%^(%d+)%^([^%^]+)%^(%u+)$")
    t = tonumber(t)
    if t and ROLES[role] and (name == sender or BC.IsManager(sender)) then
      d.signups[eid] = d.signups[eid] or {}
      if t >= (d.signups[eid][name] and d.signups[eid][name].time or 0) then
        d.signups[eid][name] = { time = t, role = role }
      end
    end
  elseif kind == "F" then
    local t, name, list = record:match("^F%^(%d+)%^([^%^]+)%^(.*)$")
    t = tonumber(t)
    if t and (name == sender or BC.IsManager(sender)) and t >= (d.profs[name] and d.profs[name].time or 0) then
      d.profs[name] = { time = t, list = list }
    end
  else
    return
  end
  refresh()
end

function BC.CreateEvent(title, when)
  if not BC.CanRaid() then BC.Print("Ehhez Raid jog kell.") return end
  title, when = clean(title, 40), clean(when, 30)
  if title == "" or when == "" then BC.Print("Add meg a nevet és az idöpontot.") return end
  local id = tostring(GetServerTime()) .. math.random(999)
  db().events[id] = { time = GetServerTime(), title = title, when = when }
  BC.Push(encEvent(id, db().events[id]))
  refresh()
  return id
end

function BC.DeleteEvent(id)
  local e = db().events[id]
  if not e or not BC.CanRaid() then return end
  e.deleted, e.time = true, GetServerTime() + 1
  BC.Push(encEvent(id, e))
  refresh()
end

function BC.SignUp(eid, role)
  if not eid then BC.Print("Elöbb válassz eseményt.") return end
  local d = db()
  d.signups[eid] = d.signups[eid] or {}
  d.signups[eid][me()] = { time = GetServerTime(), role = role }
  BC.Push(encSign(eid, me(), d.signups[eid][me()]))
  refresh()
end

BC.ShareProfs = shareProfs

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("SKILL_LINES_CHANGED")
local lastList
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    C_Timer.After(20, function() if BC.IsMember() then lastList = readProfs(); shareProfs() end end)
  elseif event == "SKILL_LINES_CHANGED" and lastList and BC.IsMember() then
    local now = readProfs()
    if now ~= lastList then lastList = now; shareProfs() end
  end
end)
