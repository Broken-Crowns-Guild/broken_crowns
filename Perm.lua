local _, BC = ...

-- Személyenkénti jogok. Ha nincs egyéni beállítás, a rang szerinti jog érvényes.
local AREAS = { { "dkp", "DKP" }, { "raid", "Esemény" }, { "board", "Üzenöfal" }, { "warn", "Warn" }, { "settings", "Beállítás" } }

local function db() BC.db.grants = BC.db.grants or {}; return BC.db.grants end
local function me() return BC.UnitFullName("player") end

local function isGM(name)
  if not name or name == me() then
    local _, _, rank = GetGuildInfo("player")
    return rank == 0
  end
  return BC.RankOf(name) == 0
end

-- true / false az egyéni beállítás, nil ha nincs
local function own(name, area)
  local g = BC.db and db()[name or me()]
  local v = g and g.mask:sub(area, area)
  if v == "1" then return true elseif v == "2" then return false end
end

local baseManager, baseWarner = BC.IsManager, BC.IsWarner

local function check(area, fallback, name)
  if not BC.IsMember() then return false end
  if isGM(name) then return true end
  local o = own(name, area)
  if o ~= nil then return o end
  return fallback(name)
end

function BC.IsManager(name) return check(1, baseManager, name) end
function BC.IsWarner(name) return check(4, baseWarner, name) end
function BC.CanRaid(name) return check(2, baseManager, name) end
function BC.CanBoard(name) return check(3, baseManager, name) end
-- a Beállítások fülek láthatósága; alapból a DKP rangok
function BC.CanSettings(name) return check(5, baseManager, name) end

local function encode(name, g) return table.concat({ "R", g.time, name, g.mask }, "^") end

local function set(name, area, value)
  if not isGM() then BC.Print("Egyéni jogot csak a guild master állíthat.") return end
  local old = db()[name] or { time = 0, mask = "00000" }
  local full = (old.mask .. "00000"):sub(1, 5)
  local mask = full:sub(1, area - 1) .. value .. full:sub(area + 1)
  db()[name] = { time = math.max(GetServerTime(), old.time + 1), mask = mask }
  BC.Push(encode(name, db()[name]))
  BC.Log(AREAS[area][2] .. " jog " .. ({ ["0"] = "rang szerint", ["1"] = "BE", ["2"] = "KI" })[value] .. ": " .. name)
end

local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    C_Timer.After(math.random(2, 6), function()
      local _, _, rank = GetGuildInfo("player")
      if rank and rank <= 1 then
        for name, g in pairs(db()) do BC.Push(encode(name, g)) end
      end
    end)
    return
  end
  local t, name, mask = record:match("^R%^(%d+)%^([^%^]+)%^([012]+)$")
  t = tonumber(t)
  -- csak a guild mastertöl, vagy 1. rangú tag továbbításában fogadjuk el
  local rank = BC.RankOf(sender)
  if not t or not rank or rank > 1 or (db()[name] and db()[name].time >= t) then return end
  db()[name] = { time = t, mask = mask }
  if BC.RefreshPeople then BC.RefreshPeople() end
  if BC.RefreshHeader then BC.RefreshHeader() end
end

function BC.BuildPeople(p)
  local rows, offset = {}, 0
  local draw
  local search = BC.Input(p, 220)
  search:SetPoint("TOPLEFT", 15, -2)
  BC.Text(p, "GameFontDisableSmall", "TOPLEFT", 250, -8):SetText("Pipa: van joga. Bal katt: ki/be, jobb katt: vissza a rang szerintire (*).")
  for i, a in ipairs(AREAS) do
    BC.Text(p, "GameFontNormalSmall", "TOPLEFT", 411 + (i - 1) * 78, -30):SetText(a[2])
  end
  local checks = { BC.IsManager, BC.CanRaid, BC.CanBoard, BC.IsWarner, BC.CanSettings }

  draw = function()
    local list, q = {}, search:GetText():lower()
    for i = 1, (GetNumGuildMembers() or 0) do
      local name, rankName, rank = GetGuildRosterInfo(i)
      if name then
        name = BC.Name(name)
        if (name .. " " .. (rankName or "")):lower():find(q, 1, true) then
          list[#list + 1] = { name = name, rankName = rankName, rank = rank }
        end
      end
    end
    table.sort(list, function(a, b)
      if a.rank ~= b.rank then return a.rank < b.rank end
      return a.name < b.name
    end)
    offset = math.max(0, math.min(offset, #list - #rows))
    for i, row in ipairs(rows) do
      local d = list[i + offset]
      row.d = d
      row:SetShown(d ~= nil)
      if d then
        row.text:SetText(d.name .. "  |cff888888" .. (d.rankName or "") .. "|r")
        for area, box in ipairs(row.boxes) do
          box:SetChecked(checks[area](d.name) and true or false)
          box:SetEnabled(isGM() and d.rank > 0)
          box.star:SetShown(own(d.name, area) ~= nil)
        end
      end
    end
  end

  for i = 1, 14 do
    local row = BC.Row(p, 630, -22 - i * 25, i)
    row:SetHeight(24)
    row.text = BC.Text(row, "GameFontHighlight", "LEFT", 8, 0, 370)
    row.boxes = {}
    for area = 1, #AREAS do
      local box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
      box:SetSize(22, 22)
      box:SetPoint("LEFT", 400 + (area - 1) * 78, 0)
      box:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      box.star = BC.Text(box, "GameFontNormal", "LEFT", 22, 0)
      box.star:SetText("*")
      box:SetScript("OnClick", function(_, mouse)
        local d = row.d
        set(d.name, area, mouse == "RightButton" and "0" or (checks[area](d.name) and "2" or "1"))
        draw()
      end)
      row.boxes[area] = box
    end
    rows[i] = row
  end

  search:SetScript("OnTextChanged", function() offset = 0; draw() end)
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 3; draw() end)
  p:SetScript("OnShow", function() BC.UpdateRanks(); draw(); BC.RequestSync() end)
  BC.RefreshPeople = function() if p:IsVisible() then draw() end end
end
