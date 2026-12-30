local _, BC = ...

-- A recepteket a játék csak akkor adja ki, amikor a tulajdonos megnyitja a profession ablakát.
local function db() BC.db.recipes = BC.db.recipes or {}; return BC.db.recipes end
local function me() return BC.UnitFullName("player") end
local function clean(s) return (tostring(s or ""):gsub("[%^~|;=\n]", " ")) end

-- "név=i123" (tárgy), "név=s123" (varázslat) vagy "név=e123" (enchant)
local function entry(name, link, spell)
  local code
  if link then
    local kind, id = link:match("(%a+):(%d+)")
    code = id and (({ item = "i", spell = "s", enchant = "e" })[kind] or nil)
    code = code and (code .. id)
  end
  if not code and spell then code = "s" .. spell end
  return clean(name) .. (code and ("=" .. code) or "")
end

local function split(recipe)
  local name, kind, id = recipe:match("^(.-)=([ise])(%d+)$")
  if not name then return recipe end
  return name, ({ i = "item:", s = "spell:", e = "enchant:" })[kind] .. id
end
local function refresh() if BC.RefreshProfs then BC.RefreshProfs() end end

local function send(name, prof)
  local r = db()[name] and db()[name][prof]
  if not r then return end
  local chunks, cur = {}, ""
  for item in r.list:gmatch("[^;]+") do
    if #cur + #item > 150 and cur ~= "" then chunks[#chunks + 1] = cur; cur = "" end
    cur = cur == "" and item or (cur .. ";" .. item)
  end
  chunks[#chunks + 1] = cur
  for i, chunk in ipairs(chunks) do
    BC.Push(table.concat({ "c", r.time, name, prof, i, #chunks, chunk }, "^"))
  end
end

local function store(prof, list)
  if not prof or prof == "" or prof == "UNKNOWN" or #list == 0 or not BC.IsMember() then return end
  prof = clean(prof)
  table.sort(list)
  local joined = table.concat(list, ";")
  db()[me()] = db()[me()] or {}
  local old = db()[me()][prof]
  if old and old.list == joined then return end
  db()[me()][prof] = { time = GetServerTime(), list = joined }
  send(me(), prof)
  local _, linked = joined:gsub("=%a%d+", "")
  BC.Print(prof .. ": " .. #list .. " recept megosztva a guilddel (" .. linked .. " tooltippel).")
  refresh()
end

local function scanTradeSkill()
  local T = C_TradeSkillUI
  local list = {}
  if T and T.GetAllRecipeIDs then
    if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild()) then return end
    if T.IsNPCCrafting and T.IsNPCCrafting() then return end
    local info = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    local learned, spells = {}, 0
    for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
      local r = T.GetRecipeInfo(id)
      if r and r.learned == true and r.name then
        -- a recept azonosítója egyben a varázslaté: a karakter tényleg ismeri-e
        local known = IsPlayerSpell and IsPlayerSpell(id) or false
        if known then spells = spells + 1 end
        learned[#learned + 1] = { id = id, info = r, known = known }
      end
    end
    for _, l in ipairs(learned) do
      if l.known or spells == 0 then
        local schematic = T.GetRecipeSchematic and T.GetRecipeSchematic(l.id, false)
        local link = schematic and schematic.outputItemID and ("item:" .. schematic.outputItemID)
        link = link or (T.GetRecipeItemLink and T.GetRecipeItemLink(l.id)) or l.info.hyperlink
        list[#list + 1] = entry(l.info.name, link, l.id)
      end
    end
    store(info and info.professionName, list)
  elseif GetNumTradeSkills then
    if IsTradeSkillLinked and IsTradeSkillLinked() then return end
    for i = 1, GetNumTradeSkills() do
      local name, kind = GetTradeSkillInfo(i)
      if name and kind ~= "header" then
        local link = (GetTradeSkillItemLink and GetTradeSkillItemLink(i)) or (GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(i))
        list[#list + 1] = entry(name, link)
      end
    end
    store(GetTradeSkillLine(), list)
  end
end

local function scanCraft()
  if not GetNumCrafts then return end
  local list = {}
  for i = 1, GetNumCrafts() do
    local name, _, kind = GetCraftInfo(i)
    if name and kind ~= "header" then list[#list + 1] = entry(name, GetCraftItemLink and GetCraftItemLink(i)) end
  end
  store(GetCraftDisplaySkillLine(), list)
end

local f = CreateFrame("Frame")
local pending = {}
for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE" }) do
  pcall(f.RegisterEvent, f, ev)
end
f:SetScript("OnEvent", function(_, event)
  if not (event:find("^TRADE_SKILL") or event:find("^CRAFT")) then return end
  local scan = event:find("^CRAFT") and scanCraft or scanTradeSkill
  if pending[scan] then return end
  pending[scan] = true
  C_Timer.After(1.5, function() pending[scan] = false; scan() end)
end)

local incoming, lastShare = {}, -1000
local base = BC.ExtraRecord
function BC.ExtraRecord(record, sender)
  base(record, sender)
  if record == "H" then
    if GetTime() - lastShare < 600 then return end
    lastShare = GetTime()
    C_Timer.After(math.random(10, 40), function()
      for prof in pairs(db()[me()] or {}) do send(me(), prof) end
    end)
    return
  end
  local t, name, prof, i, n, chunk = record:match("^c%^(%d+)%^([^%^]+)%^([^%^]+)%^(%d+)%^(%d+)%^(.+)$")
  t, i, n = tonumber(t), tonumber(i), tonumber(n)
  if not t or name ~= sender then return end
  local old = db()[name] and db()[name][prof]
  if old and old.time >= t then return end
  local key = name .. prof .. t
  incoming[key] = incoming[key] or {}
  incoming[key][i] = chunk
  for part = 1, n do
    if not incoming[key][part] then return end
  end
  db()[name] = db()[name] or {}
  db()[name][prof] = { time = t, list = table.concat(incoming[key], ";", 1, n) }
  incoming[key] = nil
  refresh()
end

local known = {}
local function lookup(name)
  if known[name] then return known[name] end
  -- másvalaki listájában már szerepelhet azonosítóval
  for _, profs in pairs(db()) do
    for _, r in pairs(profs) do
      for recipe in r.list:gmatch("[^;]+") do
        local item, link = split(recipe)
        if link and item == name then known[name] = link return link end
      end
    end
  end
  for id, info in pairs(BC.BIS_ITEMS or {}) do
    if info:match("^([^|]*)") == name then known[name] = "item:" .. id return known[name] end
  end
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local found = get and select(2, get(name))
  local link = found and found:match("item:%d+")
  if not link and C_Spell and C_Spell.GetSpellInfo then
    local spell = C_Spell.GetSpellInfo(name)
    link = spell and spell.spellID and ("spell:" .. spell.spellID)
  end
  known[name] = link
  return link
end

function BC.BuildProfs(p)
  local members, results = {}, {}
  local left, right, picked = 0, 0, nil
  local rows, lines, draw = {}, {}, nil

  local search = BC.Input(p, 300)
  search:SetPoint("TOPLEFT", 14, -10)
  BC.Text(p, "GameFontDisableSmall", "TOPLEFT", 324, -15):SetText("Keresés receptre (pl. ring), professionre vagy névre")
  local head = BC.Text(p, "GameFontNormal", "TOPLEFT", 500, -40, 316)

  draw = function()
    local q = search:GetText():lower()
    wipe(members)
    for name, pr in pairs(BC.db.profs or {}) do
      if BC.IsGuildie(name) and (q == "" or (name .. " " .. pr.list):lower():find(q, 1, true)) then
        members[#members + 1] = name
      end
    end
    for name in pairs(db()) do
      if BC.IsGuildie(name) and not (BC.db.profs or {})[name] and name:lower():find(q, 1, true) then members[#members + 1] = name end
    end
    table.sort(members)
    wipe(results)
    if q ~= "" then
      -- keresés minden ismert receptben
      for name, profs in pairs(db()) do
        for prof, r in pairs(profs) do
          for recipe in r.list:gmatch("[^;]+") do
            local item, link = split(recipe)
            if r.list:find("=", 1, true) and item:lower():find(q, 1, true) then results[#results + 1] = { text = item .. "  |cffffd100" .. name .. "|r", sort = item .. name, name = item, link = link } end
          end
        end
      end
      table.sort(results, function(a, b) return a.sort < b.sort end)
      head:SetText(#results .. " találat")
    elseif picked then
      local r = db()[picked.name] and db()[picked.name][picked.prof]
      if r and not r.list:find("=", 1, true) then r = nil end
      if r then
        for recipe in r.list:gmatch("[^;]+") do
          local item, link = split(recipe)
          results[#results + 1] = { text = item, name = item, link = link }
        end
      end
      head:SetText(picked.name .. " – " .. picked.prof .. (r and (" (" .. #results .. ")") or ""))
      if not r then
        results[1] = { text = "|cff999999Még nincs recept adat. A tulajdonos nyissa|r" }
        results[2] = { text = "|cff999999meg egyszer a profession ablakát.|r" }
      end
    else
      head:SetText("Kattints valakinek a professionjére")
    end
    left = math.max(0, math.min(left, #members - #rows))
    right = math.max(0, math.min(right, #results - #lines))
    for i, row in ipairs(rows) do
      local name = members[i + left]
      row.name = name
      row:SetShown(name ~= nil)
      if name then
        row.text:SetText(name)
        local profs, seen = {}, {}
        for entry in (((BC.db.profs or {})[name] or {}).list or ""):gmatch("[^,]+") do
          local prof, skill = entry:match("^%s*(.-)%s+(%d+)%s*$")
          if prof then profs[#profs + 1] = { prof, skill }; seen[prof] = true end
        end
        for prof in pairs(db()[name] or {}) do
          if not seen[prof] then profs[#profs + 1] = { prof, "" } end
        end
        for n, b in ipairs(row.profs) do
          local pr = profs[n]
          b.prof = pr and pr[1]
          b:SetShown(pr ~= nil)
          if pr then
            local has = db()[name] and db()[name][pr[1]] and db()[name][pr[1]].list:find("=", 1, true)
            b.label:SetText((has and "|cffffd100" or "|cffaaaaaa") .. pr[1]:sub(1, 11) .. " " .. pr[2] .. "|r")
          end
        end
      end
    end
    for i, line in ipairs(lines) do
      local d = results[i + right]
      line.data = d
      line:SetShown(d ~= nil)
      line.text:SetText(d and d.text or "")
    end
  end

  for i = 1, 19 do
    local row = BC.Row(p, 476, -18 - i * 22, i)
    row:SetHeight(21)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 12, -18 - i * 22)
    row.text = BC.Text(row, "GameFontHighlightSmall", "LEFT", 4, 0, 128)
    row.profs = {}
    for n = 1, 3 do
      local b = CreateFrame("Button", nil, row)
      b:SetSize(112, 20)
      b:SetPoint("LEFT", 136 + (n - 1) * 113, 0)
      b.label = BC.Text(b, "GameFontHighlightSmall", "LEFT", 4, 0, 108)
      local hl = b:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      hl:SetColorTexture(1, 0.8, 0.3, 0.25)
      b:SetScript("OnClick", function(self)
        picked, right = { name = row.name, prof = self.prof }, 0
        search:SetText("")
        draw()
      end)
      row.profs[n] = b
    end
    rows[i] = row
  end
  local panel = CreateFrame("Frame", nil, p, "BackdropTemplate")
  panel:SetPoint("TOPLEFT", 494, -56)
  panel:SetSize(322, 402)
  BC.Skin(panel)
  for i = 1, 22 do
    local line = CreateFrame("Button", nil, panel)
    line:SetSize(312, 18)
    line:SetPoint("TOPLEFT", 5, 12 - i * 18)
    line.text = BC.Text(line, "GameFontHighlightSmall", "LEFT", 5, 0, 304)
    local hl = line:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.8, 0.3, 0.2)
    line:SetScript("OnEnter", function(self)
      local d = self.data
      if not d or not d.name then return end
      local link = d.link or lookup(d.name)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      if link then
        GameTooltip:SetHyperlink(link)
      else
        GameTooltip:SetText(d.name)
        GameTooltip:AddLine("Ehhez még nincs tárgyadat.", 1, 0.4, 0.3)
        GameTooltip:AddLine("A recept gazdája nyissa meg újra a profession ablakát.", 0.8, 0.8, 0.8, true)
      end
      GameTooltip:Show()
    end)
    line:SetScript("OnLeave", function() GameTooltip:Hide() end)
    line:SetScript("OnMouseWheel", function(_, delta) right = right - delta * 3; draw() end)
    line:EnableMouseWheel(true)
    lines[i] = line
  end
  panel:EnableMouseWheel(true)
  panel:SetScript("OnMouseWheel", function(_, delta) right = right - delta * 3; draw() end)

  search:SetScript("OnTextChanged", function() left, right = 0, 0; draw() end)
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) left = left - delta * 3; draw() end)
  p:SetScript("OnShow", function() if BC.ShareProfs then BC.ShareProfs() end; draw(); BC.RequestSync() end)
  BC.RefreshProfs = function() if p:IsVisible() then draw() end end
end
