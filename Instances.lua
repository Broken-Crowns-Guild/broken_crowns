local _, BC = ...

local function db() BC.db.inst = BC.db.inst or {}; return BC.db.inst end
local function clean(s) return (tostring(s or ""):gsub("[%^~|\n]", " ")):sub(1, 50) end

local function current()
  if not GetInstanceInfo then return end
  local name, kind = GetInstanceInfo()
  if kind == "raid" or kind == "party" then return clean(name), kind end
end

-- alapból a raid be, a dungeon ki van kapcsolva
local function entry(name, kind)
  local d = db()
  d[name] = d[name] or { kind = kind, on = kind == "raid", time = 0, bosses = {} }
  return d[name]
end

function BC.DKPEnabled(boss)
  local name, kind = current()
  if not name then return true end
  local e = entry(name, kind)
  local b = boss and e.bosses[clean(boss)]
  return e.on and not (b and not b.on)
end

local function learn(boss)
  local name, kind = current()
  if not name then return end
  local e = entry(name, kind)
  if boss then
    boss = clean(boss)
    e.bosses[boss] = e.bosses[boss] or { on = true, time = 0 }
  end
  if BC.RefreshInstances then BC.RefreshInstances() end
end

local function encode(name, boss)
  local e = db()[name]
  local t = boss == "" and e or e.bosses[boss]
  return table.concat({ "I", t.time, name, e.kind, boss, t.on and 1 or 0, t.value or 0 }, "^")
end

function BC.InstanceRecord(record, sender)
  if record == "H" then
    C_Timer.After(math.random(5, 15), function()
      if not BC.IsManager() then return end
      for name, e in pairs(db()) do
        if e.time > 0 then BC.Push(encode(name, "")) end
        for boss, b in pairs(e.bosses) do
          if b.time > 0 then BC.Push(encode(name, boss)) end
        end
      end
    end)
    return
  end
  local t, name, kind, boss, on, value = record:match("^I%^(%d+)%^([^%^]+)%^(%a+)%^([^%^]*)%^([01])%^(%d+)$")
  t = tonumber(t)
  if not t or not BC.IsManager(sender) then return end
  local target = entry(name, kind)
  if boss ~= "" then
    target.bosses[boss] = target.bosses[boss] or { on = true, time = 0 }
    target = target.bosses[boss]
  end
  if t > target.time then
    target.time, target.on = t, on == "1"
    target.value = tonumber(value) > 0 and tonumber(value) or nil
  end
  if BC.RefreshInstances then BC.RefreshInstances() end
end

local function set(name, boss, on)
  local t = boss == "" and db()[name] or db()[name].bosses[boss]
  t.on, t.time = on, GetServerTime()
  BC.Push(encode(name, boss))
  BC.Log("DKP " .. (on and "be" or "ki") .. ": " .. name .. (boss ~= "" and (" / " .. boss) or ""))
end

function BC.BossValue(boss)
  local name = current()
  local e = name and db()[name]
  local b = e and boss and e.bosses[clean(boss)]
  return (b and b.value) or BC.db.cfg.boss
end

local RAIDS = { "Barrow Deeps", "Hyjal Summit", "Molten Core", "Onyxia's Lair", "Blackwing Lair", "Zul'Gurub" }

-- kapcsoló
local function switch(parent, fn)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(40, 20)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.knob = b:CreateTexture(nil, "ARTWORK")
  b.knob:SetSize(16, 16)
  function b:Set(on)
    self.on = on
    self.bg:SetColorTexture(on and 0.85 or 0.2, on and 0.65 or 0.22, on and 0.25 or 0.35, 1)
    self.knob:ClearAllPoints()
    self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
    self.knob:SetColorTexture(on and 0.1 or 0.7, on and 0.07 or 0.7, on and 0.02 or 0.75, 1)
  end
  b:SetScript("OnClick", fn)
  return b
end

local baseSettings = BC.BuildSettings
function BC.BuildSettings(p)
  local frames = BC.SubTabs(p, { "Értékek", "Boss értékek", "Rangok", "Jogosultságok testreszabása" })
  BC.BuildRanks(frames[3])
  BC.BuildPeople(frames[4])
  baseSettings(frames[1])
  local q = frames[2]
  local rows, list, open, offset = {}, {}, {}, 0
  local draw
  BC.Text(q, "GameFontDisableSmall", "TOPLEFT", 18, -4):SetText("Kattints egy raidre a bossokhoz. Üres mezö = alapérték. A boss az elsö próbálkozás után jelenik meg.")

  local function save(d, on, value)
    if not BC.IsManager() then BC.Print("Ehhez DKP jog kell.") return end
    entry(d.name, d.kind)
    local t = d.boss == "" and db()[d.name] or db()[d.name].bosses[d.boss]
    t.on, t.value, t.time = on, value, GetServerTime()
    BC.Push(encode(d.name, d.boss))
    BC.Log("DKP " .. (on and "be" or "ki") .. (value and (" " .. value) or "") .. ": " .. (d.boss ~= "" and d.boss or d.name))
  end

  draw = function()
    for _, raid in ipairs(RAIDS) do entry(raid, "raid") end
    wipe(list)
    local names = {}
    for name in pairs(db()) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      local e = db()[name]
      local bosses = {}
      for boss in pairs(e.bosses) do bosses[#bosses + 1] = boss end
      table.sort(bosses)
      list[#list + 1] = { name = name, kind = e.kind, boss = "", data = e, count = #bosses }
      if open[name] then
        for _, boss in ipairs(bosses) do list[#list + 1] = { name = name, kind = e.kind, boss = boss, data = e.bosses[boss] } end
      end
    end
    offset = math.max(0, math.min(offset, #list - #rows))
    for i, row in ipairs(rows) do
      local d = list[i + offset]
      row.d = d
      row:SetShown(d ~= nil)
      if d then
        local head = d.boss == ""
        row.title:SetText(head and ((open[d.name] and "- " or "+ ") .. d.name) or ("        " .. d.boss))
        row.sub:SetText(head and (d.data.on and (d.count .. " ismert boss") or "Nem számít DKP-nak") or "")
        row.switch:Set(d.data.on)
        row.value:SetShown(not head)
        row.value:SetText(d.data.value and tostring(d.data.value) or "")
      end
    end
  end

  for i = 1, 11 do
    local row = BC.Row(q, 630, 14 - i * 35, i)
    row:SetHeight(34)
    row.title = BC.Text(row, "GameFontHighlight", "LEFT", 10, 0, 300)
    row.sub = BC.Text(row, "GameFontDisableSmall", "LEFT", 320, 0, 200)
    row.switch = switch(row, function(self)
      save(row.d, not self.on, row.d.data.value)
      draw()
    end)
    row.switch:SetPoint("RIGHT", -12, 0)
    row.value = BC.Input(row, 50)
    row.value:SetPoint("RIGHT", -70, 0)
    row.value:SetNumeric(true)
    row.value:SetScript("OnEnterPressed", function(self)
      local v = tonumber(self:GetText())
      save(row.d, row.d.data.on, v and v > 0 and v or nil)
      self:ClearFocus()
      draw()
    end)
    row:SetScript("OnClick", function(self)
      if self.d.boss == "" then open[self.d.name] = not open[self.d.name]; draw() end
    end)
    rows[i] = row
  end

  q:EnableMouseWheel(true)
  q:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 2; draw() end)
  q:SetScript("OnShow", function() learn(); draw() end)
  BC.RefreshInstances = function() if q:IsVisible() then draw() end end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("ENCOUNTER_START")
f:SetScript("OnEvent", function(_, event, _, boss)
  if not BC.db then return end
  if event == "PLAYER_ENTERING_WORLD" then
    learn()
  elseif event == "ENCOUNTER_START" and not (issecretvalue and issecretvalue(boss)) then
    learn(boss)
  end
end)
