local _, BC = ...

local function warns() return BC.db.warns or {} end

function BC.IsWarned(name)
  for _, w in pairs(warns()) do
    if not w.deleted and w.target == name then return true end
  end
  return false
end

-- aukció nyertesének átadása
local owed = {}
local function itemID(item) return tonumber(tostring(item):match("item:(%d+)")) end

function BC.GiveItem(winner, item)
  local id = itemID(item)
  if not id then return end
  -- master loot esetén a nyitott lootablakból azonnal
  if GiveMasterLoot and GetMasterLootCandidate then
    for slot = 1, (GetNumLootItems() or 0) do
      if itemID(GetLootSlotLink(slot)) == id then
        for i = 1, 40 do
          local name = GetMasterLootCandidate(slot, i)
          if name and (BC.Name(name) == winner or winner:sub(1, #name + 1) == name .. " ") then
            GiveMasterLoot(slot, i)
            BC.Print(item .. " átadva: " .. winner)
            return true
          end
        end
      end
    end
  end
  owed[#owed + 1] = { name = winner, id = id, item = item }
  BC.Print("Nyiss kereskedést vele: " .. winner .. " – a tárgy magától bekerül.")
  return false
end

local f = CreateFrame("Frame")
f:RegisterEvent("TRADE_SHOW")
f:SetScript("OnEvent", function(_, event)
  local C = C_Container
  if event ~= "TRADE_SHOW" or not (C and C.GetContainerNumSlots and ClickTradeButton) then return end
  local partner = BC.UnitFullName("NPC")
  local button = 1
  for k = #owed, 1, -1 do
    local o = owed[k]
    if o.name == partner and button <= 6 then
      for bag = 0, 4 do
        for slot = 1, C.GetContainerNumSlots(bag) do
          if o and C.GetContainerItemID(bag, slot) == o.id then
            C.PickupContainerItem(bag, slot)
            ClickTradeButton(button)
            button = button + 1
            table.remove(owed, k)
            o = nil
          end
        end
      end
    end
  end
end)
