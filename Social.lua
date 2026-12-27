local _, BC = ...

local ROLES = { TANK = "Tank", HEAL = "Healer", DPS = "DPS", NO = "Nem jön" }
local ORDER = { "TANK", "HEAL", "DPS", "NO" }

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
  local d, all = db(), BC.IsManager()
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
    if t and BC.IsManager(sender) and t > (d.events[id] and d.events[id].time or 0) then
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
  if not BC.IsManager() then BC.Print("Eseményt csak DKP joggal lehet létrehozni.") return end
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
  if not e or not BC.IsManager() then return end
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

-- Raid fül
function BC.BuildRaid(p)
  local rows, list, selected, offset = {}, {}, nil, 0
  local detail, titleBox, whenBox

  local function names(eid, role)
    local t = {}
    for name, s in pairs(db().signups[eid] or {}) do
      if s.role == role then t[#t + 1] = name end
    end
    table.sort(t)
    return t
  end

  local function draw()
    wipe(list)
    for id, e in pairs(db().events) do
      if not e.deleted then list[#list + 1] = id end
    end
    table.sort(list, function(a, b) return a > b end)
    offset = math.max(0, math.min(offset, #list - 10))
    if selected and (not db().events[selected] or db().events[selected].deleted) then selected = nil end
    for i, row in ipairs(rows) do
      local id = list[i + offset]
      row.id = id
      row:SetShown(id ~= nil)
      if id then
        local e = db().events[id]
        row.left:SetText(e.when .. "  –  " .. e.title)
        row.right:SetText("T " .. #names(id, "TANK") .. "  H " .. #names(id, "HEAL") .. "  D " .. #names(id, "DPS"))
        row.sel:SetShown(selected == id)
      end
    end
    if selected then
      local lines = {}
      for _, role in ipairs(ORDER) do
        local n = names(selected, role)
        lines[#lines + 1] = ROLES[role] .. " (" .. #n .. "): " .. table.concat(n, ", ")
      end
      detail:SetText(table.concat(lines, "\n\n"))
    else
      detail:SetText(#list == 0 and "Még nincs esemény." or "Kattints egy eseményre a jelentkezéshez.")
    end
  end

  for i = 1, 10 do
    local row = BC.Row(p, 630, 9 - i * 21, i)
    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.left:SetPoint("LEFT", 8, 0)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.right:SetPoint("RIGHT", -12, 0)
    row:SetScript("OnClick", function(self) selected = self.id; draw() end)
    rows[i] = row
  end

  detail = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  detail:SetPoint("TOPLEFT", 18, -232)
  detail:SetSize(620, 130)
  detail:SetJustifyH("LEFT")
  detail:SetJustifyV("TOP")

  for i, role in ipairs(ORDER) do
    local b = BC.Button(p, ROLES[role], 120, function() BC.SignUp(selected, role) end)
    b:SetPoint("BOTTOMLEFT", 15 + (i - 1) * 128, 70)
  end

  titleBox = BC.Input(p, 190)
  titleBox:SetPoint("BOTTOMLEFT", 15, 20)
  whenBox = BC.Input(p, 140)
  whenBox:SetPoint("LEFT", titleBox, "RIGHT", 10, 0)
  local l = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  l:SetPoint("BOTTOMLEFT", titleBox, "TOPLEFT", 0, 3)
  l:SetText("Új esemény: név, majd idöpont (pl. 01.05 20:00)")
  local add = BC.Button(p, "Létrehoz", 110, function()
    local id = BC.CreateEvent(titleBox:GetText(), whenBox:GetText())
    if id then selected = id; titleBox:SetText(""); whenBox:SetText(""); draw() end
  end)
  add:SetPoint("LEFT", whenBox, "RIGHT", 10, 0)
  local del = BC.Button(p, "Törlés", 100, function() if selected then BC.DeleteEvent(selected) end end)
  del:SetPoint("LEFT", add, "RIGHT", 8, 0)

  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta; draw() end)
  p:SetScript("OnShow", function() draw(); BC.RequestSync() end)
  BC.RefreshRaid = function() if p:IsVisible() then draw() end end
end

-- Profession fül
function BC.BuildProfs(p)
  local rows, list, offset = {}, {}, 0
  local search = BC.Input(p, 220)
  search:SetPoint("TOPLEFT", 15, -10)
  local hint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", search, "RIGHT", 10, 0)
  hint:SetText("Keresés: profession vagy név")

  local function draw()
    wipe(list)
    local q = search:GetText():lower()
    for name, pr in pairs(db().profs) do
      if BC.IsGuildie(name) and (name .. " " .. pr.list):lower():find(q, 1, true) then
        list[#list + 1] = { name = name, list = pr.list }
      end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    offset = math.max(0, math.min(offset, #list - 21))
    for i, row in ipairs(rows) do
      local d = list[i + offset]
      row:SetShown(d ~= nil)
      if d then
        row.left:SetText(d.name)
        row.right:SetText(d.list)
      end
    end
  end

  for i = 1, 21 do
    local row = BC.Row(p, 630, -20 - i * 20, i)
    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.left:SetPoint("LEFT", 8, 0)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("LEFT", 220, 0)
    rows[i] = row
  end

  search:SetScript("OnTextChanged", function() offset = 0; draw() end)
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 3; draw() end)
  p:SetScript("OnShow", function() shareProfs(); draw(); BC.RequestSync() end)
  BC.RefreshProfs = function() if p:IsVisible() then draw() end end
end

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
