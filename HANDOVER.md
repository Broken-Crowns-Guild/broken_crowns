# Broken Crowns – Ultimate Guild Addon: átadó leírás

Verzió: **0.16.0** · Játék: **WoW: Forever** (Interface 16001) · Nyelv: Lua, a felület magyar.
Folytatáshoz töltsd fel ezt a fájlt és a `BrokenCrowns-0.16.0.zip`-et egy Claude chatbe.

## Telepítés
`World of Warcraft\_forever_\Interface\AddOns\BrokenCrowns\`, utána a játék teljes újraindítása.
Hibák megjelenítése: `/console scriptErrors 1`.

## Funkciók
Guild lista (keresés, alt-main, online jel, üdvözlés), DKP (állás, log, visszavonás, decay, parti kijelölés), loot aukció, boss ablak, boss értékek és kapcsolók, raid jelentkezés, proffok, gear 3D modellel, warn, rang szerinti jogok, Újdonságok ablak, MOTD lábléc.

Parancsok: `/bc`, `dkp`, `news`, `config`, `welcome`, `alt Alt Név, Main Név`, `unalt`, `bench Név`, `decay 10`, `loot [item] 30`, `loot stop`.

## Fájlok (betöltési sorrend a .toc-ban)
| Fájl | Tartalom |
|---|---|
| Core.lua | Guild-ellenőrzés (`GUILD_NAME`), nevek, `/bc` parancsok |
| Theme.lua | Főablak, menü, fejléc, MOTD, közös UI elemek, minimap ikon |
| Config.lua | DKP értékek, jogosultságok, Rangok fül, boss ablak |
| Roster.lua | Guild lista |
| DKP.lua | Nyilvántartás, jogok, szinkron, üzenetsor |
| DKPUI.lua | DKP állás, log, Aukció fül |
| Loot.lua | Aukció, licit, automatikus indítás a lootból |
| Social.lua | Raid események, proffok |
| Extra.lua | Gear, warn |
| Board.lua | Üzenöfal (`M` rekord) |
| BiSData.lua | Beépített Wowhead BiS listák (tárgy ID, név, forrás). Frissítés: itt kell átírni |
| BiS.lua | BiS fül; a kézi beállítás (`K` rekord) felülírja a beépített listát |
| Instances.lua | Instánkénti és bossonkénti beállítások |
| Changelog.lua | Újdonságok ablak |
| Media/ | Logó, keret, hátterek, gombok (TGA) |

## Szinkron
Addon üzenetek GUILD csatornán, `BrokenCrowns` prefixszel. A rekordokat `~`, a mezőket `^` választja el.
`H` szinkronkérés, `E` DKP tétel, `A` alt, `V` értékek, `P` jogok, `S`/`B`/`X` aukció, `N`/`G` esemény és jelentkezés, `F` proff, `Q` gear, `W` warn, `I` insta/boss.
Ha egy rekord formátuma változik, mindenkinek frissítenie kell.

## Fejlesztési szabályok
- A játék betűtípusa nem jeleníti meg az **ő** és **ű** betűt: a kódban **ö** és **ü** legyen.
- A karaktereknek vezetéknevük van, realm nincs. Nevekhez `BC.Name` és `BC.UnitFullName`.
- Új verziónál: a `.toc` verziószáma és egy új bejegyzés a `Changelog.lua` `NEWS` listájának elejére.
- DKP-t a guild master és a jogosult rangok vagy nevek módosíthatnak (alapból a 0. és 1. rang).

## Mi van kipróbálva
**Játékban, képernyőkép alapján:** a főablak megjelenése, a guild lista, a DKP állás és a Raid fül (üres állapotban). Ezek a 0.16.0 előtti verziókból valók.

**Még nincs igazolva játékban:** szinkron két játékos között, DKP osztás végig, loot aukció és automatikus indítás, boss ablak, proffok, gear, warn, események, boss értékek, Újdonságok ablak, zöld jel és MOTD.
A logika egy részét utánzott WoW környezetben teszteltük; ez nem helyettesíti a játékbeli próbát.

## Ismert korlátok
- A szinkronhoz egyszerre kell online lenni; a teljes DKP történetet DKP joggal rendelkező tag küldi.
- A guild-ellenőrzés a kódból kivehető, nem biztonsági védelem.
- A GuildDKP addon mellett dupla ablakok jelenhetnek meg.
