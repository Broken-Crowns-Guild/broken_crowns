local _, BC = ...

-- ÚJ VERZIÓNÁL ide, legfelülre kell beírni a változásokat
local NEWS = {
  { "0.31.2", { "Éles, új díszítés az oldalak fejlécén." } },
  { "0.31.1", { "Javított menügombok: kerek kiemelés, olvasható kiválasztott felirat." } },
  { "0.31.0", { "Az addont használó guildtagok látszanak a világtérképen.", "Teljesen új, lekerekített kinézet." } },
  { "0.30.2", { "Proffok: csak a megtanult receptek. Nyisd meg újra a profession ablakaidat." } },
  { "0.30.1", { "Proffok: javított recept tooltip." } },
  { "0.30.0", { "Proffok: a receptek fölé vive az egeret megjelenik a tooltip." } },
  { "0.29.0", { "DKP: játékos history, export / import, gyorsabb szinkron.", "Minden licit megjelenik a raid chatben. Taktika: fejlesztés alatt." } },
  { "0.28.0", { "Taktika: Khalith & Arrax boss kép a Barrow Deepshez." } },
  { "0.27.0", { "Új taktika szerkesztö: térképek, bossok, rajzeszközök." } },
  { "0.26.0", { "Új Események fül és Taktika rajztábla a Raid helyett.", "Átrendezett menü." } },
  { "0.25.0", { "Teljesen új felület, raid kártyák, receptkeresö.", "Melee / Ranged szerepek, warn jelölés, Adok-Veszek, tárgy átadás." } },
  { "0.24.0", { "Új Marketplace: kérj legyártást, és vállald el mások kéréseit." } },
  { "0.23.0", { "A teljes DKP rendszer ki-be kapcsolható (DKP, Beállítások)." } },
  { "0.22.2", { "A Személyek fül neve: Jogosultságok testreszabása." } },
  { "0.22.1", { "A DKP frissítés ikon helyett szöveges gomb." } },
  { "0.22.0", { "A Beállítások fülek csak annak látszanak, akinek joga van hozzá." } },
  { "0.21.1", { "Javítva az üzenöfal számlálója." } },
  { "0.21.0", { "Új díszes fejléc, olvasatlan üzenet jelzö, személyenkénti jogok.", "Raid létrehozás listából, Rangok a Beállításokban." } },
  { "0.20.0", { "Kisebb gombok és DKP jelvény, új díszítések." } },
  { "0.19.0", { "A Guild Bank fül a játékbeli bankra hasonlít: rács és lapfülek." } },
  { "0.18.0", { "Szélesebb ablak, kisebb és szebb gombok.", "Tárgy tooltip a DKP logban.", "Gear: GearScore és item level." } },
  { "0.17.0", { "Új licit ablak visszaszámlálóval, main/off spec, tooltip.", "Licit csak raidben, idö kitolás, heti decay.", "Guild bank nézet, DKP frissítés gomb." } },
  { "0.16.0", { "Megújult BiS fül: kész Pre-BiS és BiS listák a Wowheadröl.", "Látszik, melyik tárgyad van már meg, és honnan esik a többi." } },
  { "0.15.0", { "Új BiS fül: Pre-BiS és BiS lista kasztonként és spec szerint." } },
  { "0.14.0", { "Új Üzenöfal fül: mindenki látja, DKP joggal lehet írni rá." } },
  { "0.13.0", { "Guild lista: zöld jel az online tagok elött.", "Guild Message of the Day az ablak alján." } },
  { "0.12.1", { "Az Újdonságok ablak már belépéskor azonnal megjelenik." } },
  { "0.12.0", { "Frissítés után felugró Újdonságok ablak (késöbb: /bc news)." } },
  { "0.11.1", { "DKP: a partidban lévök a lista elején, egy gombbal kijelölhetök." } },
  { "0.11.0", { "Új Aukció fül, a boss loot aukciója magától indul.",
    "Új DKP Állás és Log nézet.", "Boss értékek raidenként és bossonként." } },
}

local function number(v)
  local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)$")
  return a and (a * 1000000 + b * 1000 + c) or 0
end

local win
local function show(since)
  local lines = {}
  for i, entry in ipairs(NEWS) do
    if i <= 3 and number(entry[1]) > number(since) then
      lines[#lines + 1] = "|cffffd100Verzió " .. entry[1] .. "|r"
      for _, text in ipairs(entry[2]) do lines[#lines + 1] = "•  " .. text end
      lines[#lines + 1] = " "
    end
  end
  if #lines == 0 then return end
  if not win then
    win = CreateFrame("Frame", "BrokenCrownsNewsFrame", UIParent, "BackdropTemplate")
    win:SetSize(460, 340)
    win:SetPoint("CENTER", 0, 60)
    win:SetFrameStrata("DIALOG")
    BC.Skin(win)
    BC.Border(win, 460, 340, 20)
    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetSize(64, 64)
    logo:SetPoint("TOPLEFT", 16, -14)
    logo:SetTexture(BC.LOGO)
    local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 92, -36)
    title:SetText("Broken Crowns – Újdonságok")
    win.text = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.text:SetPoint("TOPLEFT", 28, -90)
    win.text:SetSize(404, 200)
    win.text:SetJustifyH("LEFT")
    win.text:SetJustifyV("TOP")
    local ok = BC.Button(win, "Rendben", 140, function()
      BC.db.seenVersion = NEWS[1][1]
      win:Hide()
    end)
    ok:SetPoint("BOTTOM", 0, 18)
  end
  win.text:SetText(table.concat(lines, "\n"))
  win:Show()
end

function BC.ShowNews() show("0.0.0") end

local done
local function check()
  -- a guild adat késhet: amíg nincs meg, a guild eseményeknél újra próbáljuk
  if done or not BC.db or not BC.IsMember() then return end
  done = true
  show(BC.db.seenVersion)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_GUILD_UPDATE")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" then
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    C_Timer.After(1, check)
  elseif event == "PLAYER_GUILD_UPDATE" or event == "GUILD_ROSTER_UPDATE" then
    check()
  end
end)
