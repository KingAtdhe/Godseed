# Strings for translation

`python3 tools/text/strings.py` writes this file: the notes below (from `tools/text/notes.md`) and then every player-facing string with its file and line. Since 17 Dec 2026 the game is translated (docs/GODOT.md "Languages"): the translations are in `lang/*.po`, and `tools/text/lang.py` keeps them up to date. The list below of sentences that break was worked through then; keep it as a warning for new texts.

## Terms to keep the same everywhere

Keeper, Godseed, Godwell, the Heart, Gate, Pass, shrine, the Hollow, the Hollow Tide, horde, lair, Dominion, Aspect, Rite, Ichor, Sigil, Relic, Faith, Age. Stages: Seed, Sapling, Awakened, Exalted, Ascendant. "The Hollow" is a plural name in English ("the Hollow gather"). Grain, Timber, Stone and Ore are written small inside lists and large in titles: the code uses the id (`grain`) as the word, so they need display names first.

## Sentences that will break, worst first

1. **Lists of amounts**: `_loot_text`, `_cost_text`, `_units_text` (world_map.gd), `_res_text` (city_view.gd), `amounts`, `troops` (details.gd) glue number + id ("300 grain, 1 Sigils, 1 Stonegrubs"). Wrong in English at 1 already. Needs one shared function with plural forms and display names.
2. **Ids used as words**: `s["res"]` ("%d %s left."), `d["out"]` ("%d %s a minute, holds %d"), `r.capitalize()`, `Details.CLASS_NAME[..].to_lower()`, `champion` and `second` (the id "Kael") in the march lines.
3. **Verb and place apart**: `_open_march` "Marching to" / "Gathering at" / "Returning from" / "Fighting at" + a place name. One whole sentence each, with {place}.
4. **Away report**: `_away_panel` "You were away %s%s." with a bracket that comes and goes; four lines that are a label + a list.
5. **City line**: `_update_training_line` builds "Sanctum 5 . builders 1/1 busy . output ready / 30 troops home, eating 60 Grain an hour . Kilnwalker is home" from six pieces; the same for the top bar and `_send_rows` ("Sending 10 / 60 troops + Kilnwalker + Kael").
6. **Odds**: `Game.raid_odds()` returns half a sentence, used after "They are" and after "attacks your city in %s,".
7. **Aspect texts** (divine.gd) are sentences without a first capital or full stop, because a button shows "Name: text" and a card puts them through `_first_up()`. Give each its own capital and full stop per language instead.
8. **Research and talent texts**: `trim_suffix(" a level")` cuts English words off; "Each rank: %s." and "Level %d (%s):" put a fragment into a frame.
9. **Strong / weak**: `Details._against` joins classes and percentages in a fixed order.
10. **Names with articles**: lords ("Lord Hrafn"), alliances ("The Thornbound", "House of the Drowned Moon"), "The Hollow Tide" and Behemoths ("the Bone Bell", `trim_prefix("the ")`, `trim_prefix("Age of ")`) are put in front of "attacks your city", "took", "is marching". Letters use "Taken by: {name}" and "The Godwell went to: {name}" so they need no case.
11. **Plurals**: "%d march%s" (Veilstep), "%d points", "%d Sigils", "%d troops", "%d beds", "%d hours"; every row marked `plural`.
12. **Order**: %s and %d can't be moved in a translation. Use `format()` with names ({place}, {n}), as season.gd, events.gd and divine.gd do.
13. **Numbers in the texts of divine.gd** are filled by `Divine._fill` ({0%}, {0x}, {0}, {mins}, {area}, {window}): keep the braces in a translation; the decimal point needs the language's own.
14. **Time**: "17h 36m" (`WorldOverlay._clock`), "%d h %d min", "%dh %02dm" are three different shapes for the same thing.
15. **Banners drawn in the painted title font** (Cinzel, capitals) have no Cyrillic, Greek or CJK letters; check the font before a language is chosen.
16. **Letters already sent** are stored as finished text in the save (`Game.mail`): they stay in the language they were written in unless the save keeps a key and its values.

## Voice lines

Lines marked `voiced` are recorded. The English must not change by a word; a translation is a subtitle. Tags in brackets ([whispers]) are for the recording and are never shown or translated.

Re-recorded on 18 Dec 2026 (sound designer): tide_raid, ember_raid, ember_aspect_pyrelord with the suggested words, and a new `age_lost` line for each god (played on the season results when a rival takes the Age). No line is waiting for a re-record.

## Every string

Made by `tools/text/strings.py` (run it again after changing texts): 2984 strings. Marks: see the script's head.

### scripts/city/city_view.gd

| Line | String | Marks |
|---|---|---|
| 352 | `The Godseed takes root.` |  |
| 363 | `Open the world map to go on.` |  |
| 913 | `%s to level %d  %s` | name, order |
| 922 | `All builders busy` |  |
| 923 | `Build %s` | name |
| 936 | `%s to level %d  %s` | name, order |
| 938 | `Build %s` | name |
| 960 | `%s reached level %d.` | name, order |
| 972 | `%s is marching on your city!` | name |
| 1061 | `%s stage  ·  Day %d` | name, order |
| 1062 | `Builders %d/%d` | order |
| 1064 | `%s to level %d  %s` | name, order |
| 1068 | `Research: %s %d  %s` | name, order |
| 1074 | `Wounded %d` |  |
| 1254 | `World map` |  |
| 1256 | `Collect all` |  |
| 1260 | `Nothing to collect yet.` |  |
| 1263 | `Collected %s` | name |
| 1264 | `Research` |  |
| 1265 | `Missions` |  |
| 1434 | `Upgrading to %d: %s left` | name, order |
| 1444 | `%d %s a minute, holds %d` | name, order |
| 1448 | `other buildings up to level %d` |  |
| 1450 | `%d troops per march` | plural |
| 1452 | `%d beds, heals %d%% faster` | plural, order |
| 1454 | `%d minutes of warning` | plural |
| 1456 | `keeps %d of each resource safe` |  |
| 1458 | `research up to level %d` |  |
| 1460 | `gear up to tier %d` |  |
| 1462 | `+%d%% training speed` |  |
| 1464 | `defenders take %d%% less damage` |  |
| 1481 | `%s  ·  level %d` | name, order |
| 1487 | `Now: %s` | name |
| 1492 | `Ready: %d %s` | name, order |
| 1493 | `Collect` |  |
| 1503 | `Speed up` |  |
| 1503 | `build:` | glue |
| 1507 | `Level %d (%s):  %s   ·   %s` | name, order |
| 1507 | `Level %d%s:  %s   ·   %s` | name, order |
| 1514 | `Build` |  |
| 1514 | `Upgrade` |  |
| 1531 | `Train` |  |
| 1537 | `Healing: %s` | name |
| 1576 | `Speed up research` |  |
| 1576 | `Research` |  |
| 1595 | `researching level %d` |  |

### scripts/game/battlefield.gd

| Line | String | Marks |
|---|---|---|
| 569 | `Return to map` |  |
| 571 | `Victory` |  |
| 571 | `Defeat` |  |
| 633 | `Ember host %d   \|   Rival warband %d   \|   %s` | name, order |
| 635 | `They march!` |  |
| 635 | `They march in %ds` |  |
| 637 | `%s   \|   Your army %d   \|   %s %d` | name, order |
| 637 | `%s   \|   Your march %d   \|   %s %d` | name, order |
| 637 | `Hollow` |  |
| 638 | `Defenders` |  |
| 638 | `Attackers` |  |
| 638 | `Besiegers` |  |
| 638 | `Guards` |  |
| 638 | `Hollow` |  |
| 643 | `Aim: drag` |  |
| 643 | `Fire Burst` |  |
| 643 | `Fire Burst %ds` |  |
| 650 | `Fire Burst` |  |
| 813 | `Defence` |  |
| 814 | `Range` |  |
| 817 | `Skill: %s.` | name |
| 822 | `Yours` |  |
| 822 | `Enemy` |  |
| 1064 | `Tap a unit to select it` |  |
| 1072 | `Selected: %s` | name |
| 1116 | `Select all` |  |
| 1117 | `Clear` |  |
| 1118 | `Fire Burst` |  |
| 1124 | `Restart` |  |
| 1125 | `World map` |  |
| 1127 | `Retreat` |  |
| 1131 | `Your army fights on its own. Your god's power button helps when it is ready.` |  |
| 1193 | `Your god` |  |
| 1193 | `Your god is not in this battle.` |  |
| 1194 | `Fire Burst` |  |
| 1195 | `Your god has fallen.` |  |
| 1199 | `Burns every enemy inside the circle. Tap the button, drag the circle over them, let go.` |  |
| 1201 | `Your god also uses it alone when it is ready; the button fires it early.` |  |
| 1216 | `Orders` |  |
| 1216 | `Tap a unit to select it, again for all of its kind.` |  |
| 1217 | `Then tap the ground to move there, or an enemy to attack it.` |  |
| 1217 | `Without orders your troops fight on their own.` |  |
| 1278 | `attack %+d%%` |  |
| 1278 | `damage taken %+d%%` |  |
| 1283 | `%.1f%% health back a second` |  |
| 1285 | `nobody can strike back for the first %d s` |  |
| 1288 | `Your army: %s.` | name |

### scripts/game/buildings.gd

| Line | String | Marks |
|---|---|---|
| 27 | `Sanctum` |  |
| 27 | `Core` |  |
| 28 | `The god's home. No building can rise above it, and your god needs it at level 5, 10, 15 and 20 to reach the next stage.` |  |
| 29 | `Walls` |  |
| 29 | `Core` |  |
| 30 | `Behind them your defenders take 2% less damage a level (up to 50%).` |  |
| 31 | `Watchtower` |  |
| 31 | `Core` |  |
| 32 | `Sees an attack 10 minutes before it arrives, plus 5 a level. Scouts ride 5% faster a level.` |  |
| 33 | `Farm` |  |
| 33 | `Economy` |  |
| 34 | `Produces Grain.` |  |
| 35 | `Lumber Camp` |  |
| 35 | `Economy` |  |
| 37 | `Produces Timber.` |  |
| 38 | `Storehouse` |  |
| 38 | `Economy` |  |
| 39 | `Protects resources from plunder: 1000 of each, plus 1500 a level.` |  |
| 40 | `Temple` |  |
| 40 | `Economy` |  |
| 42 | `Produces Faith; stores up to 12 hours.` |  |
| 43 | `Quarry` |  |
| 43 | `Economy` |  |
| 44 | `Produces Stone.` |  |
| 45 | `Market` |  |
| 45 | `Economy` |  |
| 46 | `Trade with allies. It does nothing yet: no other Keeper is your ally.` |  |
| 47 | `Mine` |  |
| 47 | `Economy` |  |
| 48 | `Produces Ore.` |  |
| 49 | `Barracks` |  |
| 49 | `Military` |  |
| 50 | `Trains infantry, 4% faster with each level after the first.` |  |
| 51 | `Archery Range` |  |
| 51 | `Military` |  |
| 52 | `Trains archers, 4% faster with each level after the first.` |  |
| 53 | `Hospital` |  |
| 53 | `Military` |  |
| 54 | `Beds for the wounded (15 a level). It heals them one by one for a quarter of their training cost, faster with each level.` |  |
| 55 | `War Camp` |  |
| 55 | `Military` |  |
| 56 | `Sets march size: 30 troops + 10 a level.` |  |
| 57 | `Stables` |  |
| 57 | `Military` |  |
| 58 | `Trains cavalry, 4% faster with each level after the first.` |  |
| 59 | `Rally Hall` |  |
| 59 | `Military` |  |
| 60 | `Marches together with allies. It does nothing yet: no other Keeper is your ally.` |  |
| 61 | `Siege Workshop` |  |
| 61 | `Military` |  |
| 62 | `Trains siege, 4% faster with each level after the first. A march with a tenth of its strength in siege breaks the walls of Passes, Gates and rival cities.` |  |
| 63 | `Forge` |  |
| 63 | `Military` |  |
| 64 | `Forges champion gear from Relics and Ore. A higher tier of gear every third level.` |  |
| 65 | `Academy` |  |
| 65 | `Knowledge` |  |
| 66 | `Research. A research can rise to half the Academy's level, rounded up, and no higher than your god's stage allows.` |  |
| 67 | `Embassy` |  |
| 67 | `Allies` |  |
| 68 | `Room for the troops of allies. It does nothing yet: no other Keeper is your ally.` |  |
| 69 | `Great Forge` |  |
| 69 | `Domain` |  |
| 71 | `Ember only. Your siege deals 5% more damage and breaks walls with fewer engines.` |  |
| 72 | `Storm Harbor` |  |
| 72 | `Domain` |  |
| 74 | `Tide only. All your marches move 10% faster.` |  |
| 75 | `Grove of Beasts` |  |
| 75 | `Domain` |  |
| 77 | `Verdant only. Your wounded heal free of charge and twice as fast.` |  |
| 78 | `Ossuary` |  |
| 78 | `Domain` |  |
| 80 | `Umbra only. Hides your numbers from scouts. It does nothing yet: no rival scouts you.` |  |
| 81 | `Hall of Law` |  |
| 81 | `Domain` |  |
| 83 | `Aurum only. Makes your help to allies worth more. It does nothing yet: no other Keeper is your ally.` |  |
| 138 | `Harvest Lore` |  |
| 138 | `Economy` |  |
| 138 | `+5% gathering` |  |
| 139 | `Masonry` |  |
| 139 | `Economy` |  |
| 139 | `+5% building and research speed` |  |
| 140 | `Husbandry` |  |
| 140 | `Economy` |  |
| 140 | `+5% city production` |  |
| 141 | `Drill` |  |
| 141 | `Military` |  |
| 141 | `+3% troop attack` |  |
| 142 | `Plate Armour` |  |
| 142 | `Military` |  |
| 142 | `3% less damage taken` |  |
| 143 | `Logistics` |  |
| 143 | `Military` |  |
| 143 | `+5 troops per march` |  |
| 144 | `Roads` |  |
| 144 | `Military` |  |
| 144 | `+4% march speed` |  |
| 145 | `Devotion` |  |
| 145 | `Divinity` |  |
| 145 | `+4% Faith` |  |
| 146 | `Litany` |  |
| 146 | `Divinity` |  |
| 146 | `Divine powers recharge 4% faster` |  |
| 147 | `Emberforged` |  |
| 147 | `Domain` |  |
| 147 | `+2% troop attack` |  |
| 148 | `Currents` |  |
| 148 | `Domain` |  |
| 148 | `+4% march speed` |  |
| 149 | `Deep Roots` |  |
| 149 | `Domain` |  |
| 149 | `+4% city production` |  |
| 150 | `Shroud` |  |
| 150 | `Domain` |  |
| 150 | `3% less damage taken` |  |
| 151 | `Gilded Law` |  |
| 151 | `Domain` |  |
| 151 | `+4% building speed` |  |

### scripts/game/champions.gd

| Line | String | Marks |
|---|---|---|
| 18 | `Battle-hardened` |  |
| 18 | `+5% attack for the whole march` |  |
| 19 | `Iron Will` |  |
| 19 | `+5% defence for the whole march` |  |
| 20 | `Legend` |  |
| 20 | `the skill fires twice as often` |  |
| 27 | `Weapon` |  |
| 27 | `Armour` |  |
| 27 | `Charm` |  |
| 28 | `+8% champion damage a tier` |  |
| 28 | `+10% champion health a tier` |  |
| 29 | `+2% attack for the whole march a tier` |  |
| 30 | `Iron` |  |
| 30 | `Steel` |  |
| 30 | `Emberforged` |  |
| 30 | `Godsteel` |  |
| 30 | `Divine` |  |
| 36 | `Field` |  |
| 36 | `Garrison` |  |
| 36 | `Gathering` |  |
| 39 | `Vanguard` |  |
| 39 | `+1% march attack` |  |
| 40 | `Bulwark` |  |
| 40 | `+1% march defence` |  |
| 41 | `Warlord` |  |
| 41 | `+4% champion damage` |  |
| 42 | `Swift Blade` |  |
| 42 | `skill comes 4% sooner` |  |
| 43 | `Stalwart` |  |
| 43 | `defenders take 2% less damage at home` |  |
| 44 | `Mender` |  |
| 44 | `+10% Hospital room` |  |
| 45 | `Sentinel` |  |
| 45 | `+2 minutes of attack warning` |  |
| 46 | `Quartermaster` |  |
| 46 | `+8% Storehouse protection` |  |
| 47 | `Forager` |  |
| 47 | `+2% gathering` |  |
| 48 | `Packmaster` |  |
| 48 | `+4% carried by gatherers` |  |
| 49 | `Pathfinder` |  |
| 49 | `+2% march speed` |  |
| 50 | `Steward` |  |
| 50 | `+2% city production` |  |

### scripts/game/divine.gd

| Line | String | Marks |
|---|---|---|
| 26 | `Meteor Brand` |  |
| 27 | `Brands a Hollow site: its garrison takes {0%}% more damage.` |  |
| 29 | `Warfire` |  |
| 30 | `Your troops get +{0%}% attack.` |  |
| 31 | `Cataclysm` |  |
| 32 | `A meteor storm: the Hollow in a {area}-tile radius lose {0%}% of their health.` |  |
| 34 | `Stormroad` |  |
| 35 | `Your marches move {0x} times as fast.` | plural |
| 37 | `Fogbank` |  |
| 38 | `Your armies arrive unseen: for the first {0} s of a fight nobody can strike back.` |  |
| 40 | `Tidal Surge` |  |
| 41 | `Floods an area: the Hollow inside move {0%}% slower and deal {1%}% less damage.` |  |
| 43 | `Overgrowth` |  |
| 44 | `Refills a resource field; your gatherers carry {0x} times as much from it.` | plural |
| 46 | `Thornwall` |  |
| 47 | `Your troops regain {0%}% of their health a second in battle.` |  |
| 50 | `+{0%}% Faith from everything, and your troops regain {1%}% of their health a second in battle.` |  |
| 52 | `Veilstep` |  |
| 53 | `Your next march slips through Hollow-held Passes, and for {mins} min your armies strike from the dark: for the first {0} s of a fight nobody can strike back.` |  |
| 54 | `Grave Call` |  |
| 55 | `Raises {0%}% of the troops you lost in your last battle (if it ended within the last {window} min).` |  |
| 57 | `Eclipse` |  |
| 58 | `Darkness over a {area}-tile radius: the Hollow there deal {0%}% less damage.` |  |
| 60 | `Sunward Shield` |  |
| 61 | `Your troops take {0%}% less damage.` |  |
| 63 | `Edict` |  |
| 64 | `+{0%}% resources gathered, +{0%}% training and building speed.` |  |
| 65 | `Judgment` |  |
| 66 | `A sun-lance on a Hollow site: knocks out {0%}% of its garrison (never its Guardian or Behemoth).` |  |
| 77 | `Warbrand` |  |
| 77 | `+{0%}% troop attack in battle` |  |
| 78 | `Forgeheart` |  |
| 78 | `your army eats {0%}% less Grain, and troops cost {1%}% less Ore` |  |
| 79 | `Flameborn` |  |
| 79 | `a burning-knight body; your god deals +{0%}% damage` |  |
| 80 | `Kilnwalker` |  |
| 80 | `a forge-giant body with the most health of all; where your god fights, {0%}% of any walls fall` |  |
| 81 | `Pyrelord` |  |
| 81 | `Meteor Brand also burns the garrison: -{0%}% health` |  |
| 82 | `Ashcaller` |  |
| 82 | `+{0%}% Faith from lairs, Behemoths and every place you take` |  |
| 83 | `Cataclysm reaches 3 tiles instead of 2 and burns {0%}% of their health` |  |
| 84 | `Worldsmith` |  |
| 84 | `for {mins} min after Cataclysm, your troops take {0%}% less damage` |  |
| 86 | `Wavecaller` |  |
| 86 | `+{0%}% march speed, your archers deal {1%}% more damage, and a siege you break pays {2%}% more Dominion` |  |
| 87 | `Pearlkeeper` |  |
| 87 | `+{0%}% gathering, +{1%}% city production` |  |
| 88 | `Leviathan` |  |
| 88 | `a sea-serpent body with more health than most; your god's march moves {0%}% faster` |  |
| 89 | `Tempest` |  |
| 89 | `a storm-spirit body that fights from afar; divine powers recharge {0%}% faster` |  |
| 90 | `Undertow` |  |
| 90 | `under Stormroad the enemies you fight deal {1%}% less damage and move {0%}% slower` |  |
| 91 | `Maelstrom` |  |
| 91 | `Fogbank lasts twice as long, and hides your armies for the first {0} s of a fight` |  |
| 92 | `Deepcrown` |  |
| 92 | `Tidal Surge covers 5 x 5 tiles instead of 3 x 3 and drowns {0%}% of their health` |  |
| 93 | `Skyrender` |  |
| 93 | `Tidal Surge also makes the Hollow there deal {0%}% less damage on top` |  |
| 95 | `Harvestheart` |  |
| 95 | `+{0%}% resources gathered, +{1%}% city production` |  |
| 96 | `Beastfriend` |  |
| 96 | `+{0%}% cavalry health` |  |
| 97 | `Elderwood` |  |
| 97 | `a great-tree body; your god takes {0%}% less damage` |  |
| 98 | `Huntmother` |  |
| 98 | `a stag-beast body; your god deals +{0%}% damage to the Hollow` |  |
| 99 | `Bloomward` |  |
| 99 | `Thornwall heals twice as fast` |  |
| 100 | `Wildbloom` |  |
| 100 | `while Overgrowth lasts, +{0%}% resources gathered from every field` |  |
| 101 | `the World-Tree lasts twice as long` |  |
| 102 | `Green Crown` |  |
| 102 | `while the World-Tree stands, your troops deal +{0%}% damage` |  |
| 104 | `Gravekeeper` |  |
| 104 | `{0%}% of the troops you lose on a march walk home with it` |  |
| 105 | `Whisperer` |  |
| 105 | `your enemies notice you late: they stand unaware for {0} s` |  |
| 106 | `Reaper` |  |
| 106 | `a hooded reaper body; your god deals +{0%}% damage` |  |
| 107 | `Wraithlord` |  |
| 107 | `a ghost-king body; at the first blow your god fades, and for {0} s nothing can harm him` |  |
| 108 | `Soulbinder` |  |
| 108 | `Grave Call raises {0%}% instead of 20%` |  |
| 109 | `Nightveil` |  |
| 109 | `Veilstep covers two marches, and nobody can strike back for {0} s` |  |
| 110 | `Endless Night` |  |
| 110 | `Eclipse lasts half as long again, and the Hollow in it deal {0%}% less damage` |  |
| 111 | `Deathless` |  |
| 111 | `during Eclipse, {0%}% of the troops you lose on a march walk home with it` |  |
| 113 | `Magistrate` |  |
| 113 | `+{0%}% training speed, +{1%}% building speed` |  |
| 114 | `Shieldbearer` |  |
| 114 | `+{0%}% infantry defence` |  |
| 115 | `Sunknight` |  |
| 115 | `a golden-knight body; your god takes {0%}% less damage` |  |
| 116 | `Radiant` |  |
| 116 | `a winged sun-spirit body that fights from afar; your troops get +{0%}% attack` |  |
| 117 | `Arbiter` |  |
| 117 | `Edict also gives +{0%}% Faith` |  |
| 118 | `Bulwark` |  |
| 118 | `Sunward Shield lasts half as long again and keeps off {0%}%` |  |
| 119 | `Dawnbringer` |  |
| 119 | `while Judgment lasts, your army heals {0%}% in each battle, once it is hurt` |  |
| 120 | `Highsun` |  |
| 120 | `Judgment knocks out {0%}% instead of 10%` |  |

### scripts/game/events.gd

| Line | String | Marks |
|---|---|---|
| 9 | `Builder's Rite` |  |
| 9 | `{build} points for every build or upgrade you start, {research} for a research.` | plural |
| 11 | `Hunter's Rite` |  |
| 11 | `{hunt} points for every battle you win on the world map, {capture} for a Pass or shrine.` | plural |
| 13 | `Faith Festival` |  |
| 13 | `1 point for every 10 Faith you earn today.` |  |
| 15 | `War Rite` |  |
| 15 | `{defend} points for a city defended, {capture} for a Pass or shrine, {hunt} for any other battle won on the world map. A rival lord adds {lord_win}, a champion in the lead {champion_win}. The Behemoth pays half as much loot again.` | plural |

### scripts/game/game_state.gd

| Line | String | Marks |
|---|---|---|
| 428 | `spent other` |  |
| 540 | `Event rewards` |  |
| 540 | `You reached these rewards in the last event and did not claim them.` |  |
| 695 | `Your domain's colour` |  |
| 695 | `Crimson` |  |
| 695 | `Azure` |  |
| 696 | `Ascended gold` |  |
| 856 | `%s attacks your city` | name |
| 919 | `%s came while you were away. Your city held.` | name |
| 919 | `%s came to your walls. Your city held.` | name |
| 921 | `%s came while you were away and broke through.` | name |
| 921 | `%s came to your walls and broke through.` | name |
| 927 | `Troops struck down: %d. The Hospital took in as many as it had beds for.` |  |
| 929 | `They took what the Storehouse could not hide. Your god is Wounded for %d hours: half the Faith, no powers.` |  |
| 930 | `Defence report: %s` | name |
| 1058 | `An Outer Pass` |  |
| 1058 | `An Inner Pass` |  |
| 1058 | `A shrine` |  |
| 1058 | `A Gate` |  |
| 1058 | `The Heart` |  |
| 1063 | `Taken by: %s.` | name |
| 1068 | `%s  -  taken by: %s` | name, order |
| 1075 | `Land lost` |  |
| 1075 | `What was taken from you today. March back and take it again.` |  |
| 1093 | `%s of the %s` | name, order |
| 1094 | `The %s ends` | name |
| 1094 | `Your title: %s.` | name |
| 1140 | `Choose another champion than your lead.` |  |
| 1142 | `Your second champion is away with a march.` |  |
| 1151 | `Recruit first.` |  |
| 1155 | `No talent points (one a level from level %d).` |  |
| 1157 | `Highest rank.` |  |
| 1166 | `Nothing to reset.` |  |
| 1168 | `Needs %d Ichor.` |  |
| 1196 | `Already in your service.` |  |
| 1199 | `Needs %d [Sigil\|Sigils].` |  |
| 1210 | `Recruit first.` |  |
| 1212 | `Five stars.` |  |
| 1215 | `Needs %d [Sigil\|Sigils].` |  |
| 1225 | `Recruit first.` |  |
| 1228 | `Highest tier.` |  |
| 1230 | `Needs Forge level %d.` |  |
| 1233 | `Needs %d Relics and %d Ore.` | order |
| 1252 | `build:` |  |
| 1266 | `build:` |  |
| 1298 | `Nothing to finish.` |  |
| 1301 | `Not enough Ichor (%d needed).` |  |
| 1303 | `The weekly limit of 48 hours of finishing with Ichor is reached.` |  |
| 1385 | `spent training` |  |
| 1817 | `Day %d  \u00b7  %s  \u00b7  %d [troop\|troops] at home` | name, order |
| 2219 | `Highest rank.` |  |
| 2221 | `Ranks open at Ascendant.` |  |
| 2223 | `Not your god's power.` |  |
| 2225 | `Needs %d Faith.` |  |
| 2234 | `spent power ranks` |  |
| 2244 | `%s wakes at %s.` | name, order |
| 2246 | `Your god is Wounded and cannot cast.` |  |
| 2248 | `%s is recharging.` | name |
| 2258 | `No battle ended in the last %d minutes.` | plural |
| 2274 | `Nobody fell in your last battle.` |  |
| 2349 | `%s only` | name |
| 2351 | `Opens at %s` | name |
| 2354 | `Highest level` |  |
| 2356 | `Next stage first (%s)` | name |
| 2358 | `Raise the Sanctum first` |  |
| 2360 | `Building` |  |
| 2362 | `All builders busy` |  |
| 2364 | `Not enough resources` |  |
| 2373 | `spent building` |  |
| 2390 | `%s only` | name |
| 2392 | `Build the Academy` |  |
| 2395 | `Highest level` |  |
| 2397 | `Needs Academy %d and %s` | name, order |
| 2399 | `Researching` |  |
| 2401 | `Not enough resources` |  |
| 2410 | `spent research` |  |
| 2457 | `city production` |  |
| 2495 | `spent healing` |  |

### scripts/game/hollow_kin.gd

| Line | String | Marks |
|---|---|---|
| 13 | `Frenzied` |  |
| 13 | `they strike a fifth harder and have a tenth less health; loot +5%` |  |
| 14 | `Stone-shelled` |  |
| 14 | `a quarter more health and slower feet; loot +15%` |  |
| 15 | `Starving` |  |
| 15 | `a fifth less health and a tenth less damage; loot -20%` |  |
| 16 | `Gilded` |  |
| 16 | `a tenth more health; loot +30%` |  |
| 17 | `Swift` |  |
| 17 | `30% faster on their feet and a tenth harder; loot +5%` |  |
| 18 | `Dreaming` |  |
| 18 | `half asleep: they take 15% more damage; loot -10%` |  |
| 29 | `Old Gristle` |  |
| 29 | `mother of a thousand Husks` |  |
| 29 | `Hollow Tom` |  |
| 29 | `who still wears his farmer's hat` |  |
| 30 | `who ate a quarry` |  |
| 30 | `the Pale Queen` |  |
| 30 | `who sleeps under the fields` |  |
| 31 | `first of the ash wings` |  |
| 31 | `Mother Carrion` |  |
| 31 | `who never lands` |  |
| 32 | `Ser Vantor` |  |
| 32 | `who keeps an oath to nobody` |  |
| 32 | `the Black Warden` |  |
| 32 | `who once guarded a god` |  |
| 33 | `the Sleepless One` |  |
| 33 | `who weaves your worst night` |  |
| 33 | `Lady Murmur` |  |
| 33 | `who sings in empty houses` |  |
| 126 | `A %s brood today: %s.` | name, order |
| 129 | `Led by %s, %s: one of the %s, as strong as %d more of them. Beat it for Sigils, Relics and Ichor.` | name, order |
| 139 | `A %s brood: %s.` | name, order |
| 142 | `%s leads them.` | name |

### scripts/game/lore.gd

| Line | String | Marks |
|---|---|---|
| 7 | `The myth` |  |
| 7 | `The gods` |  |
| 7 | `The Hollow` |  |
| 7 | `Ruin tablets` |  |
| 7 | `Sagas` |  |
| 7 | `The Ages` |  |
| 7 | `The alliances` |  |
| 9 | `The myth` |  |
| 9 | `Vael the Maker` |  |
| 10 | `Before the gods we know, there was one. The world of Vael was his body: the mountains his bones, the rivers his veins, the island his open hand. Five younger gods served him, and he gave them the world to tend.` |  |
| 12 | `The myth` |  |
| 12 | `The Sundering` |  |
| 13 | `The five grew hungry for the Maker's power and killed him together. Then they turned on each other. Their war burned for a hundred years, and when it ended, none of them was left alive.` |  |
| 15 | `The myth` |  |
| 15 | `The seeds` |  |
| 16 | `As each god died, its power hardened into seeds that scattered over the land and slept. A thousand years later they are waking, and each one chooses a ruler to carry it.` |  |
| 18 | `The myth` |  |
| 18 | `The Age of Keepers` |  |
| 19 | `Those the seeds choose are called Keepers. When a Keeper's god drinks from the Godwell, that Keeper is the Maker for one Age. Then the Godwell sleeps, the gods are seeds again, and the race starts over.` |  |
| 21 | `The myth` |  |
| 21 | `The Godwell` |  |
| 22 | `The Maker's heart sank into the earth at the centre of the island and became the Godwell. Six Gates ring it. It answers the one who holds Gates and Heart the longest, not the one who grabs them last.` |  |
| 24 | `The gods` |  |
| 24 | `Kharzul, the Burning Hand` |  |
| 25 | `The smith of the five. He made the others' weapons, and the knife that killed the Maker. His seed is warm to the touch and hums like a bellows. He rewards those who strike first.` |  |
| 27 | `The gods` |  |
| 27 | `Merrowen, the Drowned Crown` |  |
| 28 | `Queen of every shore, she drowned in her own flood on the last day of the war. Her seed is cold and tastes of salt. Her Keepers arrive early and strike from far away.` |  |
| 30 | `The gods` |  |
| 30 | `Sylvara, Mother of Roots` |  |
| 31 | `She grew the forests over the Maker's bones and wept when they burned. Her seed sprouts wherever it rests. Her Keepers heal, harvest and outlast.` |  |
| 33 | `The gods` |  |
| 33 | `Nocthis, the Last Whisper` |  |
| 34 | `The keeper of secrets, who knew the Maker could die before anyone else. His seed casts no shadow. His Keepers strike from the dark and call back the fallen.` |  |
| 36 | `The gods` |  |
| 36 | `Solenne, the Lawgiver` |  |
| 37 | `She wrote the laws the others broke, and she was the last to fall. Her seed shines like noon. Her Keepers hold the line and lift everyone around them.` |  |
| 39 | `The Hollow` |  |
| 39 | `The Hollow` |  |
| 40 | `When the Maker died, his dreams rotted into the Hollow: husks of stone and shadow that hunger for divine power. Growing gods draw them, and once an Age they rise all together: the Hollow Tide.` |  |
| 42 | `The Hollow` |  |
| 42 | `Husks` |  |
| 43 | `A shell of stone with nothing inside but hunger. One Husk is weak. There is never one Husk.` |  |
| 44 | `The Hollow` |  |
| 44 | `Stonegrubs` |  |
| 45 | `Slow burrowers that eat through rock and carry the stone in their bellies. Beat one and the stone is yours.` |  |
| 47 | `The Hollow` |  |
| 47 | `Rotwings` |  |
| 48 | `Fliers of the Heartlands that dive on archers first. Some say they were the Maker's dreams of birds.` |  |
| 50 | `The Hollow` |  |
| 50 | `Hollow Knights` |  |
| 51 | `Armour with no one inside, still keeping the oaths of a war a thousand years old.` |  |
| 52 | `The Hollow` |  |
| 52 | `Dreamweavers` |  |
| 53 | `They hang back and hum, and the soldiers who hear it swing as if half asleep. Kill them first.` |  |
| 54 | `The Hollow` |  |
| 54 | `The Pass Guardians` |  |
| 55 | `Giants grown into the mountain walls. Nobody posted them at the Passes. The Maker once dreamed that the inner lands stayed closed, and they are still dreaming it for him.` |  |
| 57 | `The Hollow` |  |
| 57 | `The Tidelords` |  |
| 58 | `They squat in the old shrines and wear the crowns of the Keepers they have beaten. There are a lot of crowns.` |  |
| 60 | `The Hollow` |  |
| 60 | `Ashmaw, Behemoth` |  |
| 61 | `A furnace that walks. It ate a forge-city of Kharzul's and has burned ever since.` |  |
| 62 | `The Hollow` |  |
| 62 | `The Drowned Choir, Behemoth` |  |
| 63 | `A hundred voices singing under one shell of coral. The song makes soldiers drop their weapons.` |  |
| 64 | `The Hollow` |  |
| 64 | `Rotroot, Behemoth` |  |
| 65 | `A forest of Sylvara's that died standing and got up again.` |  |
| 66 | `The Hollow` |  |
| 66 | `The Bone Bell, Behemoth` |  |
| 67 | `Each time it tolls, something that was dead remembers how to move.` |  |
| 68 | `The Hollow` |  |
| 68 | `The Gilded Tyrant, Behemoth` |  |
| 69 | `A statue of Solenne that the Hollow filled. It still hands down judgements. It has never found anyone innocent.` |  |
| 70 | `Ruin tablets` |  |
| 70 | `First tablet: the oath` |  |
| 71 | `“We five swore to tend the Maker's body as he tended us. Kharzul swore first. Kharzul broke it ` | glue |
| 73 | `Ruin tablets` |  |
| 73 | `Second tablet: the knife` |  |
| 74 | `“The knife was forged in the Burning Hand, cooled in the Drowned Crown's sea, hidden in the Mother's roots, carried in the Last Whisper's shadow and blessed by the Lawgiver's light.”` |  |
| 76 | `Ruin tablets` |  |
| 76 | `Third tablet: the heart` |  |
| 77 | `“His heart did not die. It fell, and where it fell the ground opened, and the ground has not closed since.”` |  |
| 79 | `Ruin tablets` |  |
| 79 | `Fourth tablet: the dreams` |  |
| 80 | `“The Maker dreamed while he died, and his dreams did not stop when he did. They walk now. They want back what was taken.”` |  |
| 82 | `Ruin tablets` |  |
| 82 | `Fifth tablet: the last god` |  |
| 83 | `“Solenne fell last. With her last breath she wrote a law the world still keeps: no god shall rule Vael for longer than one Age.”` |  |
| 85 | `Ruin tablets` |  |
| 85 | `Sixth tablet: the Keepers` |  |
| 86 | `“The seeds will choose mortals, because a mortal cannot keep a god forever. That is the mercy, and that is the war.”` |  |
| 88 | `Sagas` |  |
| 88 | `The Burning Hand` |  |
| 89 | `Kharzul was the smith of the five. He made the first hammer from his own finger bone, and the first fire from his anger. The Keeper who carried his seed to the end heard him laugh, once, like a furnace door opening.` |  |
| 91 | `Sagas` |  |
| 91 | `The Drowned Crown` |  |
| 92 | `Merrowen wore a crown of salt that the sea took back every night. She never minded: every morning she made a new one. The Keeper who raised her learned why. A tide that keeps nothing can lose nothing.` |  |
| 94 | `Sagas` |  |
| 94 | `The Mother of Roots` |  |
| 95 | `Sylvara planted the island's first forest with seeds she carried in her mouth. When the gods went to war she wept into the soil, and the grain that grew there feeds the island still.` |  |
| 97 | `Sagas` |  |
| 97 | `The Last Whisper` |  |
| 98 | `Nocthis spoke last at every council of the gods, and quietest. They say every word he whispered is still somewhere in the dark of the island, waiting for someone to listen.` |  |
| 100 | `Sagas` |  |
| 100 | `The Lawgiver` |  |
| 101 | `Solenne wrote the first law on a sheet of gold, and the second on the back of the first. When she ran out of gold she wrote on her own hands. The Keeper who finished her saga found the writing still warm.` |  |
| 106 | `The Ages` |  |
| 106 | `The Age of Plenty` |  |
| 107 | `Every turn of the Ages begins with Plenty, the chroniclers say, because the Maker's body has rested while the Godwell slept. The ruins count more harvests than anyone can read, in tally marks scratched along their walls.` |  |
| 109 | `The Ages` |  |
| 109 | `The Age of Ash` |  |
| 110 | `Ash is what is left of the last Age's fires. It falls warm on the old battlefields, and people pray harder under it. Some Keepers think it is the Maker's own ash, still settling a thousand years after the Sundering.` |  |
| 112 | `The Ages` |  |
| 112 | `The Age of Storms` |  |
| 113 | `In an Age of Storms the sky remembers the gods' war. Lightning walks where they fought, and the seeds drink it: divine powers come back sooner in the charged air.` |  |
| 115 | `The Ages` |  |
| 115 | `The Age of Iron` |  |
| 116 | `The mountains open their veins in an Age of Iron. Every lord becomes a smith and every smith a lord. The soldiers of this Age are hard to kill, and harder to forget.` |  |
| 118 | `The Ages` |  |
| 118 | `The Age of the Hunt` |  |
| 119 | `In the Age of the Hunt the Hollow breed fastest, as if the Maker were dreaming harder. The great hunters of the island all come from Ages like this one. So do most of its graves.` |  |
| 121 | `The Ages` |  |
| 121 | `The Godwell Crown` |  |
| 122 | `Nobody forged it. On the Last Night of every Age a ring of light gathers over the Heart and settles on whoever holds it when the day ends. Those who wore it say it weighs nothing, and is hard to forget.` |  |
| 124 | `The alliances` |  |
| 124 | `The Iron Covenant` |  |
| 125 | `Miners and soldiers of the mountain roads, led by Marshal Varga Ironvow. Their motto: What we take, we keep. They are always the first to declare war, and they write as if every letter were an order.` |  |
| 127 | `The alliances` |  |
| 127 | `House of the Drowned Moon` |  |
| 128 | `An old house of the southern shore, ruled by Lady Ondine Moonmere. Their motto: The moon forgets no debt. They would rather sign a truce than win a battle, and they write down every price they are ever paid.` |  |
| 130 | `The alliances` |  |
| 130 | `The Thornbound` |  |
| 131 | `Caravan masters who became robbers, or robbers who became caravan masters; nobody remembers which. Grell Thornhand leads them. Their motto: Every road pays the thorn. Their wagons are on every road, and so are their ambushes.` |  |
| 133 | `The Hollow` |  |
| 133 | `The Hollow surge` |  |
| 134 | `The surges keep no season. The tablets say the Maker turns in his sleep under the island, and wherever he turns, his dreams spill over.` |  |
| 136 | `The Hollow` |  |
| 136 | `Why Behemoths walk` |  |
| 137 | `A Behemoth leaves its lair when it smells a seed growing. It is not hunting you. It is looking for the god it remembers, and it does not like what it finds.` |  |
| 139 | `The Hollow` |  |
| 139 | `The deep vaults` |  |
| 140 | `Under every ruin lies the house's oldest room, where the gods kept what they could not bear to look at. The Hollow nest there, close to the warmth of old secrets.` |  |
| 142 | `The Hollow` |  |
| 142 | `Ashmaw: the forge-city` |  |
| 143 | `The city Ashmaw ate was Anvilhold, where Kharzul forged the knife that killed the Maker. Its fires never went out. They went into Ashmaw, and smiths who fought it say it hums like a bellows.` |  |
| 145 | `The Hollow` |  |
| 145 | `The Drowned Choir: the court` |  |
| 146 | `The hundred voices are Merrowen's court, drowned in her own flood on the last day of the war. They still sing the songs she liked best. They do not know she is listening.` |  |
| 148 | `The Hollow` |  |
| 148 | `Rotroot: the hidden knife` |  |
| 149 | `Rotroot grew where Sylvara hid the knife. The roots drank the Maker's blood from the blade, and the forest that grew there dreamed his dreams until it stood up.` |  |
| 151 | `The Hollow` |  |
| 151 | `The Bone Bell: the secret` |  |
| 152 | `It was cast from the bones of the first to die in the Sundering. Every toll is a secret, and Nocthis says that every one of them was his.` |  |
| 154 | `The Hollow` |  |
| 154 | `The Gilded Tyrant: the law` |  |
| 155 | `Its judgements are Solenne's own laws, read without mercy. Her scholars have written down all it says. Every word is a law she wrote; none is one she would have kept that way.` |  |
| 164 | `...warm... I am warm again. Feed me.` | voiced |
| 164 | `I stand. Give me a hammer and a road, Keeper.` | voiced |
| 165 | `The forges of the island remember my name. Make them say it louder.` | voiced |
| 166 | `Kharzul burns again. Take me to the Godwell, and I will melt its Gates.` | voiced |
| 167 | `...the tide... is turning...` | voiced |
| 167 | `I rise from the deep. Every shore is ours to reach.` | voiced |
| 168 | `The storms answer me now. Point, and they will break your enemies.` | voiced |
| 169 | `Merrowen wears her crown again. The Godwell is only one more shore.` | voiced |
| 170 | `...roots... I feel the soil...` | voiced |
| 170 | `I walk. The beasts walk with me.` | voiced |
| 171 | `The forests lean toward us as we pass. Let them grow over the wars of the old gods.` | voiced |
| 172 | `Sylvara blooms. Carry me to the Godwell, and the island will be green from shore to Heart.` | voiced |
| 173 | `...I hear you, Keeper...` | voiced |
| 173 | `I have a shape again. Shadows bend around it.` | voiced |
| 174 | `Every secret on this island has started whispering to me.` | voiced |
| 175 | `Nocthis is the last voice you will ever need. The Godwell is listening.` | voiced |
| 176 | `...light... order...` | voiced |
| 176 | `I stand, and the law stands with me.` | voiced |
| 177 | `The cities kneel when I pass. Not from fear: from order.` | voiced |
| 178 | `Solenne rules again. The Godwell will keep my law for an Age.` | voiced |
| 189 | `[whispers] ...Keeper... the fire... feed the fire...` | voiced |
| 190 | `[proud] Keeper. My forges are hungry, and so am I.` | voiced |
| 191 | `[laughs] Ash and ember! Who else wants to burn?` | voiced |
| 192 | `[growls] We fall back. Remember their faces, Keeper. We come back hotter.` | voiced |
| 193 | `[shouting] Feel the Burning Hand!` | voiced |
| 194 | `Yes... I feel it in my coals. I am changing.` | voiced |
| 195 | `Open the gates. Kharzul marches!` | voiced |
| 196 | `[proud] A brand for every hand. Let them fear our fire!` | voiced |
| 197 | `My heart is a forge now. It wastes nothing.` | voiced |
| 198 | `[growls] I will leave my brand on them, and the brand will not go out.` | voiced |
| 199 | `Every ash is a prayer, Keeper. I hear them all.` | voiced |
| 200 | `[dramatically] I have swallowed a sun. Watch the sky fall!` | voiced |
| 201 | `I broke the world once. Now I will hammer it whole.` | voiced |
| 202 | `My blade is hot, Keeper. Point it at someone.` | voiced |
| 203 | `[laughs] My sword still glows! Who is next?` | voiced |
| 204 | `Follow the burning sword!` | voiced |
| 205 | `[slowly] The kiln is lit. My fists are ready, Keeper.` | voiced |
| 206 | `[chuckles] They built it of stone. I have eaten harder stone.` | voiced |
| 207 | `[slowly] One step. One wall. Then the next.` | voiced |
| 208 | `[proud] A new wall, a new roof. My coals like the sound of hammers.` | voiced |
| 209 | `[growls] Do you smell that? Something is coming that does not know us yet.` | voiced |
| 210 | `[laughs] They came for our fire, and they got it!` | voiced |
| 211 | `[growls] They robbed my hearth. I have counted every coin they owe us.` | voiced |
| 212 | `You are quiet, Keeper. Quiet fires burn the longest.` | voiced |
| 213 | `I dreamed of the Maker again. His bones made excellent charcoal.` | voiced |
| 214 | `[chuckles] Your smiths hit like children. Good. Children learn.` | voiced |
| 215 | `[sighs] A god should not be bored, Keeper. Find me a war.` | voiced |
| 216 | `[proud] The shrines are open. Let us go and light every one of them.` | voiced |
| 217 | `[growls] The Hollow is rising. Cold things, hungry things. Stoke the fires.` | voiced |
| 218 | `[shouting] The Godwell is in sight! Burn a road to it!` | voiced |
| 219 | `[calm] The Age is ending. Even embers must rest before the next fire.` | voiced |
| 220 | `[growls] Another god takes the Age. Remember the name, Keeper. Next Age, we burn it.` | voiced |
| 222 | `[whispers] ...little Keeper... can you hear the waves...?` | voiced |
| 223 | `[mischievously] Still on dry land, Keeper? How dull. Let's go somewhere.` | voiced |
| 224 | `[laughs] Swept away! Did you see them run from the water?` | voiced |
| 225 | `[sighs] The tide goes out. It always comes back, darling.` | voiced |
| 226 | `[excited] Rise, waters! Take them!` | voiced |
| 227 | `[curious] Ooh, a new shape. I do love a change of current.` | voiced |
| 228 | `Every road is a river if you walk it with me.` | voiced |
| 229 | `[excited] The waves know your soldiers' names now. Run with them!` | voiced |
| 230 | `[mischievously] Pearls, darling. The sea keeps the best things for us.` | voiced |
| 231 | `[softly] Let them walk. I will pull at their ankles.` | voiced |
| 232 | `Round and round in the fog. They will never find the way out.` | voiced |
| 233 | `[dramatically] The deep has crowned me. Let the whole shore drown!` | voiced |
| 234 | `[laughs] Why stop at the sea? I have torn open the sky!` | voiced |
| 235 | `[playfully] Mind my tail, Keeper. It goes all the way round your harbor.` | voiced |
| 236 | `[laughs] One coil, and they all went quiet.` | voiced |
| 237 | `Keep up, little ones. I swim fast, even on grass.` | voiced |
| 238 | `Can you smell the rain, Keeper? That is me, being patient.` | voiced |
| 239 | `[excited] Did you hear that thunder? I was laughing!` | voiced |
| 240 | `[excited] Storm's coming. Oh wait, it's us!` | voiced |
| 241 | `[curious] Ooh, you built something! Is there a pool in it?` | voiced |
| 242 | `[excited] Visitors, Keeper! The rude kind. They did not even knock.` | voiced |
| 243 | `[laughs] They broke on our walls like little waves.` | voiced |
| 244 | `[sighs] They took our pretty things. Never mind. I know where they sleep.` | voiced |
| 245 | `[mischievously] I put a fish in your fountain. You're welcome.` | voiced |
| 246 | `Listen. Even this far from shore, the well water hums my name.` | voiced |
| 247 | `[playfully] Must you always stare at maps? Come and stare at the rain.` | voiced |
| 248 | `[softly] I was an ocean once, you know. Being small is strange.` | voiced |
| 249 | `[excited] The shrines are waking! First one there gets wet!` | voiced |
| 250 | `[whispers] Something hollow is swimming underneath us. I don't like it, darling.` | voiced |
| 251 | `[dramatically] The Godwell is the deepest water there is. I want it.` | voiced |
| 252 | `[softly] The Age runs out with the tide. Say goodbye nicely, Keeper.` | voiced |
| 253 | `[sighs] Someone else drank from the Godwell this time. The tide will turn, darling.` | voiced |
| 255 | `[whispers] ...rest, Keeper... the roots are listening...` | voiced |
| 256 | `[warmly] Be still a moment, Keeper. Everything that grows, grows slowly.` | voiced |
| 257 | `The field is ours. Tend the wounded first.` | voiced |
| 258 | `[softly] Fall back. A seed that waits is not a seed that loses.` | voiced |
| 259 | `Roots, rise and hold!` | voiced |
| 260 | `[warmly] New branches... I can shelter more of you now.` | voiced |
| 261 | `Walk with me. The forest will keep us safe.` | voiced |
| 262 | `[warmly] Every field will give a little more. Take only what you need.` | voiced |
| 263 | `The horses trust you now, Keeper. Be worthy of it.` | voiced |
| 264 | `My thorns have learned to heal, as well as hurt.` | voiced |
| 265 | `[softly] Let it grow wild. The wild is generous.` | voiced |
| 266 | `[dramatically] My roots have found the bones of the world. I will not be moved.` | voiced |
| 267 | `A crown of leaves. It is lighter than gold, and it lives.` | voiced |
| 268 | `[slowly] A bird has nested on my shoulder. Speak softly, Keeper.` | voiced |
| 269 | `[slowly] The storm has passed. The old tree still stands.` | voiced |
| 270 | `[slowly] Make way. The forest is walking.` | voiced |
| 271 | `The herd is restless, Keeper. There is Hollow on the wind.` | voiced |
| 272 | `The hunt is over. Thank the ones we took.` | voiced |
| 273 | `[whispers] Quiet now. We have their scent.` | voiced |
| 274 | `[warmly] Well built. Leave a little earth around it, for the flowers.` | voiced |
| 275 | `The birds have gone silent, Keeper. An army is near.` | voiced |
| 276 | `[warmly] We bent, and we did not break. Well done, all of you.` | voiced |
| 277 | `[softly] They took the harvest, but not the field. We will sow again.` | voiced |
| 278 | `[softly] There is moss on your northern wall. Please let it stay.` | voiced |
| 279 | `Your people sing while they work. It helps the barley, did you know?` | voiced |
| 280 | `[warmly] Have you eaten today, Keeper? Even roots must drink.` | voiced |
| 281 | `I remember when this city was one seed and a worried face.` | voiced |
| 282 | `The old shrines are open. Let us bring them back to life.` | voiced |
| 283 | `[whispers] The soil is afraid. The Hollow is coming up from below.` | voiced |
| 284 | `[dramatically] The Godwell waits. It has been thirsty for a gentle hand.` | voiced |
| 285 | `[softly] Autumn comes for every Age. Let it fall. I will keep the seeds.` | voiced |
| 286 | `[softly] The Age was not ours. Bury the seeds deep, Keeper. Spring remembers.` | voiced |
| 288 | `[whispers] ...I see you, Keeper... I see everything...` | voiced |
| 289 | `[softly] You came back. Good. I have secrets to share.` | voiced |
| 290 | `[chuckles] They never saw us. They never do.` | voiced |
| 291 | `Let them think they won. Shadows are patient.` | voiced |
| 292 | `[whispers] Darkness... take them.` | voiced |
| 293 | `Another face beneath the hood. They will never know which one is mine.` | voiced |
| 294 | `[softly] We move at dusk. Quietly, Keeper.` | voiced |
| 295 | `[softly] Not all of your dead wish to stay dead. I left the door open.` | voiced |
| 296 | `[whispers] I told their watchmen a bedtime story. They are sleeping.` | voiced |
| 297 | `[softly] I have tied their souls with a better knot.` | voiced |
| 298 | `Two armies beneath one veil. How crowded the dark has become.` | voiced |
| 299 | `[dramatically] The sun asked to come back. I said no.` | voiced |
| 300 | `Death came for your soldiers, Keeper. I sent her home.` | voiced |
| 301 | `My scythe is clean, Keeper. I dislike it clean.` | voiced |
| 302 | `[chuckles] A fine harvest. And so early in the season.` | voiced |
| 303 | `[softly] I only need to visit them once.` | voiced |
| 304 | `[softly] I sat on a throne once. This city is a better one.` | voiced |
| 305 | `They bowed at the end. Everyone bows at the end.` | voiced |
| 306 | `[whispers] They will see the king when it is too late.` | voiced |
| 307 | `[softly] A new building. And such lovely dark corners in it.` | voiced |
| 308 | `[whispers] They are marching on us, Keeper. They think we don't know.` | voiced |
| 309 | `[chuckles] They left in such a hurry. They forgot their shadows.` | voiced |
| 310 | `Let them carry our gold. It will be easier to follow them home.` | voiced |
| 311 | `[whispers] Your cook is in love with the gatekeeper. I tell you everything.` | voiced |
| 312 | `[softly] Don't light that lamp on my account. I prefer you as a silhouette.` | voiced |
| 313 | `I have played chess with the dead all morning. They are very patient.` | voiced |
| 314 | `[chuckles] Somebody out there dreams of killing you. I gave him a worse dream.` | voiced |
| 315 | `[softly] The shrines have opened their eyes. Let us close everyone else's.` | voiced |
| 316 | `The Hollow is not darkness, Keeper. It is what is left when darkness leaves.` | voiced |
| 317 | `[dramatically] The Godwell casts no shadow. I intend to give it mine.` | voiced |
| 318 | `[whispers] The Age is closing its eyes. Sleep well. I will be under the bed.` | voiced |
| 319 | `[whispers] They wear the crown now. Let them. Crowns shine so nicely in the dark.` | voiced |
| 321 | `[whispers] ...order... light... rise, Keeper...` | voiced |
| 322 | `Keeper. The law does not rest, and neither shall we.` | voiced |
| 323 | `Justice is done. Let the record show it.` | voiced |
| 324 | `We yield the field, not the law. We will return.` | voiced |
| 325 | `[dramatically] By the light of Solenne: judgment!` | voiced |
| 326 | `A new mantle of the law. I accept it.` | voiced |
| 327 | `Forward, in good order. The sun goes with us.` | voiced |
| 328 | `Your soldiers will learn faster under a fair judge.` | voiced |
| 329 | `I have laid my hand upon every shield. They will hold.` | voiced |
| 330 | `The scales are mine now. Nothing will be weighed falsely.` | voiced |
| 331 | `[calm] Let them strike the sun. See how long their arms last.` | voiced |
| 332 | `[warmly] Judgment need not only burn. It can mend.` | voiced |
| 333 | `[dramatically] It is noon, and noon casts no shadow to hide in!` | voiced |
| 334 | `My armour is polished and my oath is kept. What are your orders, Keeper?` | voiced |
| 335 | `[proud] Well fought, all of you. Sheathe your swords with honour.` | voiced |
| 336 | `Shields up. I will walk in front.` | voiced |
| 337 | `[warmly] I saw your city from above, Keeper. It shines.` | voiced |
| 338 | `[warmly] Look up, all of you. This light is yours.` | voiced |
| 339 | `Follow my wings. Where they shine, the way is safe.` | voiced |
| 340 | `[proud] Straight walls and true corners. I approve.` | voiced |
| 341 | `An army approaches without right or cause. Close the gates.` | voiced |
| 342 | `[proud] The law held, because you held it.` | voiced |
| 343 | `They have stolen from us. I have written down every name.` | voiced |
| 344 | `[calm] The sundial in your square is two minutes slow. I have corrected the sun.` | voiced |
| 345 | `Two farmers asked me to judge a goat today. The goat was innocent.` | voiced |
| 346 | `[warmly] You work late, Keeper. I have kept the light on for you.` | voiced |
| 347 | `A good ruler is like noon. Plain to see, and hard to argue with.` | voiced |
| 348 | `The shrines stand open. Let them see what order looks like.` | voiced |
| 349 | `[dramatically] The Hollow answers to no law. Then it will answer to me.` | voiced |
| 350 | `[dramatically] The Godwell belongs to whoever can be trusted with it. Forward!` | voiced |
| 351 | `[softly] The sun sets on this Age. We have kept our oath, Keeper.` | voiced |
| 352 | `The Age is judged, and not in our favour. We accept the verdict. We will appeal.` | voiced |

### scripts/game/missions.gd

| Line | String | Marks |
|---|---|---|
| 37 | `The First Root` |  |
| 37 | `“A seed in the ash, Keeper. Small. Hungry. Yours. Build around me, and I will grow.”` |  |
| 39 | `A Sapling Stirs` |  |
| 39 | `“I can feel the sun now. Give me a Sanctum worth growing in, and let me reach for it.”` |  |
| 41 | `The Hunt Widens` |  |
| 41 | `“The Hollow nest wherever we are not. Go where they are, Keeper, and come home heavier than you left.”` |  |
| 43 | `A Body for the God` |  |
| 43 | `“Roots, then hands. Raise me high enough, and I will walk with your marches.”` |  |
| 45 | `The Keeper's Roads` |  |
| 45 | `“Every road out of your city is a promise. Keep them open, and let the lords learn your banner.”` |  |
| 47 | `The Shrine Wars` |  |
| 47 | `“The shrines are singing, Keeper, and not for me. Not yet. Take them, and let them learn my name.”` |  |
| 49 | `Deep Places` |  |
| 49 | `“The old world is still down there, under the ruins. Go deep, and bring back what the Hollow guard.”` |  |
| 51 | `The Hollow Tide` |  |
| 51 | `“Here it comes: the whole Hollow, all at once. Stand, Keeper. Stand, and I will stand with you.”` |  |
| 53 | `Ascension` |  |
| 53 | `“The Gates are open. Everything we built was for this. Walk to the Godwell, and take what is ours.”` |  |
| 55 | `The Godwell's Choice` |  |
| 55 | `“The Godwell will choose before the Age is out. Let it find us standing at its edge.”` |  |
| 173 | `Raise the %s to level %d` | name, order |
| 173 | `Build the %s` | name |
| 173 | `Tap it in your city, then Upgrade. No building can rise above the Sanctum.` |  |
| 174 | `Tap its empty plot in your city, then Build. You can raise it as high as the Sanctum.` |  |
| 175 | `Tap the Sanctum in your city, then Upgrade. Your god's stage sets its limit: level %d now.` |  |
| 176 | `Tap the wall around your city, or its name, then Upgrade. No building can rise above the Sanctum.` |  |
| 177 | `Raise your god to %s` | name |
| 177 | `All the Faith you ever earn counts, spent or not: from lairs, missions, Daily Rites and the Temple. The Sanctum must be at level %d too.` |  |
| 178 | `Choose your god's Aspect at %s` | name |
| 178 | `Open Powers & Aspects and pick one of the two. The pick holds for the Age.` |  |
| 179 | `Choose your god's body` |  |
| 179 | `Open God & champion and tap one of the two bodies. Your god walks to war in it.` |  |
| 180 | `Raise your champion to level %d` |  |
| 180 | `Your lead champion learns from every battle, more from a win and from a stronger enemy.` |  |
| 181 | `Give a champion %d [star\|stars]` |  |
| 181 | `Stars cost Sigils, from lairs of level 3 and up, ruins and Passes. Open God & champion, then Train champion.` |  |
| 182 | `Forge your champion's gear: %d [tier\|tiers] in all` |  |
| 182 | `Forge a piece of gear for your champion` |  |
| 182 | `Gear costs Relics and Ore, and higher tiers need a higher Forge. Open God & champion, then Train champion.` |  |
| 183 | `Have %d champions in your service` | plural |
| 183 | `Open God & champion and tap a champion to recruit them with Sigils.` |  |
| 184 | `Raise a divine power to rank %d` |  |
| 184 | `Once your god is Ascendant, Faith buys power ranks in Powers & Aspects. Rank 2 costs {faith} Faith.` |  |
| 185 | `Hold %d Gates at the same time` |  |
| 185 | `The alliances storm the Gates you hold. A Gate you lose can be taken again. The Heart does not count here.` |  |
| 186 | `Finish %d steps of your god's saga` | plural |
| 186 | `Open the Daily Rites, then the God's saga tab. Claim each step you have done: the next one opens then.` |  |
| 187 | `Work toward your vow: %s` | name |
| 187 | `The vow: %s. A twentieth of it is enough here. The Season panel keeps the count.` | name |
| 188 | `See the Age to its end` |  |
| 188 | `When Ascension is over, the Godwell chooses. This mission is paid on the card with the Age's results.` |  |
| 189 | `Start %d builds or upgrades` | plural |
| 189 | `Tap a building in your city.` |  |
| 190 | `Collect your city's output %d times` | plural |
| 190 | `Collect your city's output` |  |
| 190 | `Farms, camps and the Temple fill up over time. Tap Collect all in your city.` |  |
| 191 | `Train %d troops` | plural |
| 191 | `Open the Barracks or the Archery Range in your city, then Train.` |  |
| 192 | `Defeat %d Hollow lairs` | plural |
| 192 | `Tap a lair on the world map and attack it. A beaten lair fills up again within minutes.` |  |
| 193 | `Defeat %d Hollow [lair\|lairs] of level %d or more` | order |
| 193 | `Each lair shows its level on the map. Some in the Outer Wilds are strong enough, and a beaten lair fills up again within minutes.` |  |
| 194 | `Lairs this strong lie in the Heartlands, beyond the Outer Passes. A beaten lair fills up again within minutes.` |  |
| 195 | `Few lairs are this strong, but a beaten one fills up again within minutes. Rival lords and Behemoths of that level count too.` |  |
| 196 | `The Hollow Tide makes every lair {up} levels stronger: the strongest in the Heartlands count now. Rival lords and Behemoths of that level count too.` | plural |
| 197 | `Bring home %d resources from fields` | plural |
| 197 | `Tap a field on the world map and send gatherers.` |  |
| 198 | `Start %d research` |  |
| 198 | `Start a research` |  |
| 198 | `Open the Academy in your city.` |  |
| 199 | `Answer %d [tiding\|tidings]` |  |
| 199 | `Answer one of the day's tidings` |  |
| 199 | `The day's tidings come by Mail and wait one day. Choose one of the two answers.` |  |
| 200 | `Cast a divine power %d times` | plural |
| 200 | `Cast a divine power` |  |
| 200 | `Open Powers & Aspects. Some powers are cast on a place of the map.` |  |
| 201 | `Claim %d Daily Rites` |  |
| 201 | `Open the Daily Rites and claim the ones you have done. Five new ones come every day.` |  |
| 202 | `Heal %d wounded troops` | plural |
| 202 | `The Hospital heals the wounded one by one, also while you are away. Each costs a quarter of its training.` |  |
| 203 | `Take %d Passes or shrines` |  |
| 203 | `Take a Pass or shrine` |  |
| 203 | `Tap a Pass or a shrine on the world map and attack its Hollow.` |  |
| 204 | `Take an Outer Pass` |  |
| 204 | `The Passes in the first wall open on day {day}. Bring siege against their walls. Holding one opens the way inward.` |  |
| 205 | `Take an Inner Pass` |  |
| 205 | `The Inner Passes stand in the second wall, at the far side of the Heartlands. They lead to the shrines and the Godwell.` |  |
| 206 | `Take a shrine` |  |
| 206 | `The shrines lie beyond the Inner Passes: take one of those first. A shrine pays Faith every hour you hold it, and gives a blessing.` |  |
| 207 | `Beat %d rival lords` | plural |
| 207 | `Beat a rival lord` |  |
| 207 | `Tap a rival lord's city on the world map and attack. A beaten lord rebuilds for {h} hours, so the next one is another.` |  |
| 208 | `Win %d battles led by your champion` | plural |
| 208 | `Your lead champion goes with any attack you send while at home.` |  |
| 209 | `Search %d ruins` | plural |
| 209 | `Search a ruin` |  |
| 209 | `Ruins lie in the Heartlands. Only a march with your champion can search them.` |  |
| 210 | `Raid or save %d [caravan\|caravans]` |  |
| 210 | `From day {day} a caravan stops at a field every day or so, for {h} hours. A letter tells you when. Tap the field and attack.` |  |
| 211 | `Win %d defences of your city` | plural |
| 211 | `Defend your city` |  |
| 211 | `Rival lords and the Hollow Tide march on your city. Win when they come.` |  |
| 212 | `Beat %d named chiefs of the Hollow` | plural |
| 212 | `Beat a named chief of the Hollow` |  |
| 212 | `Some days a lair is led by a named chief. Its panel says so.` |  |
| 213 | `Break into %d deep vaults` | plural |
| 213 | `Break into a deep vault` |  |
| 213 | `Tap a ruin while your champion is at home and pick The deep vault. Its Hollow are twice as many and {up} levels stronger.` | plural |
| 214 | `Slay %d Behemoths` |  |
| 214 | `Slay a Behemoth` |  |
| 214 | `Its lair stands in the Heartlands. Send a full march with your god and your champion. A wandering Behemoth counts too.` |  |
| 215 | `Break %d [siege\|sieges]` |  |
| 215 | `From day {day} the alliances at war with you besiege places you hold. Tap the place and attack within {h} hours, or it falls.` |  |
| 216 | `Take %d Gates (the Heart counts too)` |  |
| 216 | `Take a Gate of the Godwell` |  |
| 216 | `The Gates open in Ascension, on day {day}, beyond the Inner Passes. The Heart needs 2 Gates first.` |  |
| 219 | `Keeper's road` |  |
| 292 | `Finish the first lessons.` |  |
| 294 | `Opens on day %d of the Age.` |  |
| 296 | `Needs your god at %s.` | name |
| 298 | `Needs the Sanctum at level %d.` |  |
| 587 | `%d Ichor` |  |
| 592 | `a champion joins you: %s` | name |
| 594 | `a banner: %s` | name |
| 607 | `Every mission of this Age is done. They begin again with the next Age.` |  |
| 664 | `Mission done: %s` | name |
| 668 | `Every mission of the Age is done: %s` | name |
| 673 | `Chapter done: %s. %s` | name, order |

### scripts/game/notify.gd

| Line | String | Marks |
|---|---|---|
| 18 | `Building done` |  |
| 19 | `%s reached level %d.` | name, order |
| 21 | `Research done` |  |
| 22 | `%s is ready.` | name |
| 24 | `Troops ready` |  |
| 24 | `Your training queue is done.` |  |
| 27 | `Attack coming!` |  |
| 28 | `%s is about to reach your city.` | name |
| 30 | `Attack coming!` |  |
| 31 | `A rival army marches on your city. It arrives in %d minutes.` | plural |
| 63 | `Shall we call you?` |  |
| 64 | `Your builders work on while you are away. GODSEED can tell you when a long build, research or training is done, and when an attack is coming. At most 3 messages a day besides attacks. You can change this in Settings.` |  |
| 72 | `Yes, tell me` |  |
| 76 | `Not now` |  |

### scripts/game/packs.gd

| Line | String | Marks |
|---|---|---|
| 177 | `Fetching the rest of the world: %d%%` |  |
| 179 | `The rest of the world waits for a connection (tap to retry)` |  |

### scripts/game/rites.gd

| Line | String | Marks |
|---|---|---|
| 8 | `Defeat %d Hollow lairs` | plural |
| 9 | `Bring home %d resources from fields` | plural |
| 10 | `Train %d troops` | plural |
| 11 | `Start %d builds or upgrades` | plural |
| 12 | `Collect your city's output %d times` | plural |
| 13 | `Cast a divine power %d times` | plural |
| 13 | `Cast a divine power` |  |
| 14 | `Start %d research` |  |
| 14 | `Start a research` |  |
| 15 | `Heal %d wounded troops` | plural |
| 16 | `Take %d Passes or shrines` |  |
| 16 | `Take a Pass or shrine` |  |
| 17 | `Win %d battles led by your champion` | plural |

### scripts/game/saga.gd

| Line | String | Marks |
|---|---|---|
| 33 | `The alliances have chosen. The Iron Covenant declares war on you: their hosts will besiege what you hold. Break the sieges, and fill the day's War Orders.` |  |
| 34 | `Covenant scouts were seen on the mountain roads. Wherever your banner flies, they will come.` |  |
| 35 | `The Tide is ebbing. When it is gone, the Godwell's Gates open, and the war moves to the centre of the island.` |  |
| 36 | `The Gates are open. Every Gate you hold is Dominion, and every War Order you fill is Dominion too.` |  |
| 37 | `A rider under a white flag waits at your gate. One of the alliances wants a truce. Read its letter.` |  |
| 38 | `The Covenant's smiths work all night. Their next host will be bigger than the last.` |  |
| 39 | `The House of the Drowned Moon has made its choice about you. Their letter came at dawn.` |  |
| 40 | `Half of Ascension is gone. Count your Gates, Keeper, and count the rivals' Dominion.` |  |
| 41 | `Another white flag. Peace costs grain and stone, and war costs troops. Choose.` |  |
| 42 | `The Thornbound move by night. Whoever is weakest at the Gates will be their prey.` |  |
| 43 | `Pilgrims crowd the roads to the Godwell. They will sing for whoever holds the Heart at the end.` |  |
| 44 | `Four days left. Every siege you break now is Dominion taken from a rival.` |  |
| 45 | `The last white flag of this Age. After this, nobody will ask for peace.` |  |
| 46 | `Tomorrow is the last day. Whoever holds the Heart when day 54 ends wears the Godwell Crown: {crown} Dominion.` |  |
| 47 | `The Last Night. If you hold the Heart, an alliance at war with you marches on it. Hold it until the day ends.` |  |
| 48 | `The war is over. The Godwell has chosen, and the island holds its breath.` |  |
| 51 | `Hold %d Gates at the same time` |  |
| 52 | `Break %d [siege\|sieges]` |  |
| 53 | `Beat %d rival lords` | plural |
| 54 | `Take %d Gates (the Heart counts too)` |  |
| 55 | `Defeat %d Hollow lairs` | plural |
| 56 | `Win %d battles led by your champion` | plural |
| 57 | `Raid or save %d [caravan\|caravans]` |  |
| 63 | `Stonegrub` |  |
| 63 | `The Hollow of this Age: Stonegrubs burrow under the full fields.` |  |
| 64 | `Rotwing` |  |
| 64 | `The Hollow of this Age: Rotwings ride the ash clouds.` |  |
| 65 | `Dreamweaver` |  |
| 65 | `The Hollow of this Age: Dreamweavers walk in the lightning.` |  |
| 66 | `The Hollow of this Age: Hollow Knights in black iron.` |  |
| 67 | `Husk` |  |
| 67 | `The Hollow of this Age: Husks, more of them than ever.` |  |
| 74 | `The Harvest Moon` |  |
| 74 | `For a day your marches gather half as much again.` |  |
| 75 | `The Granary Fair` |  |
| 75 | `For a day your city's fields and camps make a quarter more.` |  |
| 76 | `The Fat Herds` |  |
| 76 | `For a day your troops train a fifth faster.` |  |
| 77 | `Ashfall` |  |
| 77 | `For a day every source of Faith pays a quarter more.` |  |
| 78 | `The Cinder Pilgrims` |  |
| 78 | `For a day the Hollow you beat drop half as much loot again.` |  |
| 79 | `The Ember Rain` |  |
| 79 | `For a day your troops strike a tenth harder.` |  |
| 80 | `Lightning Roads` |  |
| 80 | `For a day your marches move a third faster.` |  |
| 81 | `The Charged Sky` |  |
| 81 | `For a day your builders work a fifth faster.` |  |
| 82 | `The Eye of the Storm` |  |
| 82 | `For a day your troops take a tenth less damage.` |  |
| 83 | `The Deep Vein` |  |
| 83 | `For a day your city's fields and camps make a third more.` |  |
| 84 | `The Smiths' Oath` |  |
| 84 | `For a day your troops train a quarter faster.` |  |
| 85 | `The Iron Wall` |  |
| 85 | `For a day your troops take a tenth less damage.` |  |
| 86 | `The Blood Moon` |  |
| 86 | `For a day the Hollow you beat drop twice the loot.` |  |
| 87 | `The Hunters' Feast` |  |
| 87 | `For a day every source of Faith pays a fifth more.` |  |
| 88 | `The Long Chase` |  |
| 88 | `For a day your marches move a quarter faster.` |  |
| 101 | `The ash buried a Hollow lair in the Outer Wilds: ruins stand where it was. One Outer Pass collapsed in the ash storms.` |  |
| 102 | `The storms moved the land: a lair and a field changed places, a Heartlands lair fell to ruins, and the Pass nearest your city collapsed.` |  |
| 103 | `Miners broke into an old vault: a Heartlands lair is ruins now. A lair and a field changed places, and one Inner Pass caved in.` |  |
| 104 | `The Hollow breed everywhere: two fields in the Outer Wilds and a Heartlands ruin are lairs now. One Outer Pass collapsed under them.` |  |
| 110 | `Ascended` |  |
| 110 | `+5% Faith` |  |
| 111 | `+5% gathering` |  |
| 112 | `troops take 3% less damage` |  |
| 113 | `+5% loot from the Hollow` |  |
| 114 | `+2% attack` |  |
| 115 | `troops take 2% less damage` |  |
| 116 | `+3% march speed` |  |
| 117 | `+3% building speed` |  |
| 118 | `+3% training speed` |  |
| 126 | `The Saga of the Burning Hand` |  |
| 126 | `+5% attack in every Age` |  |
| 127 | `Chosen of Kharzul` |  |
| 128 | `“Listen, Keeper. That is not a forge. That is me, laughing. I have not done it since before the knife.”` |  |
| 129 | `Five works of stone and fire, Keeper. I want to hear hammers before I hear prayers.` |  |
| 130 | `The Hollow gnaw at my roots like rats at a bellows. Burn ten of their lairs, and let the smoke carry my name.` |  |
| 131 | `Give me a body. I have been coals in a pot long enough, and a smith needs hands.` |  |
| 132 | `Three of your neighbours hoard iron they do not know how to use. Take it. I will teach it to be useful.` |  |
| 133 | `My old forges lie in the ruins. Search three. If you find a stone mould shaped like a knife, do not bring it to me. Break it.` |  |
| 134 | `So you found it. Yes: I made the knife that killed the Maker. Ashmaw ate the city where I made it, and wears my brand. Kill one Behemoth, and let that fire go out.` |  |
| 135 | `I will not make another knife. I will make walls. Take four Passes or shrines, under banners that guard instead of cut.` |  |
| 136 | `Make me Ascendant, Keeper. I broke the world once. This time I will hammer it whole.` |  |
| 137 | `The Saga of the Drowned Crown` |  |
| 137 | `+8% march speed in every Age` |  |
| 138 | `Chosen of Merrowen` |  |
| 139 | `“A crown I can keep, darling. Fancy that. Pass me a towel, I am crying salt again.”` |  |
| 140 | `The tide always comes back with something, darling. Bring twenty thousand home from the fields.` |  |
| 141 | `Call on me five times. Shout, if you like. A queen likes to be needed.` |  |
| 142 | `The Hollow foul my rivers. Twelve lairs, Keeper. Wash them out, and do not wipe your feet.` |  |
| 143 | `Lift me out of the deep. Give me a body the sea will remember.` |  |
| 144 | `Three Passes or shrines. Water finds every crack, darling. I should know: on the last day of the war it found the cracks in my own court, and I drowned everyone inside.` |  |
| 145 | `Your champions remind me of my court. Let them lead fifteen victories, and come home, every one of them.` |  |
| 146 | `Twice the land will come against your walls. Be the cliff, not the flood. I have been the flood. It is lonely.` |  |
| 147 | `Crown me Ascendant, Keeper. This time the crown is for keeping, not for drowning in.` |  |
| 148 | `The Saga of the Mother of Roots` |  |
| 148 | `+8% gathering in every Age` |  |
| 149 | `Chosen of Sylvara` |  |
| 150 | `“Everything I hid is in the light now, little one. Look how green it is.”` |  |
| 151 | `Tend what you planted, little one. Gather your city's harvest ten times, and thank the soil each time.` |  |
| 152 | `A forest needs many trees. Raise a hundred soldiers, and feed them well.` |  |
| 153 | `Nothing that grows should be wasted. Heal fifty of your wounded.` |  |
| 154 | `Let me stand up out of the soil. Give me a body of bark and leaf.` |  |
| 155 | `Bring sixty thousand in from the fields, little one. While you do, I will dig down to my oldest root. Something is buried there that I put there myself.` |  |
| 156 | `I hid the knife that killed the Maker. In my roots, where nobody would look. I told myself it was only a knife. Search three of my old groves, and see what grew from it.` |  |
| 157 | `Nothing good grew there. So we will grow something else. Raise your Sanctum to level 18, a tree tall enough to be seen from every ruin.` |  |
| 158 | `Raise me to Ascendant, and I will plant this island over again, from coast to Godwell, and hide nothing.` |  |
| 159 | `The Saga of the Last Whisper` |  |
| 159 | `troops take 4% less damage in every Age` |  |
| 160 | `Chosen of Nocthis` |  |
| 161 | `“That was the last of my secrets. No. I have one more: I like you, Keeper. Tell no one.”` |  |
| 162 | `Fifteen lairs. The Hollow are dreams that forgot how to end. Teach them.` |  |
| 163 | `Say my name in the dark six times. I always answer. Ask anyone.` |  |
| 164 | `Give me a shape. Even a shadow needs something to fall from.` |  |
| 165 | `Four lords sleep badly tonight. Visit them, and leave the doors as you found them.` |  |
| 166 | `The dead keep secrets in the ruins. Search four, and listen. One of the secrets is mine. I would rather you heard it from them.` |  |
| 167 | `Very well. It was me. I told the others the Maker could die, and where to cut. The Bone Bell tolls that secret every night. Kill two Behemoths, and let some of the noise stop.` |  |
| 168 | `I am done whispering behind doors. Now I guard them. Let them come to your gates three times, and leave with nothing.` |  |
| 169 | `Make me Ascendant, Keeper. I will keep the island's secrets this time. Even from myself.` |  |
| 170 | `The Saga of the Lawgiver` |  |
| 170 | `+8% building speed in every Age` |  |
| 171 | `Chosen of Solenne` |  |
| 172 | `“Let the record show: the Keeper kept every law, even the hard ones. So will I.”` |  |
| 173 | `Law begins with learning. Start four research projects, and keep the notes.` |  |
| 174 | `A city is a law made of stone. Start ten builds: straight walls, true corners.` |  |
| 175 | `Give me a body, so that my judgments can walk.` |  |
| 176 | `Five Passes or shrines under my seal. Order spreads outward, one road at a time.` |  |
| 177 | `Hold your walls against two attacks. And Keeper: I found my last law today, carved in a ruin. No god shall rule Vael for longer than one Age. I wrote it. I had forgotten.` |  |
| 178 | `If I win, my own law takes the crown from me when the Age ends. Take two Gates of the Godwell anyway. A law that bends for its maker is no law.` |  |
| 179 | `Raise your Sanctum to level 20. If I may rule for only one Age, let it be an Age worth remembering.` |  |
| 180 | `Make me Ascendant. I will rule for one Age, Keeper, and then I will keep my word. Write that down.` |  |
| 184 | `Defeat %d Hollow lairs` | plural |
| 185 | `Bring home %d resources from fields` | plural |
| 186 | `Train %d troops` | plural |
| 187 | `Start %d builds or upgrades` | plural |
| 188 | `Win %d battles led by your champion` | plural |
| 189 | `Cast a divine power %d times` | plural |
| 190 | `Take %d Passes or shrines` |  |
| 191 | `Beat %d rival lords` | plural |
| 192 | `Search %d ruins` | plural |
| 199 | `%s swore to lead %d victories.` | plural, name, order |
| 200 | `%s swore to beat %d lairs of level 8 or more, or Behemoths.` | plural, name, order |
| 201 | `%s swore to search %d ruins.` | plural, name, order |
| 202 | `%s swore to take %d Passes, shrines or Gates.` | name, order |
| 203 | `%s swore to beat %d rival lords.` | plural, name, order |
| 225 | `Blessing of Plenty` |  |
| 225 | `+6% gathering` |  |
| 226 | `Blessing of the Forge` |  |
| 226 | `+5% attack` |  |
| 227 | `Blessing of the Hearth` |  |
| 227 | `+6% training speed` |  |
| 228 | `Blessing of Stone` |  |
| 228 | `troops take 4% less damage` |  |
| 229 | `Blessing of Roads` |  |
| 229 | `+6% march speed` |  |
| 230 | `Blessing of the Hunt` |  |
| 230 | `+8% loot from the Hollow` |  |
| 232 | `the Green Reach` |  |
| 232 | `the Marsh` |  |
| 232 | `the Snowfields` |  |
| 232 | `the Steppe` |  |
| 232 | `the Old Forest` |  |
| 232 | `the Golden Vale` |  |
| 236 | `Hollowbane` |  |
| 236 | `Defeat %d Hollow lairs` | plural |
| 237 | `Behemoth-slayer` |  |
| 237 | `Slay %d Behemoths` |  |
| 238 | `Delver` |  |
| 238 | `Search %d ruins` | plural |
| 239 | `Lord-breaker` |  |
| 239 | `Beat %d rival lords` | plural |
| 240 | `Siege-breaker` |  |
| 240 | `Break %d sieges` | plural |
| 241 | `Caravan-master` |  |
| 241 | `Raid or save %d caravans` | plural |
| 242 | `Vault-diver` |  |
| 242 | `Break into %d deep vaults` | plural |
| 243 | `Veteran of Ages` |  |
| 243 | `See %d Ages to their end` |  |
| 244 | `Crowned at the Godwell` |  |
| 244 | `Win the Godwell Crown %d time` |  |
| 245 | `Voice of the Gods` |  |
| 245 | `Finish %d god's saga` |  |
| 246 | `Friend of Champions` |  |
| 246 | `See %d champions keep their oaths` | plural |
| 247 | `Starmaker` |  |
| 247 | `Raise %d champion to 5 stars` |  |
| 248 | `Master Smith` |  |
| 248 | `Forge %d champion a full set of Emberforged gear` |  |
| 249 | `Chiefbane` |  |
| 249 | `Beat %d named chiefs of the Hollow` | plural |
| 252 | `Behemoth bone` |  |
| 252 | `Siege iron` |  |
| 252 | `Godwell crown` |  |
| 252 | `Saga silver` |  |
| 375 | `The island has changed` |  |
| 453 | `Pantheon of %d [god\|gods]: +%d%% production` | order |
| 573 | `A Behemoth wanders` |  |
| 594 | `A Hollow wave` |  |
| 622 | `A caravan on the road` |  |
| 622 | `A caravan of %s rests at a field for %d hours, heavy with goods. Its guards are few. Raid it.` | name, order |
| 624 | `You are in a truce with them: raiding it breaks your word, and they will remember.` |  |
| 629 | `A caravan in danger` |  |
| 700 | `Hollow ambush` |  |
| 708 | `The deep vault` |  |
| 862 | `War council, day %d` |  |
| 876 | `War declared` |  |
| 876 | `%s declares war on you. Their hosts will besiege what you hold too.` | name |
| 917 | `Siege!` |  |
| 917 | `%s besieges a place you hold. Send a march to break the siege within %d [hour\|hours], or it falls to them.` | name, order |
| 924 | `Besieged by: %s.` | name |
| 965 | `A truce offered` |  |
| 965 | `%s offers a truce: for %d hours they will not storm, besiege or take anything of yours. Their price: %s. The offer stands until the day ends.` | name, order |
| 986 | `Already answered.` |  |
| 988 | `The offer has run out.` |  |
| 990 | `spent truce` |  |
| 991 | `Not enough resources` |  |
| 1008 | `You: %d` |  |
| 1039 | `You held the Heart through the Last Night: the Godwell Crown is yours (+%d Dominion).` |  |
| 1040 | `%s wore the Godwell Crown (+%d Dominion).` | name, order |
| 1049 | `On day %d the rival alliances choose sides: expect war, sieges and truce offers.` |  |
| 1053 | `in truce` | glue |
| 1053 | `at war with you` |  |
| 1053 | `watching you` |  |
| 1053 | `allied with you` |  |
| 1053 | `watching you` |  |
| 1058 | `Siege: %s besieges one of your places. %d h left to break it.` | name, order |
| 1061 | `The Godwell Crown: whoever holds the Heart when day %d ends gains %d Dominion.` | plural, order |
| 1244 | `All three War Orders` |  |
| 1252 | `All four Labours of the week` |  |
| 1263 | `Step %d: still hidden` |  |
| 1266 | `Step %d: %s` | name, order |
| 1273 | `oath:` | glue |
| 1274 | `Kept: +5% health and damage for good.` |  |
| 1281 | `deed:` | glue |
| 1281 | `%s  -  title: %s` | name, order |
| 1282 | `banner: %s` | name |
| 1413 | `%s is told` | name |
| 1413 | `Your god's second saga is finished. %s. A new title, a banner of your own (%s), and a gift for every Age to come: %s.` | name, order |
| 1421 | `%s is told` | name |
| 1421 | `Your god's saga is finished. %s. A new title, a Codex page, and a gift for every Age to come: %s.` | name, order |
| 1424 | `A second saga` |  |
| 1424 | `%s has another story to tell: %s. It waits in the Saga tab of the Daily Rites.` | name, order |
| 1434 | `An oath kept: %s` | name |
| 1490 | `Keeper level %d` |  |
| 1490 | `The island knows your name a little better. A gift for every Keeper level reached.` |  |
| 1501 | `An oath sworn: %s` | name |
| 1535 | `%s, part %d` | name, order |
| 1596 | `%s: the end` | name |

### scripts/game/saga_more.gd

| Line | String | Marks |
|---|---|---|
| 17 | `The Golden Caravan` |  |
| 18 | `The richest caravan of the Age left the Golden Vale, wagons heavy with seed corn, and the Hollow smelled it. Save it, and the merchants will share.` |  |
| 19 | `The Locust Year` |  |
| 20 | `Hollow locusts rise out of the full fields in a cloud you can hear. Their lairs swell with stolen harvest: one level harder, and three quarters more loot.` |  |
| 22 | `Ashmaw` |  |
| 22 | `Ashmaw walks` |  |
| 23 | `The ash clouds part and Ashmaw comes down from the mountain, hungry for another city. Its host is bigger than any wanderer's, and so is its hoard.` |  |
| 24 | `The Cinder Convoy` |  |
| 25 | `The Iron Covenant is moving forge-iron through the ash, under a heavy guard. Whoever takes the convoy takes the Ore.` |  |
| 27 | `The Thunder Brood` |  |
| 28 | `Lightning hatched a brood in the night. The Hollow it woke are three levels harder, and their lairs pay twice.` |  |
| 29 | `Wreck on the strand` |  |
| 30 | `A treasure ship broke on the rocks in the night. Its crew dragged the chests to a field, and the Hollow are coming up the beach after them.` |  |
| 32 | `The Iron Convoy` |  |
| 33 | `Marshal Varga sends her new blades to the front in one long convoy, guarded like a city. Break it, and arm your own.` |  |
| 34 | `The Black Escort` |  |
| 35 | `A Behemoth walks the iron roads with six Hollow Knights in black plate at its side, an escort nobody has seen before. Its hoard is half as big again.` |  |
| 37 | `The Great Hunt` |  |
| 38 | `The horns of the Hunt sound across the island. A Behemoth has been driven out into the open, and the one who kills it takes twice the trophy.` |  |
| 39 | `The Blood Brood` |  |
| 40 | `The Blood Moon wakes a brood in one stretch of the island. Its lairs are two levels harder, and pay two and a half times.` |  |
| 87 | `For %d hours, over %s.` | name, order |
| 89 | `%s waits at a lair for %d hours. Find it on the world map.` | name, order |
| 91 | `It waits at a field for %d hours. Find it on the world map.` |  |
| 93 | `You are in a truce with them: raiding it breaks your word, and they will remember.` |  |
| 136 | `%s swore a deeper oath: to lead %d more victories.` | plural, name, order |
| 137 | `%s swore a deeper oath: to beat %d more lairs of level 8 or more, or Behemoths.` | plural, name, order |
| 138 | `%s swore a deeper oath: to search %d more ruins.` | plural, name, order |
| 139 | `%s swore a deeper oath: to take %d more Passes, shrines or Gates.` | name, order |
| 140 | `%s swore a deeper oath: to beat %d more rival lords.` | name, order |
| 143 | `“I kept my word, Keeper, and found it was too small for me. Give me %d more victories to lead, and I will grow into a bigger one.”` | plural |
| 144 | `“Lairs are easy now. I want the deep ones, the old ones, the ones the Behemoths sleep in. %d of them, Keeper.”` |  |
| 145 | `“The ruins talk to me now. There are %d more that have not finished their story. Let me hear the ends.”` |  |
| 146 | `“Land is the only thing on this island that stays where you leave it. Let me take %d more places for you.”` | plural |
| 147 | `“The lords still laugh at us in their halls. %d more of them, Keeper, and the laughing stops.”` |  |
| 149 | `“Two oaths kept, Keeper. I have nothing left to swear. Only to fight, and to come home.”` |  |
| 194 | `A deeper oath: %s` | name |
| 205 | `Kept: +3% health and damage more, for good.` |  |
| 218 | `A deeper oath kept: %s` | name |
| 237 | `The Vow of the Open Forge` |  |
| 237 | `Burn %d Hollow lairs in one Age` | plural |
| 238 | `Forge-sworn` |  |
| 238 | `+3% loot from the Hollow` |  |
| 239 | `“Swear it with me, Keeper: every lair on this island, burned, and burned again. I will keep the count.”` |  |
| 240 | `The Vow of the Short Fuse` |  |
| 240 | `Raise your god to Ascendant by day %d` |  |
| 241 | `Kindled` |  |
| 241 | `+2% attack` |  |
| 242 | `“A slow fire is a cold fire. Make me Ascendant before the Gates even open, and I will remember it in every Age.”` |  |
| 244 | `The Vow of the Open Roads` |  |
| 244 | `Raid or save %d caravans in one Age` | plural |
| 245 | `Roadwarden` |  |
| 245 | `+3% march speed` |  |
| 246 | `“Everything on this island that moves belongs to me a little, darling. Swear to meet every caravan on the road.”` |  |
| 247 | `The Vow of the Unbroken Shore` |  |
| 247 | `Break %d sieges in one Age` | plural |
| 248 | `Shorekeeper` |  |
| 248 | `troops take 2% less damage` |  |
| 249 | `“I drowned my own court rather than lose a shore, darling. Find a drier way: swear that no siege of theirs stands this Age.”` |  |
| 251 | `The Vow of the Full Basket` |  |
| 251 | `Bring %d in from the fields in one Age` |  |
| 252 | `Harvest-sworn` |  |
| 252 | `+3% gathering` |  |
| 253 | `“Little one, swear me a harvest. Not a good one: the biggest this island has ever carried home.”` |  |
| 254 | `The Vow of the Mended` |  |
| 254 | `Heal %d wounded in one Age` |  |
| 255 | `Mender of Sylvara` |  |
| 255 | `+2% city production` |  |
| 256 | `“Every one of them grew from something, little one. Swear to me that you will mend them, not bury them.”` |  |
| 258 | `The Vow of the Quiet Halls` |  |
| 258 | `Beat %d rival lords in one Age` | plural |
| 259 | `Hall-breaker` |  |
| 259 | `+3% Faith` |  |
| 260 | `“The lords sleep badly when I am near, Keeper. Swear to visit every hall on the island, and to leave it quieter.”` |  |
| 261 | `The Vow of the Listening Dark` |  |
| 261 | `Answer %d of the day's tidings in one Age` |  |
| 262 | `Listener in the Dark` |  |
| 262 | `+2% building speed` |  |
| 263 | `“Everything the island says is a secret to someone. Swear to answer all of it, and I will tell you which ones matter.”` |  |
| 265 | `The Vow of the Early Law` |  |
| 265 | `Raise the Sanctum to level %d by day %d` | order |
| 266 | `Lawgiver` |  |
| 266 | `+3% building speed` |  |
| 267 | `“A law that comes late is a law nobody keeps. Swear to finish the Sanctum before the Age is old, Keeper.”` |  |
| 268 | `The Vow of the Square Stone` |  |
| 268 | `Start %d builds in one Age` | plural |
| 269 | `Mason of Solenne` |  |
| 269 | `+2% training speed` |  |
| 270 | `“Square and true, Keeper, every stone. Swear me a city that never stops growing this Age.”` |  |
| 273 | `Kharzul's vow` |  |
| 273 | `Merrowen's vow` |  |
| 273 | `Sylvara's vow` |  |
| 274 | `Nocthis's vow` |  |
| 274 | `Solenne's vow` |  |
| 336 | `%s's vows` | name |
| 337 | `Keep a vow and its title and gift stay with you in every Age. Keep both, and fly the god's vow banner.` |  |
| 354 | `A vow kept: %s` | name |
| 354 | `%s. A new title, %s, and a gift in every Age to come: %s.` | name, order |
| 355 | `Both of %s's vows are kept: the vow banner is yours to fly.` | name |
| 395 | `broken this Age` |  |
| 397 | `now %s` | name |
| 399 | `%d of %d` | order |
| 401 | `%s's vows:  %s` | name, order |
| 409 | `Vows kept over every Age: %d of %d.` | order |

### scripts/game/saga_text.gd

| Line | String | Marks |
|---|---|---|
| 15 | `Marshal Varga Ironvow` |  |
| 15 | `What we take, we keep.` |  |
| 16 | `“By order of the Marshal: your lands are forfeit. Resistance will be noted. Varga Ironvow, Iron Covenant.”` |  |
| 17 | `“Open the gates, or we open them. Varga.”` |  |
| 18 | `“The siege lines are dug. We are patient, and we have more shovels than you. Varga Ironvow.”` |  |
| 19 | `“What we take, we keep. Varga.”` |  |
| 20 | `“The Covenant does not want peace. The Covenant wants your Timber. Pay, and we rest our feet. Varga.”` |  |
| 21 | `“Terms below. They are not open to discussion. Varga Ironvow, Marshal.”` |  |
| 22 | `“Covenant iron, bound for the front. Touch it and we will know. The Quartermaster.”` |  |
| 23 | `Lady Ondine Moonmere` |  |
| 23 | `The moon forgets no debt.` |  |
| 24 | `“Dear Keeper, it grieves the House to tell you that we are at war. Please do not take it personally. With every courtesy, Lady Ondine Moonmere.”` |  |
| 25 | `“Dear Keeper, our soldiers are outside your walls. We would be so grateful if you did not keep them waiting. Ondine.”` |  |
| 26 | `“The moon forgets no debt, Keeper, and you owe us a place. We have come to collect it. Lady Ondine Moonmere.”` |  |
| 27 | `“Dear Keeper, war is so tiring for everyone. Let us sign something lovely and rest. The price is modest, by our standards. Ondine.”` |  |
| 28 | `“The House offers peace, written out in full and witnessed. We keep our word to the letter; do read the letter. Lady Ondine Moonmere.”` |  |
| 29 | `“Silk and salt of the House of the Drowned Moon. Every bale is counted, Keeper, and so is every thief.”` |  |
| 30 | `Grell Thornhand` |  |
| 30 | `Every road pays the thorn.` |  |
| 31 | `“Nothing personal, friend. War is just trade with fewer receipts. Grell.”` |  |
| 32 | `“Nice place, friend. Be a shame if it changed hands. Grell.”` |  |
| 33 | `“Every road pays the thorn, friend, and your road is overdue. Grell Thornhand.”` |  |
| 34 | `“Friend! Peace is good for trade, and trade is good for us. Pay the toll and we look the other way for a while. Grell.”` |  |
| 35 | `“Here is the deal, friend: you pay, we stay home. Fair as a thorn. Grell Thornhand.”` |  |
| 36 | `“Thornbound goods, honestly stolen. Touch them and we steal them back. Grell.”` |  |
| 37 | `“A Thornbound caravan, friend. Lightly guarded, because nobody would dare. Would they?”` |  |
| 50 | `Marshal Varga Ironvow has nailed the Covenant's banner to the road stones. The Iron Covenant is at war with you: they will besiege what you hold. Break their sieges, and fill the day's War Orders.` |  |
| 51 | `The Iron Covenant marches. Their herald read the declaration twice, in case you missed it. Every place you hold is a target now. Break the sieges, and fill the day's War Orders.` |  |
| 52 | `Covenant smoke rises in the foothills. Count your Passes and shrines tonight: they will try each one.` |  |
| 53 | `A Covenant patrol was caught measuring your walls. They are not done measuring.` |  |
| 54 | `The last horde of the Tide gathers. Tomorrow the Godwell's Gates open, whether you are ready or not.` |  |
| 55 | `The Hollow are thinning on the roads. Scouts at the Godwell hear stone grinding on stone: the Gates open tomorrow.` |  |
| 56 | `The Gates stand open and the alliances run for them. Each Gate you hold pays Dominion, and so does each War Order.` |  |
| 57 | `Six Gates, one Heart. Every hour you hold a Gate is Dominion, and every War Order you fill is Dominion too.` |  |
| 58 | `A boat with a white sail has come up the river. Someone wants peace, for a price. Read the letter.` |  |
| 59 | `The first white flag of the war. One of the alliances offers a truce; the letter is in your box.` |  |
| 60 | `The Covenant has called in its reserves. Their marshal has promised them your walls before the Age ends.` |  |
| 61 | `Covenant drums all night. Nobody in your city slept, and nobody in theirs did either.` |  |
| 62 | `Lady Ondine Moonmere has sent her answer. The House of the Drowned Moon's letter is waiting.` |  |
| 63 | `The House of the Drowned Moon has weighed you, Keeper. Their decision came sealed in grey wax.` |  |
| 64 | `Ascension is half spent. Look at the standings below and decide where to strike.` |  |
| 65 | `Pilgrims say the Godwell has begun to glow at night. Ascension is half over.` |  |
| 66 | `Another white flag. A truce costs Timber and Stone; a siege costs troops. Choose.` |  |
| 67 | `A second rider under a white flag. Their terms are in the letter. Peace is never free on this island.` |  |
| 68 | `The Thornbound have left the caravan roads and taken to the hills. They hunt whoever is weakest at the Gates.` |  |
| 69 | `Grell Thornhand's riders were seen near the Gates. The Thornbound strike where the guard is thin.` |  |
| 70 | `The roads to the Godwell are full of pilgrims. They will sing for whoever holds the Heart at the end.` |  |
| 71 | `Bards have started the songs about this Age. They have left the last verse blank.` |  |
| 72 | `Four days left. A siege broken now takes Dominion out of a rival's hands.` |  |
| 73 | `Four days. The alliances are tired, and tired armies make mistakes. Break their sieges.` |  |
| 74 | `The last white flag of the Age. Whatever you answer, nobody will ask again.` |  |
| 75 | `A final offer of peace has come. After today, every alliance fights to the end.` |  |
| 76 | `Tomorrow is the Last Night. Whoever holds the Heart when day 54 ends wears the Godwell Crown: {crown} Dominion.` |  |
| 77 | `One day before the Last Night. The Godwell Crown, {crown} Dominion, goes to whoever holds the Heart when day 54 ends.` |  |
| 78 | `The Last Night has come. If the Heart is yours, an alliance at war with you will besiege it. Hold it until the day ends.` |  |
| 79 | `The Last Night. The torches around the Heart can be seen from every shore. Whoever holds it when the day ends wears the Crown.` |  |
| 80 | `The war is done. The Godwell has made its choice, and the alliances count their dead.` |  |
| 81 | `Silence over the Gates. The Age is decided; only the songs are left to write.` |  |
| 88 | `The Hollow surge over %s. For %d hours its lairs fight %d levels stronger and pay half as much loot again.` | name, order |
| 89 | `The ground splits open over %s, and the Hollow pour out. For %d hours its lairs fight %d levels stronger and pay half as much loot again.` | name, order |
| 90 | `Scouts in %s report the Hollow moving in their thousands. For %d hours the lairs there fight %d levels stronger and pay half as much loot again.` | name, order |
| 91 | `No birds sing over %s today: the Hollow have risen there. For %d hours its lairs fight %d levels stronger and pay half as much loot again.` | name, order |
| 95 | `A Behemoth has left its lair: %s. Where it walks, the grass smokes. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.` | name, order |
| 96 | `Singing drifts in from the fields at night. A Behemoth wanders: %s. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.` | name, order |
| 97 | `The trees along the road died overnight. A Behemoth is walking: %s. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.` | name, order |
| 98 | `A bell tolls where no bell hangs. A Behemoth has left its lair: %s. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.` | name, order |
| 99 | `A Behemoth has come down from its plinth to judge the land: %s. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.` | name, order |
| 103 | `The Hollow have trapped a merchants' caravan at a field. Save it within %d hours, and the merchants will pay you well.` |  |
| 104 | `Merchants under Hollow attack have barricaded themselves at a field. Reach them within %d hours, and they will pay in Ichor and Relics.` |  |
| 105 | `A caravan's last rider reached your gate, bleeding: the Hollow have the wagons surrounded at a field. You have %d hours to save them.` |  |
| 109 | `What is left of the gods' old houses. A march led by your champion can search them, or break into the deep vault below: harder Hollow, far richer.` |  |
| 110 | `Broken walls and a stair going down. A march led by your champion can search the ruins, or break into the deep vault below: harder Hollow, far richer.` |  |
| 111 | `A god's house stood here once. A march led by your champion can search what is left, or break into the deep vault below: harder Hollow, far richer.` |  |
| 112 | `Something still breathes under these stones. A march led by your champion can search the ruins, or break into the deep vault below: harder Hollow, far richer.` |  |
| 122 | `The moon rises low and orange, and the reapers work all night by its light.` |  |
| 123 | `Merchants from every ring set up their stalls outside your granaries.` |  |
| 124 | `The herds have never been so fat, and your recruits eat like lords.` |  |
| 125 | `Warm grey ash falls like snow, and the people pray louder under it.` |  |
| 126 | `Pilgrims in cinder-grey robes follow your hunters and bless what they bring home.` |  |
| 127 | `Sparks fall from the clouds and catch on every blade.` |  |
| 128 | `Lightning runs along the roads ahead of your marches, and they follow it.` |  |
| 129 | `The air hums. Every hammer seems to ring twice.` |  |
| 130 | `The storm stands still over your city, and the arrows bend around it.` |  |
| 131 | `Your miners have struck a vein that runs under the whole city.` |  |
| 132 | `Every smith in the city swears the same oath on the same anvil.` |  |
| 133 | `The smiths have sent armour to every soldier, whether they asked for it or not.` |  |
| 134 | `The moon rises red, and the Hollow spill their hoards when they fall.` |  |
| 135 | `The hunters feast in the square and thank your god loudly.` |  |
| 136 | `The trails run long and straight, and your marches run with them.` |  |
| 139 | `The wheel of the Ages has turned once more: %s comes round again, as Age %d of the Keepers.` | name, order |
| 140 | `The island is whole again, as it was first made: every lair, ruin and Pass is back where it began.` |  |
| 146 | `A smith's son who quenched his first sword in his own blood. He charges first and asks afterwards.` |  |
| 147 | `A foundry guard who held a burning gate alone for a whole night. He has not let go of his shield since.` |  |
| 148 | `A wall-breaker from the forge quarries. She pulls down what others build, and whistles while she does it.` |  |
| 149 | `An archer who lights her arrows with her own breath, or so she tells the recruits.` |  |
| 150 | `An old cook turned healer. His songs keep a camp warm and a wounded soldier breathing.` |  |
| 151 | `A pirate captain who swore to Merrowen as his ship went down. He still walks as if the deck were moving.` |  |
| 152 | `A lighthouse keeper's daughter who learned to call the lightning down instead of warning ships about it.` |  |
| 153 | `A harbour warden who drags his anchor into battle. Nothing gets past a breakwater.` |  |
| 154 | `A messenger who has never once been late. Her horn puts the wind at everyone's back.` |  |
| 155 | `A young spear-fisher who fights like the undertow: patient, then all at once.` |  |
| 156 | `The oldest of Sylvara's healers. Flowers open where she sets down her staff.` |  |
| 157 | `A herdsman who runs with his herd. When they stampede, he is in front.` |  |
| 158 | `A hunter who weaves her arrows from thorn. She has rarely needed a second one.` |  |
| 159 | `A woodcutter who took a fallen tree's place in the forest. His skin has grown bark to match.` |  |
| 160 | `A small slinger who digs in where nobody can find him. Nobody has found him yet.` |  |
| 161 | `A prince who died, and came back without his colour. His arrows fly best at night.` |  |
| 162 | `A thief from the darkest streets of the island. She is behind you before you hear her step.` |  |
| 163 | `A gravedigger who listens to the dead. They pay him in strength for listening.` |  |
| 164 | `A lantern-bearer whose light shows every enemy their own worst night.` |  |
| 165 | `A boy who found a lantern in a crypt and never put it down. Its light burns the Hollow.` |  |
| 166 | `The first knight of Solenne's order. Her spear catches the dawn and does not let go.` |  |
| 167 | `A shield-captain who has never lost a soldier standing behind him.` |  |
| 168 | `A scribe of the old courts. Her decrees are written in light, and soldiers read them gladly.` |  |
| 169 | `A veteran sergeant. His rally cry has turned three routs into victories.` |  |
| 170 | `A travelling judge who settles quarrels in villages and on battlefields alike.` |  |
| 175 | `“Give me %d victories to lead, Keeper. My father beat out one sword in his life, and it was for me. I mean to deserve it.”` | plural |
| 176 | `“It is done: I led every victory I swore to lead. The sword feels lighter now. Or I am stronger.”` |  |
| 177 | `“The big ones, Keeper: %d lairs of level 8 or more, or Behemoths. Small fights do not need a man who never lets go.”` | plural |
| 178 | `“Every one of them broke on my shield. Find me bigger ones.”` |  |
| 179 | `“There are old forges under the ruins. I swear to search %d ruins and bring back what Kharzul left there.”` | plural |
| 180 | `“I found his hammers, his tongs, and a mould I broke without telling anyone. The oath is kept.”` |  |
| 181 | `“%d Passes, shrines or Gates, Keeper. I want a beacon lit on each one, so the island learns whose fire it is.”` |  |
| 182 | `“The beacons are lit. From the highest one you can see the Godwell shining.”` |  |
| 183 | `“I am a cook, not a soldier. But the lords who burned my village are still out there. I swear to beat %d rival lords.”` | plural |
| 184 | `“The oath is kept. I thought I would feel glad. I feel hungry. Let us eat.”` |  |
| 185 | `“A captain is only as good as his last voyage. I swear to lead %d victories, and bring every crew home.”` | plural |
| 186 | `“The voyages are done and the crews are home. Pour the salt, Keeper: Odrin keeps his word.”` |  |
| 187 | `“Lightning likes a tall target. I swear to strike down %d lairs of level 8 or more, or Behemoths.”` | plural |
| 188 | `“The storm has had its fill of giants. The oath is kept, and my hair is still standing up.”` |  |
| 189 | `“The old harbours are ruins now, and something is moored in them. I swear to search %d ruins.”` | plural |
| 190 | `“Searched, every one. I brought back three anchors and a bell. The oath is kept.”` |  |
| 191 | `“A messenger needs roads. I swear to take %d Passes, shrines or Gates, and keep the roads through them open.”` |  |
| 192 | `“The roads are open, and the wind runs along them. Oath kept, Keeper, and on time as always.”` |  |
| 193 | `“My father fished for a lord who took half of every catch. I swear to beat %d rival lords.”` | plural |
| 194 | `“The oath is kept. The fishermen keep their catch now, and I keep my spear.”` |  |
| 195 | `“I have healed for longer than you have lived, Keeper. Now I will lead: %d victories, and I will tend the field after each one.”` | plural |
| 196 | `“The victories are won and the wounded are mended. An old woman keeps her word.”` |  |
| 197 | `“The herd smells the big Hollow and wants to run at them. I swear we will: %d lairs of level 8 or more, or Behemoths.”` | plural |
| 198 | `“The herd ran, and the giants fell under it. Oath kept. Now they want grass.”` |  |
| 199 | `“Sylvara's oldest groves are ruins now. I swear to search %d ruins and find what is still alive in them.”` | plural |
| 200 | `“I found a seedling in every one. Small, but alive. The oath is kept.”` |  |
| 201 | `“A tree does not move, but its roots do. I swear to take %d Passes, shrines or Gates, and put down roots in each.”` |  |
| 202 | `“My roots are in every one of them now. Let anybody try to pull them up.”` |  |
| 203 | `“The rival lords think I am too small to notice. I swear to beat %d of them. They will notice.”` |  |
| 204 | `“They noticed. Oath kept, Keeper. Can I go back in my hole now?”` |  |
| 205 | `“I led armies when I was alive. I swear to lead %d victories now that I am not, and see which life does it better.”` | plural |
| 206 | `“The dead one is better. Do not tell my living brother. The oath is kept.”` |  |
| 207 | `“Small things are easy to rob. I swear to bring down %d lairs of level 8 or more, or Behemoths. Bigger pockets.”` | plural |
| 208 | `“Every big pocket is empty. The oath is kept. You did not see me do it, which is the point.”` |  |
| 209 | `“The dead in the ruins are restless, and I can hear them. I swear to search %d ruins and let them say what they need to say.”` | plural |
| 210 | `“They have said it. Most of it was about you, Keeper. All of it kind. The oath is kept.”` |  |
| 211 | `“Every Pass and shrine needs a lantern after dark. I swear to take %d Passes, shrines or Gates, and hang one in each.”` |  |
| 212 | `“The lanterns are hung. Anything that comes up those roads at night will see its own worst night first.”` |  |
| 213 | `“Lords are afraid of the dark, did you know? I swear to beat %d rival lords, and I will bring my lantern.”` | plural |
| 214 | `“They were afraid of the lantern too. The oath is kept. Can I keep the lantern?”` |  |
| 215 | `“The first knight of the order leads, or she is not first. I swear to lead %d victories, Keeper.”` | plural |
| 216 | `“The victories are written down and sealed. The oath stands kept, by the law and by the spear.”` |  |
| 217 | `“I swear to stand in front of %d of the worst: lairs of level 8 or more, or Behemoths. My soldiers stand behind me, and they come home.”` |  |
| 218 | `“The giants are down, and nobody behind my shield fell. The oath is kept.”` |  |
| 219 | `“The old courts are ruins, and their records rot in them. I swear to search %d ruins and copy out what is left.”` | plural |
| 220 | `“I have copied it all. Some of the laws were good. Most were about goats. The oath is kept.”` |  |
| 221 | `“I swear to take %d Passes, shrines or Gates. An old sergeant knows what a good wall is worth.”` |  |
| 222 | `“Every one is taken. My knees hurt and my oath is kept.”` |  |
| 223 | `“The rival lords have broken the old laws of the road. I swear to judge %d of them on the field.”` |  |
| 224 | `“Judgment is done. The record shows every verdict, and the oath is kept.”` |  |
| 230 | `“My father's sword is dull from use, Keeper. They say Kharzul's own anvils lie in the ruins. I swear to search %d of them and find one worth the edge.”` |  |
| 231 | `“I found one of Kharzul's anvils in the last ruin and gave my father's sword a new edge. Two oaths kept, and I still charge first.”` |  |
| 232 | `“The giants broke on my shield. Now give me a gate to hold, like the one that burned. %d Passes, shrines or Gates, Keeper, and I stand in each.”` |  |
| 233 | `“Every one is taken and held. No gate burns while I stand in it. And no, I have not let go of the shield.”` |  |
| 234 | `“The rival lords have built themselves fine halls. I pull down what others build. %d lords, Keeper, and I will whistle the whole way.”` | plural |
| 235 | `“Their halls are rubble and their banners are kindling. Two oaths kept. I whistled, I promise you.”` |  |
| 236 | `“The beacons are lit, but a fire must be fed. Let me lead %d victories, Keeper, and open every one with a burning arrow.”` | plural |
| 237 | `“Every victory had its burning arrow. The recruits say I breathe fire now. I have stopped telling them otherwise.”` |  |
| 238 | `“After the lords, the big Hollow. One Behemoth would feed a camp for a year. %d lairs of level 8 or more, or Behemoths, and I bring the pot.”` | plural |
| 239 | `“The giants are down, and I sang over every one. Nobody would let me cook a Behemoth. I did ask. Second oath kept.”` |  |
| 240 | `“The sea left ships on dry land once, and the ruins kept them. I swear to search %d ruins and give every lost crew a proper farewell.”` | plural |
| 241 | `“Every wreck searched, every crew sent off with salt and a song. Merrowen will know them. Odrin keeps his word twice.”` |  |
| 242 | `“High places want lightning rods. I swear to take %d Passes, shrines or Gates, and plant a rod on each, so the storm knows where to strike.”` |  |
| 243 | `“Every height is ours and every rod has been struck. The ships are safe, the enemy is not. Oath kept, hair still up.”` |  |
| 244 | `“The rival lords sail as if the sea were theirs. Nothing gets past a breakwater, Keeper. I swear to beat %d of those lords.”` |  |
| 245 | `“They came at me like waves and went back like foam. My anchor has a few new dents. Second oath kept.”` |  |
| 246 | `“The roads are open, so let us use them. I swear to lead %d victories, Keeper, and reach every field before the enemy does.”` | plural |
| 247 | `“Every victory led, and I was never late for one. The wind is tired. I am not. Two oaths kept, on time.”` |  |
| 248 | `“Big fish need patience. I swear to bring down %d lairs of level 8 or more, or Behemoths. I wait, Keeper, and then I do not.”` | plural |
| 249 | `“I waited, and then I did not. The giants are down. My father would have called it a good season.”` |  |
| 250 | `“Sylvara's first healers left their herbs in the ruins. I swear to search %d ruins before I forget what the herbs were for.”` | plural |
| 251 | `“Every ruin searched. I found the herbs, and I remembered. Flowers grow in the rubble now. Two oaths kept.”` |  |
| 252 | `“The herd needs pasture, and pasture needs holding. I swear to take %d Passes, shrines or Gates, and let the herd graze on each.”` |  |
| 253 | `“The herd grazes on every one of them. Anybody who wants them back can ask the bulls. Oath kept.”` |  |
| 254 | `“The rival lords burn Sylvara's groves for their hearths. I swear to beat %d of those lords, Keeper. One thorn each should do.”` |  |
| 255 | `“It was one thorn each. Mostly. The groves will grow back, and the lords will not. Second oath kept.”` |  |
| 256 | `“My roots are down. Now let me lead, slow and sure: %d victories, Keeper, and the forest walking behind me.”` | plural |
| 257 | `“Every victory led. Trees are slow, but they do not stop. My bark is thicker for it. Oath kept.”` |  |
| 258 | `“Big things never look down. I swear to bring down %d lairs of level 8 or more, or Behemoths, from a hole nobody finds.”` | plural |
| 259 | `“None of them looked down. All of them fell over. Can I go back in my hole now? For real this time?”` |  |
| 260 | `“My family's tomb lies in one of the ruins, and I am not in it. I swear to search %d ruins and find out who is.”` | plural |
| 261 | `“I found the tomb. It was empty, which explains a great deal. The oath is kept. My brother need not know.”` |  |
| 262 | `“Passes and shrines have the best locks on the island. I swear to take %d Passes, shrines or Gates. You will not see me open them.”` |  |
| 263 | `“Every lock picked, every gate yours, and nobody saw a thing. Oath kept, Keeper. You are welcome.”` |  |
| 264 | `“The dead in the ruins gave me names: the lords who put them there. I swear to beat %d rival lords and tell the dead it is done.”` | plural |
| 265 | `“I told them. They were quiet for the first time in years. Two oaths kept, and the graves are resting.”` |  |
| 266 | `“The roads are lit. Now let me walk ahead of the army: %d victories, Keeper, and every enemy sees its worst night before it sees us.”` | plural |
| 267 | `“Every victory led, every enemy shown its worst night. Mine is behind me now. Oath kept.”` |  |
| 268 | `“The lantern burns the Hollow. The biggest Hollow too, I bet. I swear to beat %d lairs of level 8 or more, or Behemoths!”` | plural |
| 269 | `“The giants were scared of the lantern too! Two oaths kept. Now can I keep the lantern?”` |  |
| 270 | `“The order's first chapter-houses are ruins now. I swear to search %d ruins and bring back our first rule, word for word.”` | plural |
| 271 | `“The first rule is found and sealed. The order stands on it again. The oath is kept, by the law and by the spear.”` |  |
| 272 | `“A shield needs a wall behind it. I swear to take %d Passes, shrines or Gates, so my soldiers have somewhere safe to stand.”` |  |
| 273 | `“Every one taken, and nobody behind me fell. Two oaths, and not one grave. Kept.”` |  |
| 274 | `“I have the old laws copied, and the rival lords have broken most of them. I swear to beat %d lords and read them the charges.”` | plural |
| 275 | `“The charges were read and the lords beaten. Not one charge was about goats. Second oath kept, in writing.”` |  |
| 276 | `“Three routs turned, and I am not finished. I swear to lead %d victories, Keeper. My knees will complain. Ignore them.”` | plural |
| 277 | `“Every victory led and not one rout. My knees did complain. I ignored them. Two oaths kept.”` |  |
| 278 | `“The worst Hollow answer to no law. I swear to bring down %d lairs of level 8 or more, or Behemoths. Some cases need a heavy sentence.”` | plural |
| 279 | `“Sentence carried out on every one. The court rises. Two oaths kept, and the record is closed.”` |  |

### scripts/game/saga_two.gd

| Line | String | Marks |
|---|---|---|
| 10 | `The Saga of the Cold Forge` |  |
| 10 | `+10% loot from the Hollow in every Age` |  |
| 11 | `Hammer of Kharzul` |  |
| 12 | `“The Marshal has my iron, Keeper, and now she knows whose it was. Let her keep it. I have better: I have you.”` |  |
| 13 | `Someone on this island is using my old iron, Keeper. I can smell it on the wind. Beat three rival lords and bring me a blade of theirs.` |  |
| 14 | `Covenant blades, every one, and stamped with my brand. Their carts carry my forge-iron to the front. Stop two caravans on the roads.` |  |
| 15 | `Varga Ironvow found my cold forge under the mountain and lit it again. The Hollow came to the light like moths. Burn fifteen lairs before they reach your walls.` |  |
| 16 | `She builds siege engines out of my old hammers. Break one of her sieges, and let her hear what my iron sounds like against her.` |  |
| 17 | `The fire under her forge woke two Behemoths. They are mine to answer for. Kill two, Keeper, and I will feel lighter.` |  |
| 18 | `Take three Passes or shrines. Every road you hold is a road her iron cannot travel.` |  |
| 19 | `Now the Gates. Take two of them, the Heart counts as one, and stand where the Marshal can see you.` |  |
| 20 | `Hold two Gates at the same time, Keeper. Let her look at them, and at you, and put her hammer down.` |  |
| 21 | `The Saga of the Pearl Below` |  |
| 21 | `+8% training speed in every Age` |  |
| 22 | `Pearl-finder of Merrowen` |  |
| 23 | `“My pearl, darling. Wet and cold and mine again. I will not wear it. I will keep it on the windowsill, where the light can find it.”` |  |
| 24 | `When my court drowned, darling, my crown went down with it. The pearl at its heart was the first thing I ever made. Search three ruins: the tide washes things into odd places.` |  |
| 25 | `People talk, and some of them have seen a pearl that glows at night. Answer two of the day's tidings and listen to what the island says.` |  |
| 26 | `A merchant sold a glowing pearl to a caravan, and the caravan sold it on. Find two caravans and ask them, politely or not.` |  |
| 27 | `The pearl is heavy with the sea. It pulls at the land around it. Bring forty thousand in from the fields and see where they come up short.` |  |
| 28 | `There. Under a ruin, in a deep vault, where the Hollow keep what they steal. Break into one deep vault, darling. Mind the water.` |  |
| 29 | `Not that vault. The Drowned Choir swallowed my pearl a long time ago, and it still sings with my voice. Kill one Behemoth, and I will hear whether it was the right one.` |  |
| 30 | `It was. The pearl is loose and rolling toward the deep. Call on me six times and I will pull the tide the other way.` |  |
| 31 | `Raise your Sanctum to level 22, darling. A pearl should have a high place to rest, above the water.` |  |
| 32 | `The Saga of the Grafted Bough` |  |
| 32 | `+6% production in every Age` |  |
| 33 | `Grafter of Sylvara` |  |
| 34 | `“Look, little one: iron leaves on a green branch. Kharzul cried when he saw it. Do not tell him I told you.”` |  |
| 35 | `Little one, I want to grow something new: a branch of mine grafted onto a branch of Kharzul's forge-tree. Gather your city's harvest twelve times; we will need the strength.` |  |
| 36 | `A graft needs a promise from both sides. Kharzul will not speak to me. Answer three of the day's tidings, and let the island carry my message to him.` |  |
| 37 | `He answered! He wants proof that my roots can stand his fire. Burn fifteen Hollow lairs without burning a single field.` |  |
| 38 | `Now a place for the graft: high, open, near his mountains. Take three Passes or shrines and I will choose among them.` |  |
| 39 | `Your champions will carry the cutting there. Let them lead twelve victories on the way.` |  |
| 40 | `The Hollow smell something new growing and come to eat it. Hold your walls twice, little one.` |  |
| 41 | `The graft took, and it hurts, as new growth does. Heal eighty of your wounded while the bark closes.` |  |
| 42 | `Raise your Sanctum to level 22, so the grafted bough can lean on it while it grows.` |  |
| 43 | `The Saga of the Unlit Lamp` |  |
| 43 | `+6% Faith in every Age` |  |
| 44 | `Lamp-bearer of Nocthis` |  |
| 45 | `“The Lady has no more secrets of mine to sell. I almost miss her. Almost.”` |  |
| 46 | `Lady Ondine Moonmere keeps a lamp that never burns, Keeper. Inside it she keeps a secret of mine. Answer two of the day's tidings; her spies are in every one of them.` |  |
| 47 | `Her letters go through the rival lords. Beat four of them, and read what they carried.` |  |
| 48 | `Say my name in the dark six times. I want her to feel me reading over her shoulder.` |  |
| 49 | `She knows. Her soldiers are already at your places. Break one siege and send her captain home with an empty lamp-case.` |  |
| 50 | `The lamp travels in a caravan, never the same one twice. Stop two caravans, and look under the silk.` |  |
| 51 | `Not in the caravans. She hid it where I hid my own secrets once: in a deep vault. Break into one.` |  |
| 52 | `The Bone Bell guards it. Of course it does. Kill one Behemoth, Keeper, and bring me the lamp.` |  |
| 53 | `I will light it at the Godwell, where everyone can see. Take two Gates. The Heart counts as one. Let the secret burn where it started.` |  |
| 54 | `The Saga of the Second Law` |  |
| 54 | `+6% attack in every Age` |  |
| 55 | `Witness of Solenne` |  |
| 56 | `“Two signatures, Keeper: mine, and a shaky one in soot. Kharzul writes like a bear. The law is good.”` |  |
| 57 | `My one-Age law stands, Keeper. But a law needs a second law to keep it honest. I want Kharzul to sign it with me. Start five research projects; we must write it well.` |  |
| 58 | `A law needs a hall. Start ten builds, square and true.` |  |
| 59 | `Kharzul does not read letters. He reads deeds. Answer three of the day's tidings, fairly, and the island will tell him.` |  |
| 60 | `He wants to see the law hold on the roads. Take four Passes or shrines under my seal.` |  |
| 61 | `An alliance laughs at our law and besieges what you hold. Break one siege. Laughter is not a defence.` |  |
| 62 | `Kharzul asks for iron as his price. Find two caravans and take it for him, lawfully if you can.` |  |
| 63 | `Your champions will witness the signing. Let them lead twelve victories, so their names mean something on the page.` |  |
| 64 | `We sign at the Godwell. Hold two Gates at the same time, Keeper, and let both gods walk in under your banner.` |  |
| 67 | `Cold-forge red` |  |
| 67 | `Pearl white` |  |
| 67 | `Grafted green` |  |
| 67 | `Unlit violet` |  |
| 67 | `Second-law gold` |  |
| 75 | `The Marshal's Last Campaign` |  |
| 76 | `“Keeper. You will have heard of me. Twenty years I have marched for the Covenant, and never lost a field. I do not intend to start with you. Varga Ironvow.”` |  |
| 77 | `“My father was a smith in Anvilhold. Ashmaw ate the city, and him in it. I was nine. I learned that iron is the only thing that stays. That is why we keep what we take. Varga.”` |  |
| 78 | `“My captains say you fight well. My captains are paid to say what is true. I find that I would rather not have heard it. Varga.”` |  |
| 79 | `“A truce kept is a contract, and the Covenant honours contracts. From today our banners stand beside yours. Do not make me regret the ink. Varga Ironvow, your ally.”` |  |
| 80 | `“You took our Timber's worth of peace and broke it on our caravans. The Covenant does not forget a broken contract. Neither do I. Varga.”` |  |
| 81 | `“Two sieges broken. My engineers are dead or ashamed. I am going home to Anvilhold's ashes to think. Keep the field, Keeper; you earned it. Varga.”` |  |
| 82 | `“The campaign is over and the Covenant still stands where it stood. Twenty years, and never lost a field. Varga Ironvow.”` |  |
| 83 | `The Lady's Wager` |  |
| 84 | `“Dear Keeper, a confession: I wagered my sister a pearl that you would not last the Age. Do prove me wrong; I dislike that sister. Ondine.”` |  |
| 85 | `“The House of the Drowned Moon was a court once, under the sea, before Merrowen drowned it. We are what floated up. We are very good at floating. Ondine.”` |  |
| 86 | `“My sister says you are winning. My sister is a liar, but she is rarely wrong. How tiresome. Ondine.”` |  |
| 87 | `“Dear Keeper, you signed and you kept your word to the letter. I shall have to buy my sister a new pearl. From now on the House counts you a friend. Lady Ondine Moonmere.”` |  |
| 88 | `“Dear Keeper, you signed our peace and then raided our caravans under it. The moon forgets no debt. Neither, I am afraid, do I. Ondine.”` |  |
| 89 | `“Our sieges broke on your walls, Keeper, twice. I have lost the wager and my sister is unbearable. Well played. Ondine.”` |  |
| 90 | `“The war is over and the House is still afloat. My sister owes me a pearl. Do write. Ondine.”` |  |
| 91 | `The Thorn's Bargain` |  |
| 92 | `“Friend! Grell here. Everyone else is busy killing you; I thought I would see if there is money in it. There is always money in it. Grell.”` |  |
| 93 | `“I was a bandit, friend, on the timber road. Then I noticed the lords were the bigger bandits, and better paid. So I founded an alliance. Grell.”` |  |
| 94 | `“Business is slow. Your caravan guards are too good. I may have to start being honest. Grell.”` |  |
| 95 | `“A deal kept, friend! You have no idea how rare that is. The Thornbound will look the other way for you, for good. Grell Thornhand.”` |  |
| 96 | `“You paid the toll and robbed the toll-house. Friend, that is my move. Nobody steals my moves. Grell.”` |  |
| 97 | `“Two of my sieges broken, and my best thieves in your cells. I am retiring, friend. For a week. Grell.”` |  |
| 98 | `“Another Age, another profit. No hard feelings, friend. Grell Thornhand.”` |  |
| 104 | `Their alliance is with you now: a gift came with the letter.` |  |
| 105 | `They are beaten, and their Dominion pays for it.` |  |
| 106 | `They did not forgive it: the truce broke that day, and their siege came at once.` |  |

### scripts/game/season.gd

| Line | String | Marks |
|---|---|---|
| 9 | `Awakening` |  |
| 10 | `Raise your city, grow your seed and hunt the Hollow. The Outer Passes open on day {pass_day}.` |  |
| 11 | `Shrine Wars` |  |
| 12 | `The inner Passes and the shrines open. A shrine pays Faith while you hold it, and every {shrine_h} hours a rival alliance may come and take one from you.` |  |
| 14 | `The Hollow Tide` |  |
| 15 | `Lairs grow {up} levels stronger and fill up faster. Every {tide_h} hours the Hollow take back a Pass or a shrine. About once a day a horde marches on your city, bigger each time, the last one with a Behemoth.` |  |
| 17 | `Ascension` |  |
| 18 | `The Godwell's Gates open. Each Gate earns 1 Dominion a minute, the Heart 6 for whoever also holds 2 Gates. Rivals storm what you hold. The most Dominion at the end wins the Age, and that can be a rival.` |  |
| 20 | `Interregnum` |  |
| 21 | `The Age is decided. The winner's god ascends, rewards go out and the next Age waits for you.` |  |
| 35 | `The Hollow Tide` |  |
| 44 | `The Iron Covenant` |  |
| 45 | `House of the Drowned Moon` |  |
| 46 | `The Thornbound` |  |
| 51 | `Age of Plenty` |  |
| 51 | `+20% resources gathered` |  |
| 52 | `Age of Ash` |  |
| 52 | `+10% Faith from every source` |  |
| 53 | `Age of Storms` |  |
| 53 | `divine powers recharge 20% faster` |  |
| 54 | `Age of Iron` |  |
| 54 | `your troops take 10% less damage` |  |
| 55 | `Age of the Hunt` |  |
| 55 | `Hollow lairs come back 30% faster` |  |
| 61 | `Ascended` |  |
| 62 | `Exalted` |  |
| 63 | `Exalted` |  |
| 64 | `Steadfast` |  |
| 101 | `The Godwell is yours. Your god drinks from it, and its statue will stand on the rim in the Ages to come.` |  |
| 102 | `Second of four. The Godwell went to: %s.` | name |
| 102 | `Third of four. The Godwell went to: %s.` | name |
| 103 | `Last of four. The Godwell went to: %s.` | name |
| 120 | `This Pass opens on day %d of the Age.` |  |
| 123 | `The shrines open on day %d (Shrine Wars).` |  |
| 126 | `Opens in Ascension (days 43-54).` |  |
| 132 | `The Age of Plenty. The fields of Vael wake heavy with grain, and every seed on the island stirs at once. Fill your granaries, Keeper. A hungry army never reached the Godwell.` |  |
| 133 | `The inner Passes crack open. Beyond them the old shrines are glowing, and the rival alliances race for them with full granaries behind them.` |  |
| 134 | `The Hollow smell the harvest. They pour out of the earth to take back what the living have grown. Hold what you have.` |  |
| 135 | `The Godwell's Gates stand open. The Maker's heart beats under the island, and it will answer the god who holds its Gates the longest.` |  |
| 136 | `The Age of Plenty ends. The winner's god drinks from the Godwell, and the fields fall quiet until the next sowing.` |  |
| 138 | `The Age of Ash. Grey rain falls on the old battlefields, and the seeds drink it like wine. Faith runs hotter this Age.` |  |
| 139 | `The shrines burn through the ash like beacons. Every Keeper on the island can see them, and so can every rival.` |  |
| 140 | `The ash wakes the Hollow too. They rise from the cinders in their thousands.` |  |
| 141 | `The Gates open through a curtain of smoke. Whoever holds the Heart will decide whether the next Age is fire or flower.` |  |
| 142 | `The ash settles. The Godwell has its Maker, and the island breathes again.` |  |
| 144 | `The Age of Storms. Lightning walks the coasts, and the gods' powers come back faster in the charged air.` |  |
| 145 | `Storms batter the mountain walls until the inner Passes give way. The shrines hum with thunder.` |  |
| 146 | `The Hollow ride the storm surge inland. Every ring floods with them.` |  |
| 147 | `The eye of the storm sits over the Godwell. Six Gates, one Heart, and every rival alliance on the march.` |  |
| 148 | `The storms break. In the quiet one god rises over the Godwell, taller than the last of the clouds.` |  |
| 150 | `The Age of Iron. The mines run deep, the smiths work day and night, and a soldier in this Age is hard to kill.` |  |
| 151 | `Iron columns march through the inner Passes. Taking a shrine is the easy part this Age. Keep it.` |  |
| 152 | `The Hollow break on iron walls, and come again, and break again. Some walls will not hold.` |  |
| 153 | `Shield to shield, the alliances close on the Godwell. Nobody here knows how to step back.` |  |
| 154 | `The iron cools. The Pantheon remembers who held.` |  |
| 156 | `The Age of the Hunt. The Hollow breed fast this Age, and every lair fills again before the blood is dry. Good hunting means fast-growing gods.` |  |
| 157 | `The Heartlands teem with Hollow, and the shrines lie behind them. The best hunters will get there first.` |  |
| 158 | `All Age you have hunted the Hollow. Now they have learned the way to your city.` |  |
| 159 | `The Godwell calls the greatest hunt of all: six Gates and the Heart, against every rival on the island.` |  |
| 160 | `The hunt is over. The trophies are counted, the fires burn low, and one god goes up to the Godwell to drink.` |  |

### scripts/game/sfx.gd

| Line | String | Marks |
|---|---|---|
| 41 | `Music` |  |
| 41 | `Ambient` |  |
| 41 | `Battle` |  |
| 41 | `Ui` |  |
| 41 | `Voice` |  |
| 78 | `Ui` |  |

### scripts/game/sfx_bus.gd

| Line | String | Marks |
|---|---|---|
| 9 | `Sfx` |  |

### scripts/game/tidings.gd

| Line | String | Marks |
|---|---|---|
| 27 | `A merchant from the far coast` |  |
| 27 | `A merchant with a string of mules asks to trade at your gate. He wants Timber and pays in Stone, and he says he knows a fair price when he sees one.` |  |
| 28 | `Trade Timber for Stone` |  |
| 28 | `The mules leave lighter, and your quarry yard is fuller.` |  |
| 29 | `Send him on` |  |
| 29 | `The merchant shrugs and takes the coast road.` |  |
| 30 | `A champion, lost` |  |
| 30 | `A wounded champion of a fallen city limps to your gate. She asks for bread, a bed and a week. She says she can pay you back in her own coin.` |  |
| 31 | `Shelter her` |  |
| 31 | `She leaves at dawn, healed, and leaves her seal behind: Sigils for your champions.` |  |
| 32 | `Close the gate` |  |
| 32 | `She limps on. Your watchmen do not look at each other.` |  |
| 33 | `The harvest festival` |  |
| 33 | `The farmers want a festival. They will dance either way, but they would dance harder with your Grain on the tables.` |  |
| 34 | `Pay for the feast` |  |
| 34 | `The feast is loud and long. For half a day your fields and camps make 15% more.` |  |
| 35 | `Tax the fair` |  |
| 35 | `The tax is paid, and the barracks sulk: for half a day troops train 10% slower.` |  |
| 36 | `Sickness in the barracks` |  |
| 36 | `A fever runs through the barracks. The healers can stop it, if they have Grain for broth and the sick are kept apart. Left alone, it will take some of your troops.` |  |
| 37 | `Pay the healers` |  |
| 37 | `The fever breaks. Nobody died.` |  |
| 38 | `Let it run its course` |  |
| 38 | `The fever burns out, and takes some of your troops with it.` |  |
| 39 | `A star fell` |  |
| 39 | `A star fell in the hills last night. It is still warm. The miners want to dig it out; the priests want to leave it where the sky put it.` |  |
| 40 | `Dig it out` |  |
| 40 | `The star is iron all through. Ore for the forge, and Relics in the core.` |  |
| 41 | `Leave it as a sign` |  |
| 41 | `Pilgrims come to see it: for half a day every source of Faith pays 20% more.` |  |
| 42 | `A deserter army` |  |
| 42 | `A company of deserters camps in sight of your walls. Their captain says they are tired of fighting for lords who never paid them. They would fight for you, for bread.` |  |
| 43 | `Take them in` |  |
| 43 | `The deserters swear to your banner. Your army is larger.` |  |
| 44 | `Turn them away` |  |
| 44 | `They break camp before dawn. Someone else will feed them.` |  |
| 45 | `A Hollow nest found` |  |
| 45 | `Hunters found a Hollow nest about to hatch. If you stir it now, the Hollow pour out over a whole stretch of land: harder lairs, but richer ones. Or you can burn it quietly while it is small.` |  |
| 46 | `Stir the nest` |  |
| 46 | `The nest bursts. A Hollow wave floods a stretch of the island: lairs there fight harder and pay more.` |  |
| 47 | `Burn it while small` |  |
| 47 | `The nest burns. The priests call it a good deed, and Faith follows.` |  |
| 48 | `A lost caravan` |  |
| 48 | `A caravan lost its way in the night and the Hollow are on its trail. Its master begs for an escort and promises a share of the goods.` |  |
| 49 | `Send an escort` |  |
| 49 | `The caravan waits at a field for your march. Find it on the world map.` |  |
| 50 | `Leave it to luck` |  |
| 50 | `Nobody hears of the caravan again.` |  |
| 51 | `Pilgrims at the gate` |  |
| 51 | `Pilgrims on the road to the Godwell ask for food and a roof for the night. They have nothing to pay with but prayers.` |  |
| 52 | `Feed them` |  |
| 52 | `They pray all night, loudly. Your god hears every word.` |  |
| 53 | `Keep the gate shut` |  |
| 53 | `The pilgrims sleep on the road and pray for someone else.` |  |
| 54 | `A wandering smith` |  |
| 54 | `A smith with a cart of tools offers a day's work at your forges. He wants paying in Ore, and he says your blades will thank you.` |  |
| 55 | `Hire him for a day` |  |
| 55 | `The blades ring sharper: for half a day your troops strike 8% harder.` |  |
| 56 | `We have smiths` |  |
| 56 | `The smith rolls his cart on to the next town.` |  |
| 57 | `The river rises` |  |
| 57 | `The river is rising after the rains. Levees of Stone would hold it. Without them it will take the low granaries.` |  |
| 58 | `Build levees` |  |
| 58 | `The levees hold. The river goes back to its bed.` |  |
| 59 | `Let the river take its share` |  |
| 59 | `The water takes the low granaries and the Grain in them.` |  |
| 60 | `Bandits on the road` |  |
| 60 | `Bandits hold the timber road and stop every cart. Your garrison could clear them out, or you could pay them to move on.` |  |
| 61 | `Send the garrison` |  |
| 61 | `The bandits run, and leave their loot behind.` |  |
| 62 | `The bandits were more than the scouts said. Your garrison comes back smaller.` |  |
| 63 | `Pay them off` |  |
| 63 | `The bandits take the Grain and the road is open again.` |  |
| 64 | `An oracle at the well` |  |
| 64 | `An old woman at the well says she can see how long things will take, and make them shorter, for a little Faith.` |  |
| 65 | `Pay for a reading` |  |
| 65 | `She looks at your builders and laughs. You get a one-hour speed-up.` |  |
| 66 | `Send her away` |  |
| 66 | `She leaves, still laughing.` |  |
| 67 | `Behemoth tracks` |  |
| 67 | `Herders found tracks as wide as a hut. Something huge passed in the night. You could follow it, or hide the herds and wait.` |  |
| 68 | `Follow the tracks` |  |
| 68 | `Your scouts found it: a Behemoth stands at a lair for a few hours. Find it on the world map.` |  |
| 69 | `Hide the herds` |  |
| 69 | `The herds stay safe and fat: for half a day your fields and camps make 5% more.` |  |
| 70 | `An envoy asks for passage` |  |
| 70 | `An envoy of %s asks to cross your lands with a column of carts. They offer Grain for the right, and swear the carts hold nothing but goods.` | name |
| 71 | `Let them pass` |  |
| 71 | `The carts roll through. Your captains count soldiers among the drivers: for half a day your troops take 5% more damage.` |  |
| 72 | `Search the carts` |  |
| 72 | `Under the cloth: weapons. You keep them, and the envoy leaves without a word.` |  |
| 73 | `Grain, nothing but Grain. The envoy leaves offended.` |  |
| 74 | `Scholars from the ruins` |  |
| 74 | `Scholars ask for money to dig in an old ruin outside your walls. They are sure there is something down there. Scholars are always sure.` |  |
| 75 | `Fund the dig` |  |
| 75 | `They found it: old gear, rusted but whole. Relics for your forge.` |  |
| 76 | `Not this year` |  |
| 76 | `The scholars go to dig somewhere else.` |  |
| 77 | `A dry summer` |  |
| 77 | `No rain for weeks. Wells lined with Stone would keep the fields green; without them the harvest will be thin for a while.` |  |
| 78 | `Dig wells` |  |
| 78 | `The wells are deep and the water is sweet. The fields stay green.` |  |
| 79 | `Ration and wait` |  |
| 79 | `The fields wilt: for half a day they make 15% less.` |  |
| 80 | `A champions' tournament` |  |
| 80 | `Champions from all over the island want to hold a tournament in your city. Hosting is costly, but the winner's seal is worth having.` |  |
| 81 | `Host the tournament` |  |
| 81 | `Three days of jousting. Sigils for your champions, and your troops strike 5% harder for half a day.` |  |
| 82 | `Decline politely` |  |
| 82 | `The tournament goes to another city.` |  |
| 83 | `A Hollow fog` |  |
| 83 | `A grey fog creeps out of the lairs. Inside it, the Hollow feel no pain. Beacons fed with Faith would burn it off.` |  |
| 84 | `Light the beacons` |  |
| 84 | `The beacons burn all night. By morning the fog is gone.` |  |
| 85 | `Wait it out` |  |
| 85 | `The fog stays for half a day: your troops take 8% more damage in it.` |  |
| 86 | `A relic in the market` |  |
| 86 | `A trader is selling a relic in the market: a helm that he swears was worn by a god's champion. He wants Ore for it.` |  |
| 87 | `Buy the relic` |  |
| 87 | `The helm is real. The forge will make something of it.` |  |
| 88 | `It is a fake` |  |
| 88 | `Perhaps. You will never know.` |  |
| 89 | `Two moons` |  |
| 89 | `Two moons rose last night. The priests want a vigil; the people want a holiday. Both want Grain.` |  |
| 90 | `Hold a vigil` |  |
| 90 | `The vigil lasts until dawn: for half a day Faith pays 15% more.` |  |
| 91 | `Declare a holiday` |  |
| 91 | `Rested builders work harder: for half a day they build 10% faster.` |  |
| 92 | `Refugees from the west` |  |
| 92 | `Families from a burned city ask to settle by your walls. They are hungry, but they know how to work a field.` |  |
| 93 | `Take them in` |  |
| 93 | `They work hard: for half a day your fields and camps make 10% more.` |  |
| 94 | `Point them to the alliances` |  |
| 94 | `They walk on, to cities richer than yours.` |  |
| 95 | `Rival scouts caught` |  |
| 95 | `Your watch caught scouts of %s mapping your walls. Their alliance will pay to have them back. Or you could let them go, and let them tell what they saw.` | name |
| 96 | `Ask a ransom` |  |
| 96 | `The ransom came in carts, with a cold letter.` |  |
| 97 | `Show them the walls and let them go` |  |
| 97 | `They saw strong walls and they will say so: for half a day your troops take 5% less damage.` |  |
| 98 | `A cartographer's maps` |  |
| 98 | `A cartographer offers maps of the island's back roads, drawn by her own feet. With them your marches would find the short ways.` |  |
| 99 | `Buy her maps` |  |
| 99 | `The maps are good: for half a day your marches move 15% faster.` |  |
| 100 | `We know the roads` |  |
| 100 | `She rolls up her maps and sells them to someone else.` |  |
| 123 | `The nest bursts, and its Hollow join the wave that already floods the island. No second wave comes.` |  |
| 124 | `Another caravan already waits at a field, and one is all your scouts can watch. This one turns back for home.` |  |
| 125 | `The maps were true, but another caravan is on the road already, and theirs stays at home until it is gone. Your ambush comes to nothing.` |  |
| 126 | `It was no new Behemoth: this one already stands at a lair, and its letter says for how long. No second one comes.` |  |
| 237 | `Answer within a day.` |  |
| 253 | `Not enough resources` |  |
| 265 | `Already answered.` |  |
| 267 | `The offer has run out.` |  |
| 271 | `Not enough resources` |  |
| 335 | `Nothing comes of it: the island is quiet just now.` |  |
| 392 | `Fields and camps %s` | name |
| 392 | `Training %s` | name |
| 392 | `Building %s` | name |
| 393 | `March speed %s` | name |
| 393 | `Faith %s` | name |
| 393 | `Attack %s` | name |
| 393 | `Damage taken %s` | name |
| 393 | `Lair loot %s` | name |
| 412 | `Mood of the realm: %s` | name |
| 442 | `A builders' blessing` |  |
| 442 | `Every builder is at work and the scholars are busy. Your god lends them a hand: a 5-minute speed-up. Use it on any build, research or training.` |  |

### scripts/game/tidings_more.gd

| Line | String | Marks |
|---|---|---|
| 17 | `A voice in the old well` |  |
| 17 | `Children say the old well in the market talks at night. The priests say it is a spirit, and that it is thirsty for Faith, not water.` |  |
| 18 | `Pour Faith into the well` |  |
| 18 | `The well drinks the Faith and goes quiet. Something down there owes you now.` |  |
| 19 | `Cap the well` |  |
| 19 | `The masons cap the well. The market is quiet at night again.` |  |
| 20 | `A Hollow whelp that does not bite` |  |
| 20 | `Hunters brought back a Hollow whelp no bigger than a dog. It does not bite. It follows the children and eats ash. The priests want it dead.` |  |
| 21 | `Let the children keep it` |  |
| 21 | `The whelp sleeps in the barracks straw. Nobody is quite comfortable.` |  |
| 22 | `Give it to the priests` |  |
| 22 | `The priests burn it at noon. The children do not speak to you for a day.` |  |
| 23 | `The old bridge groans` |  |
| 23 | `The stone bridge on the east road groans under every cart. The masons say it will hold for a season, or a week. They are not sure which.` |  |
| 24 | `Rebuild it` |  |
| 24 | `New stone, new rails: for twelve hours your marches move 10% faster.` |  |
| 25 | `Let it stand` |  |
| 25 | `The bridge groans on. Carts cross it one at a time.` |  |
| 26 | `The bridge fell, with a timber cart on it. The river has the Timber now.` |  |
| 27 | `A bard at the gate` |  |
| 27 | `A bard wants to stay the winter and make a song of your god's deeds. He eats a lot, and he sings louder than he eats.` |  |
| 28 | `Keep him for the winter` |  |
| 28 | `The song is long and mostly true: for half a day every source of Faith pays 10% more.` |  |
| 29 | `Pay him to leave` |  |
| 29 | `He takes the Grain, and sings of your meanness in every tavern south of here.` |  |
| 30 | `A hermit on the mountain` |  |
| 30 | `A hermit sends word that he will teach your champion one thing, once. He asks for Faith, and for the champion to come alone.` |  |
| 31 | `Send your champion` |  |
| 31 | `Your champion comes back quieter, and better: three battles' worth of learning in one night.` |  |
| 32 | `Champions do not climb` |  |
| 32 | `The hermit does not send word again.` |  |
| 33 | `Dice in the barracks` |  |
| 33 | `A travelling gambler has a dice game going with your captains. Now he wants to play your treasurer, for Ore.` |  |
| 34 | `Let the treasurer play` |  |
| 34 | `The treasurer wins. The gambler leaves with empty pockets.` |  |
| 35 | `The gambler wins, and leaves with Ore he never dug.` |  |
| 36 | `Run him out of town` |  |
| 36 | `The captains grumble, and the dice go back in the drawer.` |  |
| 37 | `Wolves at the herds` |  |
| 37 | `A pack of grey wolves takes a calf every night. The herders want soldiers; the carpenters say a good fence costs less.` |  |
| 38 | `Hunt the wolves` |  |
| 38 | `The pack is gone, and the pelts sell well.` |  |
| 39 | `The wolves were cleverer than the hunters. Not all of them came back.` |  |
| 40 | `Build fences` |  |
| 40 | `The fences go up and the herds grow fat: for half a day your fields and camps make 5% more.` |  |
| 41 | `A moneylender's offer` |  |
| 41 | `A moneylender from the coast offers Grain now, against a promise. In three days he will come back for more than he gave.` |  |
| 42 | `Take the loan` |  |
| 42 | `The Grain is in your granaries. The moneylender writes your name in a small black book.` |  |
| 43 | `We pay our own way` |  |
| 43 | `He bows and goes, to try the next city.` |  |
| 44 | `A wandering champion's challenge` |  |
| 44 | `A wandering champion with a broken shield stands at your gate. She wants to fight your best, alone, at noon. She says she has never lost.` |  |
| 45 | `Accept the duel` |  |
| 45 | `Your champion wins, barely, and learns a great deal. She pries the seal off her broken shield and gives it up: Sigils to spend.` |  |
| 46 | `Your champion loses, and learns from it. She laughs, takes nothing, and walks on.` |  |
| 47 | `Refuse the duel` |  |
| 47 | `She spits in the dust and goes looking for braver gates.` |  |
| 48 | `A drillmaster for hire` |  |
| 48 | `An old drillmaster who trained the guards of three kings offers to drill your recruits for a day, for Grain and a bed.` |  |
| 49 | `Hire him` |  |
| 49 | `He shouts from dawn to dusk: for twelve hours your troops train 15% faster.` |  |
| 50 | `Our sergeants will do` |  |
| 50 | `He takes his stick and his shouting elsewhere.` |  |
| 51 | `A travelling healer` |  |
| 51 | `A healer with a cart of herbs offers to work in your Hospital for a day. She wants Faith, because, she says, herbs do not work without it.` |  |
| 52 | `Let her work` |  |
| 52 | `She works all night. A third of your wounded walk back to the barracks.` |  |
| 53 | `We have healers` |  |
| 53 | `She clicks her tongue at your Hospital and drives on.` |  |
| 54 | `A mine shaft caved in` |  |
| 54 | `A shaft of the old mine caved in with miners inside. You can hear them knocking. Digging them out takes Timber for props.` |  |
| 55 | `Dig them out` |  |
| 55 | `The props hold and the miners come up blinking. They say they saw something down there.` |  |
| 56 | `Seal the shaft` |  |
| 56 | `The shaft is sealed. The city mourns: for twelve hours your builders work 10% slower.` |  |
| 59 | `Kharzul's cold anvil` |  |
| 59 | `“My anvil is cold, Keeper, and a cold anvil shames us both. Feed it Ore and every blade you own will bite. Starve it, and my smoke will choke your builders.”` |  |
| 60 | `Feed the anvil` |  |
| 60 | `The forge roars all day: for half a day your troops strike 10% harder.` |  |
| 61 | `The anvil can wait` |  |
| 61 | `Kharzul's anger smokes the forges black. The builders cough: for twelve hours they work 5% slower.` |  |
| 62 | `Merrowen's favour` |  |
| 62 | `“A favour, darling. I can make the rivers run your way for half a day, or keep them still so your fields can drink. Not both. Even I have rules.”` |  |
| 63 | `Rivers that run our way` |  |
| 63 | `The rivers carry your marches: for half a day they move 20% faster.` |  |
| 64 | `Still water for the fields` |  |
| 64 | `The fields drink deep: for half a day your fields and camps make 10% more.` |  |
| 65 | `Sylvara's grove` |  |
| 65 | `“Little one, plant me a grove by the walls. A small one. Give it Timber for a fence and three days, and it will give you something back.”` |  |
| 66 | `Plant the grove` |  |
| 66 | `Saplings by the wall, a fence round them. Sylvara hums.` |  |
| 67 | `No room by the walls` |  |
| 67 | `“Then I will plant it somewhere else,” she says, and you feel her look away.` |  |
| 68 | `Nocthis has a secret` |  |
| 68 | `“I heard something in the dark about %s, Keeper. It costs Faith to repeat. Secrets are not free between friends. Especially between friends.”` | name |
| 69 | `Buy the secret` |  |
| 69 | `Now you know where they strike, and when: for half a day your troops take 8% less damage.` |  |
| 70 | `Keep your Faith` |  |
| 70 | `“As you like,” says Nocthis. He sounds pleased. He usually does.` |  |
| 71 | `Solenne holds court` |  |
| 71 | `“The farmers and the masons quarrel over the market square, Keeper. Judge them. The law must favour one; justice will forgive you.”` |  |
| 72 | `Favour the farmers` |  |
| 72 | `The farmers keep the square: for half a day your fields and camps make 10% more.` |  |
| 73 | `Favour the masons` |  |
| 73 | `The masons keep the square: for half a day your builders work 10% faster.` |  |
| 76 | `Granaries to the roof` |  |
| 76 | `The Age of Plenty has filled every granary to the roof, and the Grain at the bottom is rotting. Traders will take it for Timber and Stone, at a poor price.` |  |
| 77 | `Trade the old Grain` |  |
| 77 | `The old Grain goes out by the cartload, and Timber and Stone come in.` |  |
| 78 | `Feed it to the herds` |  |
| 78 | `The cattle eat like lords: for twelve hours your fields and camps make 5% more.` |  |
| 79 | `Ash in the wells` |  |
| 79 | `Ash fell all night and lies grey in every well. The water tastes of cinders, and the troops will not drink it.` |  |
| 80 | `Line the wells with Stone` |  |
| 80 | `Clean stone, clean water. The troops drink.` |  |
| 81 | `Drink it anyway` |  |
| 81 | `The troops drink, and cough: for half a day they train 10% slower.` |  |
| 82 | `Glass in the dunes` |  |
| 82 | `Lightning struck the dunes all night. This morning the beach is covered in green glass, and some of it hums.` |  |
| 83 | `Gather the humming glass` |  |
| 83 | `The glass sings in the forge. The smiths get their Relics, the priests their Faith.` |  |
| 84 | `Leave it to the storm` |  |
| 84 | `The next tide takes the glass back.` |  |
| 85 | `Iron under the market` |  |
| 85 | `Workmen digging a drain under the market struck iron. The vein runs right under the stalls.` |  |
| 86 | `Dig up the market` |  |
| 86 | `Ore piles up in the square, and the stalls stand in mud: for half a day your fields and camps make 5% less.` |  |
| 87 | `Leave the market be` |  |
| 87 | `The traders thank you with a gift to the temple.` |  |
| 88 | `The bone horn` |  |
| 88 | `Hunters found a horn of bone in a lair. They say whoever blows it calls a Behemoth, and whoever kills that Behemoth is remembered.` |  |
| 89 | `Blow the horn` |  |
| 89 | `The note rolls on and on, and something in the hills answers. A Behemoth has come down to a lair: its letter says where.` |  |
| 90 | `Hang it in the temple` |  |
| 90 | `The horn hangs over the altar. Pilgrims come to look at it.` |  |
| 93 | `Sellswords between masters` |  |
| 93 | `A company of sellswords that fought for %s is between masters. They will march under your banner for Grain and Ore, paid up front.` | name |
| 94 | `Hire them` |  |
| 94 | `Their captain swears on his purse, and his company falls in behind your banner.` |  |
| 95 | `Send them away` |  |
| 95 | `They ride off to find a richer war.` |  |
| 96 | `A cook with news` |  |
| 96 | `A woman who says she cooks for %s offers to tell you where their next host will strike. She wants Faith, and a house far from the war.` | name |
| 97 | `Pay her` |  |
| 97 | `Her news was good: for half a day your troops take 10% less damage.` |  |
| 98 | `Hold her as a spy` |  |
| 98 | `She carried a captain's seal. You keep it, and her.` |  |
| 99 | `The war widows` |  |
| 99 | `Women whose husbands fell in the war stand at the granary door. They ask for Grain for the winter, and they will not leave without an answer.` |  |
| 100 | `Open the granary` |  |
| 100 | `The temple is full that night: for half a day every source of Faith pays 15% more.` |  |
| 101 | `Keep the granary shut` |  |
| 101 | `Their sons are in your barracks, and they heard: for half a day troops train 10% slower.` |  |
| 102 | `A captain changes sides` |  |
| 102 | `A captain of %s rode in alone at night. He offers their war plans for a place in your army. He may be lying.` | name |
| 103 | `Take him in` |  |
| 103 | `He gives you a roll of maps and one name. In two days you will know whether they were true.` |  |
| 104 | `Send him back in chains` |  |
| 104 | `His alliance pays for him in Sigils, and says nothing else.` |  |
| 105 | `Forges through the night` |  |
| 105 | `The smiths offer to keep the forges lit all night, for the war. They need Timber for the fires.` |  |
| 106 | `Keep the forges lit` |  |
| 106 | `Hammers all night: for half a day your troops strike 6% harder and train 10% faster.` |  |
| 107 | `Let them sleep` |  |
| 107 | `The forges go dark at sunset, as always.` |  |
| 108 | `A banner for the Gates` |  |
| 108 | `The weavers made a war banner for the Godwell's Gates, gold on black. Flying it would tell the island who means to hold them.` |  |
| 109 | `Fly it at the Gates` |  |
| 109 | `The banner flies: for half a day your troops strike 5% harder and take 5% less damage.` |  |
| 110 | `Keep it folded` |  |
| 110 | `The banner goes into a chest, for a better day.` |  |
| 113 | `The well remembers` |  |
| 113 | `The old well spoke again last night, clearly this time. It remembers your Faith and offers a gift: quick hands for your builders, or its blessing on your altar.` |  |
| 114 | `Ask for quick hands` |  |
| 114 | `Something laughs in the water. You get a one-hour speed-up.` |  |
| 115 | `Ask for a blessing` |  |
| 115 | `The altar shines wet: for half a day every source of Faith pays 20% more.` |  |
| 116 | `The whelp has grown` |  |
| 116 | `The Hollow whelp is as big as a pony now, and it sniffs at the hills. The hunters think it smells its own kind. It would lead them there.` |  |
| 117 | `Let it lead the hunters` |  |
| 117 | `It led them to a nest full of stolen gear, and came home wagging its ash-grey tail.` |  |
| 118 | `It led them to its mother. The hunters who came back will not talk about it.` |  |
| 119 | `Set it free` |  |
| 119 | `It looks back once, and runs. For half a day the Hollow seem distracted: their lairs pay 10% more.` |  |
| 120 | `The moneylender returns` |  |
| 120 | `The moneylender is back with his black book. He wants his Grain, with interest, as promised. If you will not pay, his men will take it.` |  |
| 121 | `Pay him back` |  |
| 121 | `Paid in full. He crosses out your name, a little sadly.` |  |
| 122 | `Refuse to pay` |  |
| 122 | `His hired men take Grain from the granaries, and more besides. The farmers are frightened: for half a day your fields and camps make 10% less.` |  |
| 123 | `The miners' vein` |  |
| 123 | `The miners you dug out went back down without being asked. Where the shaft fell, they found a vein of ore. They want props and a share.` |  |
| 124 | `Props and a share` |  |
| 124 | `The vein is rich: Ore comes up by the cartload.` |  |
| 125 | `Close the mine for good` |  |
| 125 | `The miners shrug and quarry stone instead.` |  |
| 126 | `Sylvara's grove is grown` |  |
| 126 | `“My grove is grown, little one. Feel it breathe. Will you take its fruit, or let it sing to your wounded?”` |  |
| 127 | `Take the fruit` |  |
| 127 | `Baskets of fruit for the granary, and the first of it on the altar.` |  |
| 128 | `Let it sing` |  |
| 128 | `The grove sings all night. Two in five of your wounded wake up healed.` |  |
| 129 | `The captain's maps` |  |
| 129 | `The captain's maps show a supply road of %s. If they are true, a caravan is on it today.` | name |
| 130 | `Ambush the road` |  |
| 130 | `The maps were true. Your scouts found the caravan: raid it on the world map.` |  |
| 131 | `Burn the maps` |  |
| 131 | `The maps burn. The captain swears they were true; you will never know.` |  |

### scripts/game/tutorial.gd

| Line | String | Marks |
|---|---|---|
| 11 | `Tap the Seed to plant your Godseed.` |  |
| 12 | `Build a Farm. Every soldier eats Grain.` |  |
| 13 | `Build a Barracks to train infantry.` |  |
| 14 | `Open the Barracks and train %d Militia.` |  |
| 15 | `A champion has come to fight for your god.` |  |
| 16 | `The Hollow nest next to your city. Tap their lair and attack.` |  |
| 17 | `Your army is marching. The battle opens when it arrives.` |  |
| 18 | `Victory! Your seed drinks the Faith you won.` |  |
| 19 | `Tap a field and send gatherers to bring its harvest home.` |  |
| 27 | `Feed me fire, and I will burn a path to the Godwell.` | voiced |
| 28 | `The deep remembers every shore. Give me your tides.` | voiced |
| 29 | `Root by root, we take back the world.` | voiced |
| 30 | `Every shadow is a door. I will open them all.` | voiced |
| 31 | `Order is a crown. Kneel, and rise with me.` | voiced |
| 34 | `Fire and forge. Troops that hit hard and powers that burn.` |  |
| 35 | `Sea and storm. Marches that arrive early and fogs that hide them.` |  |
| 36 | `Root and beast. Full fields, and troops that heal as they fight.` |  |
| 37 | `Shadow and death. Raise the fallen and slip past guarded Passes.` |  |
| 38 | `Law and light. Shielded troops and a city that builds faster.` |  |
| 52 | `Kael` |  |

### scripts/game/unit_defs.gd

| Line | String | Marks |
|---|---|---|
| 28 | `Seed` |  |
| 28 | `Sapling` |  |
| 28 | `Awakened` |  |
| 28 | `Exalted` |  |
| 28 | `Ascendant` |  |
| 59 | `Militia` |  |
| 59 | `Militia` |  |
| 60 | `Spearmen` |  |
| 63 | `Shieldwardens` |  |
| 67 | `Templars` |  |
| 70 | `Godguard` |  |
| 72 | `Outrider` |  |
| 73 | `Lancers` |  |
| 76 | `Knights` |  |
| 80 | `Dread Riders` |  |
| 84 | `Paragons` |  |
| 88 | `Slinger` |  |
| 89 | `Bowmen` |  |
| 92 | `Longbows` |  |
| 94 | `Arbalests` |  |
| 96 | `Starshot Archers` |  |
| 98 | `Ram` |  |
| 99 | `Catapults` |  |
| 101 | `Trebuchets` |  |
| 103 | `Siege Towers` |  |
| 105 | `Titan Engines` |  |
| 107 | `Ember Sapling` |  |
| 109 | `Ashborn Berserkers` |  |
| 112 | `Stormriders` |  |
| 116 | `Rootbreaker Treants` |  |
| 118 | `Veil Archers` |  |
| 120 | `Sunguard Phalanx` |  |
| 126 | `Militia` |  |
| 126 | `Spearmen` |  |
| 126 | `Shieldwardens` |  |
| 126 | `Templars` |  |
| 126 | `Godguard` |  |
| 136 | `Kael` |  |
| 136 | `Kael Ashbrand` |  |
| 136 | `Legendary` |  |
| 137 | `Burning Charge` |  |
| 138 | `Dorran Slagfist` |  |
| 138 | `Epic` |  |
| 139 | `Molten Bulwark` |  |
| 141 | `Mira Cinderhook` |  |
| 141 | `Epic` |  |
| 142 | `Wallbreaker` |  |
| 143 | `Ysra Embertongue` |  |
| 143 | `Rare` |  |
| 144 | `Flame Volley` |  |
| 145 | `Toma Hearthkeeper` |  |
| 145 | `Rare` |  |
| 146 | `Hearth Song` |  |
| 147 | `Odrin Saltblade` |  |
| 147 | `Legendary` |  |
| 148 | `Riptide Charge` |  |
| 149 | `Nerys Stormcall` |  |
| 149 | `Epic` |  |
| 150 | `Chain Lightning` |  |
| 151 | `Bram Tidewarden` |  |
| 151 | `Epic` |  |
| 152 | `Breakwater` |  |
| 153 | `Kaya Driftwind` |  |
| 153 | `Rare` |  |
| 154 | `Tailwind` |  |
| 155 | `Lio Wavecutter` |  |
| 155 | `Rare` |  |
| 156 | `Undertow` |  |
| 157 | `Oona Briarheart` |  |
| 157 | `Legendary` |  |
| 158 | `Bloom` |  |
| 159 | `Fenn Wildhorn` |  |
| 159 | `Epic` |  |
| 160 | `Stampede` |  |
| 161 | `Sela Thornweave` |  |
| 161 | `Epic` |  |
| 162 | `Thorn Rain` |  |
| 163 | `Hale Barkhide` |  |
| 163 | `Rare` |  |
| 164 | `Barkskin` |  |
| 165 | `Pip Mossfoot` |  |
| 165 | `Rare` |  |
| 166 | `Burrow` |  |
| 167 | `Morvane the Pale` |  |
| 167 | `Legendary` |  |
| 168 | `Night Arrows` |  |
| 169 | `Vesper Shade` |  |
| 169 | `Epic` |  |
| 170 | `Shadowstep` |  |
| 171 | `Silas Gravewhisper` |  |
| 171 | `Epic` |  |
| 172 | `Soul Tithe` |  |
| 173 | `Edda Nightwick` |  |
| 173 | `Rare` |  |
| 174 | `Dread` |  |
| 175 | `Corin Bonelantern` |  |
| 175 | `Rare` |  |
| 176 | `Lantern Light` |  |
| 178 | `Seraphine Dawnspear` |  |
| 178 | `Legendary` |  |
| 179 | `Sunspear` |  |
| 181 | `Tavian Goldhelm` |  |
| 181 | `Epic` |  |
| 182 | `Aegis` |  |
| 184 | `Iria Sunquill` |  |
| 184 | `Epic` |  |
| 185 | `Decree` |  |
| 186 | `Aldric Brightshield` |  |
| 186 | `Rare` |  |
| 187 | `Rally Cry` |  |
| 189 | `Benedikt Lawbringer` |  |
| 189 | `Rare` |  |
| 190 | `Order` |  |
| 192 | `Kael` |  |
| 192 | `Dorran` |  |
| 192 | `Mira` |  |
| 192 | `Ysra` |  |
| 192 | `Toma` |  |
| 192 | `Odrin` |  |
| 192 | `Nerys` |  |
| 192 | `Bram` |  |
| 192 | `Kaya` |  |
| 192 | `Lio` |  |
| 198 | `Ember` |  |
| 198 | `Kharzul, the Burning Hand` |  |
| 199 | `Flameborn` |  |
| 199 | `Kilnwalker` |  |
| 200 | `Tide` |  |
| 200 | `Merrowen, the Drowned Crown` |  |
| 201 | `Leviathan` |  |
| 201 | `Tempest` |  |
| 203 | `Verdant` |  |
| 203 | `Sylvara, Mother of Roots` |  |
| 205 | `Elderwood` |  |
| 205 | `Huntmother` |  |
| 206 | `Umbra` |  |
| 206 | `Nocthis, the Last Whisper` |  |
| 207 | `Reaper` |  |
| 207 | `Wraithlord` |  |
| 209 | `Aurum` |  |
| 209 | `Solenne, the Lawgiver` |  |
| 210 | `Sunknight` |  |
| 210 | `Radiant` |  |
| 217 | `Flameborn` |  |
| 217 | `Flameborn` |  |
| 218 | `Kilnwalker` |  |
| 220 | `Leviathan` |  |
| 221 | `Tempest` |  |
| 223 | `Elderwood` |  |
| 224 | `Huntmother` |  |
| 225 | `Reaper` |  |
| 227 | `Wraithlord` |  |
| 229 | `Sunknight` |  |
| 232 | `Radiant` |  |
| 236 | `Tide Sapling` |  |
| 237 | `Verdant Sapling` |  |
| 238 | `Umbra Sapling` |  |
| 239 | `Aurum Sapling` |  |
| 248 | `Husk` |  |
| 248 | `Husks` |  |
| 250 | `Stonegrubs` |  |
| 252 | `Rotwings` |  |
| 254 | `Hollow Knights` |  |
| 257 | `Dreamweavers` |  |
| 259 | `Pass Guardian` |  |
| 261 | `Tidelord` |  |
| 263 | `Ashmaw` |  |
| 265 | `the Drowned Choir` |  |
| 267 | `Rotroot` |  |
| 269 | `the Bone Bell` |  |
| 271 | `the Gilded Tyrant` |  |
| 274 | `Ashmaw` |  |
| 274 | `Rotroot` |  |
| 516 | `Bowmen` |  |
| 516 | `Kael` |  |
| 646 | `Crushing Blow` |  |
| 675 | `Divine Blow` |  |

### scripts/ui/details.gd

| Line | String | Marks |
|---|---|---|
| 6 | `Infantry` |  |
| 6 | `Cavalry` |  |
| 6 | `Archers` |  |
| 6 | `Siege` |  |
| 8 | `Every troop eats it. Also pays for troops, healing and research.` |  |
| 9 | `Pays for buildings, research, infantry, archers and siege.` |  |
| 10 | `Pays for buildings, cavalry and siege.` |  |
| 11 | `Pays for troops of tier 3 and up, buildings from level 11, research from level 3 and champion gear.` |  |
| 12 | `Grows your god: all the Faith you ever earn counts toward the next stage. Also buys elites and power ranks.` |  |
| 14 | `Grain fields on the map, loot from lairs and lords.` |  |
| 15 | `Timber forests on the map, loot from lairs and lords.` |  |
| 16 | `Stone quarries on the map, loot from lairs and lords.` |  |
| 17 | `Ore mines on the map, loot from lairs of level 4 and up.` |  |
| 18 | `Shrines you hold, Hollow hunts, places you take, Daily Rites and missions.` |  |
| 25 | `Trait: the more it bleeds the harder it strikes, up to %d%% more damage.` |  |
| 27 | `Trait: lightning in every blow, %d%% more damage, and faster than other riders.` |  |
| 29 | `Trait: fights troops at full strength, unlike other siege, and mends %d%% of its health a second.` |  |
| 31 | `Trait: locked shields take %d%% less damage.` |  |
| 33 | `Trait: hard to see and harder to hit, %d%% less damage taken.` |  |
| 42 | `a blow of x%s damage, and half of it on every enemy beside the target.` | name |
| 44 | `hits up to 3 enemies near the target for x%s damage each.` | name |
| 46 | `heals every ally nearby by %d%% of their health.` |  |
| 48 | `allies nearby take %d%% less damage for %d s.` | order |
| 50 | `allies nearby deal %d%% more damage for %d s.` | order |
| 64 | `Their walls fall to your siege.` |  |
| 66 | `Walls stop %d%% of your damage: bring siege.` |  |
| 67 | `Walls still stop %d%% (%d%% with no siege).` | order |
| 73 | `Your march` |  |
| 73 | `The troops picked below. The War Camp sets how many fit.` |  |
| 74 | `Walls` |  |
| 74 | `Stop` |  |
| 74 | `%d%% of your damage` |  |
| 75 | `Passes, Gates, the Heart and the cities of lords have walls. They grow with the level.` |  |
| 76 | `Siege in the march breaks them. They are gone when siege is a tenth of it, weighed by tier: one engine in every ten troops of the same tier.` |  |
| 77 | `More than that is wasted: siege is weak against the troops behind the wall.` |  |
| 101 | `%d Ichor` |  |
| 134 | `a %s (not built)` | name |
| 138 | `In stock` |  |
| 138 | `+%s an hour` | name |
| 140 | `Troops eat` |  |
| 140 | `%d an hour` |  |
| 141 | `Left over` |  |
| 141 | `%+d an hour` |  |
| 143 | `Safe from raids` |  |
| 145 | `Earned ever` |  |
| 146 | `Next stage at` |  |
| 148 | `To collect` |  |
| 149 | `Comes from: %s. %s` | name, order |
| 151 | `%d [shrine held pays\|shrines held pay] %d an hour of it.` | order |
| 153 | `Out of Grain: training and healing have stopped.` |  |
| 160 | `Ichor` |  |
| 160 | `In stock` |  |
| 161 | `Left this week` |  |
| 161 | `%d min` |  |
| 162 | `The blood of broken gods. 1 Ichor finishes 1 minute of building, research or training, up to %d hours a week.` |  |
| 163 | `Comes from Daily Rites, missions, the weekly event and the end of an Age.` |  |
| 163 | `Your speed-ups: %s.` | name |
| 169 | `at home` |  |
| 169 | `recovering, %s` | name |
| 169 | `with a march` |  |
| 171 | `At home: %s.` | name |
| 171 | `no troops` |  |
| 173 | `Wounded: %s.` | name |
| 174 | `Day %d of %d` | order |
| 176 | `Stage` |  |
| 176 | `Marches` |  |
| 176 | `%d of %d` | order |
| 177 | `Troops a march` |  |
| 177 | `Troops eat` |  |
| 177 | `%d Grain an hour` |  |
| 182 | `Your god is Wounded for %s: half the Faith, no powers.` | name |
| 189 | `Arrives in` |  |
| 191 | `Their city` |  |
| 191 | `level %d` |  |
| 192 | `%s attacks` | name |
| 193 | `They are far weaker than your defence.` |  |
| 193 | `They are weaker than your defence.` |  |
| 194 | `They are a match for your defence.` |  |
| 194 | `They are stronger than your defence.` |  |
| 195 | `A horde comes about once a day while the Tide lasts, each bigger than the last. On day 42 a Behemoth walks with it. Beat one for Faith, Relics and Sigils.` |  |
| 196 | `Troops at home, your god, your champion and the Walls defend. Call your marches back before they arrive.` |  |
| 197 | `If the city falls they plunder a quarter of what the Storehouse does not protect, and your god is Wounded for %d hours.` |  |
| 208 | `%s, %s left: %s` | name, order |
| 213 | `At work now` |  |
| 220 | `%s rises to level %d in %s.` | name, order |
| 220 | `build:` | glue |
| 222 | `No builder at work: tap a building to raise it.` |  |
| 224 | `Research %s %d is done in %s.` | name, order |
| 227 | `%d [troop\|troops] in training, all done in %s.` | name, order |
| 229 | `Wounded, healing one by one: %s.` | name |
| 230 | `Your city` |  |
| 230 | `%s stage, day %d` | name, order |
| 231 | `Sanctum` |  |
| 231 | `level %d of %d` | order |
| 232 | `Builders` |  |
| 232 | `%d of %d busy` | order |
| 233 | `Beds free` |  |
| 233 | `Troops home` |  |
| 242 | `Carrying: %s` | name |
| 249 | `Led by %s.` | name |
| 250 | `Attack march` |  |
| 250 | `Gatherers` |  |
| 250 | `Scout` |  |
| 250 | `March` |  |
| 252 | `Troops` |  |
| 252 | `Speed` |  |
| 260 | `Elite` |  |
| 261 | `Godseed` |  |
| 261 | `Tier %d` |  |
| 268 | `%s, Ascendant` | name |
| 270 | `Ember only` |  |
| 273 | `Build the %s` | name |
| 274 | `%s stage` | name |
| 285 | `%s (%d%% more damage)` | name, order |
| 287 | `%s (they deal %d%% more)` | name, order |
| 289 | `walls (a tenth of a march in siege breaks them)` |  |
| 291 | `troops of every kind (x%s damage)` | name |
| 301 | `%d Grain an hour` |  |
| 302 | `At home` |  |
| 309 | `Strong against %s.` | name |
| 309 | `Weak against %s.` | name |
| 311 | `Cost: %s; %s s to train.` | name, order |
| 312 | `Locked. Opens at: %s%s` | name, order |
| 320 | ` (%s Faith earned, Sanctum %d).` | name, glue, order |
| 331 | `Uses it after 5 s of fighting, then every %s s.` | name |
| 332 | `%s: %d%% more health, damage and skill than a Rare champion.` | name, order |
| 338 | `%d of %d` | order |
| 338 | `%d of %d` | order |
| 343 | `The march gets +%d%% attack, +%d%% defence.` | order |
| 345 | `Recruit for` |  |
| 345 | `You have` |  |
| 347 | `Kinship: of your god's domain, so +%d%% health and damage.` |  |
| 354 | `Awakened body of %s` | name |
| 355 | `Strength now` |  |
| 356 | `Health and damage grow with the stage: %s.` | name |
| 357 | `You pick one body for the Age. Only the Rite of Rebirth swaps it (%d left).` |  |
| 366 | `Powers: %s. Elite troop: %s.` | name, order |
| 367 | `You can change your god for free until the seed becomes a Sapling.` |  |
| 374 | `Wakes at` |  |
| 374 | `%d (effect x%.1f)` | order |
| 375 | `Recharges in` |  |
| 377 | `Lasts` |  |
| 380 | `Ready again in %s.` | name |
| 381 | `Asleep until your god is %s.` | name |
| 383 | `Divine power of %s` | name |
| 384 | `Cast it, then tap a place the Hollow hold.` |  |
| 385 | `Cast it, then tap a resource field.` |  |
| 385 | `Works for your whole realm at once.` |  |
| 392 | `Pick one of the two; the pick holds for the Age.` |  |
| 394 | `This is your pick.` |  |
| 396 | `You picked %s. The Rite of Rebirth can swap them (%d left).` | name, order |
| 398 | `Opens when your god is %s.` | name |
| 399 | `%s Aspect of %s` | name, order |
| 400 | `The other: %s, %s.` | name, order |
| 410 | `%s talent` | name |
| 411 | `Rank` |  |
| 411 | `%d of %d` | order |
| 411 | `Points left` |  |
| 412 | `Each rank: %s.` | name |
| 412 | `Works on the marches this champion leads.` |  |
| 413 | `Works for your city while this is your lead champion.` |  |
| 420 | `Next: %s, for %s. Needs Forge level %d (yours: %d).` | name, order |
| 422 | `%s, tier %d` | name, order |
| 422 | `Nothing forged yet` |  |
| 423 | `Relics` |  |
| 423 | `Ore` |  |
| 428 | `Banner` |  |
| 428 | `Opens at` |  |
| 428 | `Keeper level %d` |  |
| 429 | `You are` |  |
| 429 | `level %d` |  |
| 429 | `The colour of the cloth over your city and on your marches. Looks only.` |  |
| 430 | `Keeper levels come from all the Faith you ever earn.` |  |
| 438 | `Saved march %d` |  |
| 439 | `with your god` |  |
| 439 | `without your god` |  |
| 439 | `Empty` |  |
| 440 | `Pick troops below, then tap here to save them.` |  |
| 441 | `Tap to pick these troops from the ones at home. To replace it, switch Save on and tap it.` |  |
| 448 | `%s, level %d of %d` | name, order |
| 456 | `%s of %s` | name, order |
| 459 | `Time` |  |
| 463 | `Now: %s.` | name |
| 465 | `Level %d: %s.` | name, order |
| 467 | `Missing %s.` | name |
| 469 | `The highest level.` |  |
| 477 | `%s a level.` | name |
| 479 | `Level %d costs %s and takes %s.` | plural, name, order |
| 481 | `%s research, level %d of 5` | name, order |
| 486 | `Pays: %s.` | name |

### scripts/ui/intro.gd

| Line | String | Marks |
|---|---|---|
| 8 | `The world of Vael was once a body: the body of the Maker, the first god.` |  |
| 9 | `The five gods who served him killed him, then each other. Their power hardened into seeds.` |  |
| 10 | `A thousand years later, the seeds are waking. One has chosen you.` |  |
| 50 | `Skip` |  |
| 137 | `Choose your god` |  |
| 139 | `You can change your mind for free until your seed becomes a Sapling.` |  |
| 151 | `Plant this seed` |  |
| 229 | `Plant the %s seed` | name |

### scripts/ui/mission_card.gd

| Line | String | Marks |
|---|---|---|
| 110 | `All done` |  |
| 118 | `Day %d` |  |
| 120 | `Sanctum %d` |  |
| 129 | `Your god's missions, one at a time. Tap for the mission: Go takes you there, Claim takes the reward and the next one starts.` |  |
| 132 | `Chapter` |  |
| 132 | `%d of %d: %s` | name, order |
| 133 | `Mission` |  |
| 133 | `%d of %d` | order |
| 136 | `Opens` |  |
| 138 | `Done` |  |
| 138 | `%d of %d` | order |
| 139 | `Pays: %s.` | name |
| 142 | `Missions` |  |
| 143 | `Done: claim the reward.` |  |
| 166 | `Mission done: %s. Claim it in Missions.` | name |
| 169 | `A new mission: %s` | name |
| 201 | `Chapter complete!` |  |
| 201 | `Every mission of the Age is done!` |  |
| 206 | `Chapter %d of %d` | order |
| 227 | `Close` |  |
| 230 | `Chapter %d of %d: %s` | name, order |
| 240 | `Mission %d of %d` | order |
| 262 | `Close` |  |
| 286 | `Claim` |  |
| 288 | `Go` |  |
| 305 | `Reward and the chapter's gifts` |  |
| 305 | `Reward` |  |
| 314 | `Reward` |  |
| 314 | `Pays: %s.` | name |

### scripts/ui/speedup_modal.gd

| Line | String | Marks |
|---|---|---|
| 6 | `Speed up: %s` | name |
| 20 | `%s left   ·   you have %d Ichor` | name, order |
| 32 | `%s speed-up   x%d` | name, order |
| 34 | `Use` |  |
| 42 | `Finish now: %d Ichor` |  |
| 54 | `Close` |  |

### scripts/ui/title.gd

| Line | String | Marks |
|---|---|---|
| 52 | `Plant a god. Take the Godwell.` |  |
| 65 | `Continue` |  |
| 69 | `New realm` |  |
| 70 | `Settings` |  |
| 72 | `Quit` |  |
| 84 | `Prototype build · Season 1` |  |
| 123 | `Waking your realm…` |  |
| 128 | `Planting the Godseed…` |  |
| 130 | `Start a new realm?` |  |
| 131 | `Your current realm (%s) will be lost.` | name |
| 137 | `New realm` |  |
| 139 | `Planting the Godseed…` |  |
| 140 | `Keep mine` |  |
| 151 | `That save could not be read.` |  |

### scripts/ui/ui_kit.gd

| Line | String | Marks |
|---|---|---|
| 190 | `Settings` |  |
| 193 | `Sound effects` |  |
| 225 | `Graphics` |  |
| 228 | `High` |  |
| 234 | `Low` |  |
| 243 | `Battery saver` |  |
| 245 | `Off` |  |
| 248 | `Off` |  |
| 254 | `Notifications` |  |
| 256 | `On` |  |
| 256 | `Off` |  |
| 259 | `On` |  |
| 259 | `Off` |  |
| 269 | `Subtitles` |  |
| 270 | `Vibration` |  |
| 271 | `Larger text` |  |
| 272 | `Less motion` |  |
| 274 | `Low graphics draws the 3D at 75% resolution without shadows: smoother on older phones. Notifications: builds done, attacks coming (at most 3 a day besides attack alerts).` |  |
| 280 | `Done` |  |
| 289 | `Language` |  |
| 296 | `Automatic (%s)` | name |
| 319 | `On` |  |
| 319 | `Off` |  |
| 322 | `On` |  |
| 322 | `Off` |  |
| 565 | `Daily Rites` |  |
| 565 | `See the Daily` |  |
| 565 | `Weekly event` |  |
| 568 | `Battle test` |  |
| 569 | `Train champion` |  |
| 570 | `Forge:` |  |
| 570 | `Speed up` |  |
| 570 | `Finish now` |  |
| 571 | `Select all` |  |
| 571 | `Fire Burst` |  |
| 572 | `Star up` |  |
| 573 | `New realm` |  |
| 573 | `Reset talents` |  |
| 573 | `Yes, tell me` |  |
| 573 | `Begin the next` |  |
| 574 | `Save and exit` |  |

### scripts/world/world_gen.gd

| Line | String | Marks |
|---|---|---|
| 42 | `Lord Hrafn` |  |
| 42 | `Lady Vesna` |  |
| 42 | `Lord Oren` |  |
| 42 | `Lady Mirel` |  |
| 42 | `Lord Tavik` |  |
| 42 | `Lady Ilse` |  |
| 42 | `Lord Aurek` |  |
| 43 | `Lady Sefa` |  |
| 43 | `Lord Yorvan` |  |
| 43 | `Lady Wren` |  |
| 142 | `Outer Wilds` |  |
| 142 | `Heartlands` |  |
| 142 | `Shrine ring` |  |
| 142 | `The Godwell` |  |
| 347 | `The Heart` |  |
| 351 | `Gate of the Godwell` |  |
| 355 | `Outer Pass` |  |
| 358 | `Inner Pass` |  |
| 362 | `Shrine` |  |
| 363 | `home` |  |
| 363 | `Your city` |  |
| 377 | `Behemoth` |  |
| 427 | `Ruins` |  |

### scripts/world/world_map.gd

| Line | String | Marks |
|---|---|---|
| 15 | `Grain field` |  |
| 15 | `Timber forest` |  |
| 15 | `Stone quarry` |  |
| 15 | `Ore mine` |  |
| 83 | `Pass captured!` |  |
| 83 | `Shrine captured!` |  |
| 291 | `%s Lv %d` | name, order |
| 293 | `Hollow lair Lv %d` |  |
| 295 | `%s (Guardian Lv %d)` | name, order |
| 297 | `Shrine` |  |
| 299 | `Ruins Lv %d` |  |
| 301 | `Behemoth: %s` | name |
| 599 | `Onward` |  |
| 636 | `There is none on the map right now.` |  |
| 645 | `No lair of level %d or more on the map now: the Hollow Tide and Hollow waves raise them. A rival lord of that level counts too.` |  |
| 678 | `Enter your city to go on.` |  |
| 754 | `Nothing yet. Reports, rewards and the Age's story arrive here.` |  |
| 764 | `Day %d  ·  %s` | name, order |
| 779 | `Day %d  ·  %s` | name, order |
| 784 | `Attached: %s` | name |
| 786 | `Claimed` |  |
| 786 | `Claim` |  |
| 790 | `Claimed: %s` | name |
| 798 | `Accept the truce` |  |
| 798 | `Refuse` |  |
| 804 | `Truce made.` |  |
| 804 | `Truce refused. The war goes on.` |  |
| 826 | `Back` |  |
| 844 | `Ends in %d h %02d m.` | order |
| 845 | `Every week: Builder's Rite (Mon-Tue), Hunter's Rite (Wed-Thu), Faith Festival (Fri), War Rite and the Behemoth Raid (Sat-Sun).` |  |
| 850 | `%d points:  %s` | plural, name, order |
| 866 | `Claimed` |  |
| 866 | `Claim` |  |
| 870 | `Event reward: %s` | name |
| 874 | `%d points` | plural |
| 879 | `Welcome back, Keeper` |  |
| 881 | `Your god kept a gift for your return: %s.` | name |
| 882 | `Catch up: claim today's Daily Rites, check this week's event, and send your marches out again.` |  |
| 886 | `Thank you` |  |
| 897 | `Age %d: %s  ·  day %d of %d` | name, order |
| 899 | `This Age's rule: %s.` | name |
| 903 | `Days %d-%d  %s: %s` | name, order |
| 904 | `Days %d-%d  %s (over)` | name, order |
| 911 | `You: %d (Gates held %d)` | order |
| 914 | `Dominion:  %s` | name |
| 916 | `Whoever is first when day %d ends takes the Godwell. The Heart pays as much as six Gates.` | plural |
| 925 | `Age %d: %s (%s), %s, rank %d` | name, order |
| 927 | `Pantheon:  %s` | name |
| 928 | `Keeper level %d (from all the Faith you have ever earned). Titles: %s` | name, order |
| 929 | `none yet` |  |
| 935 | `Banners:` |  |
| 942 | `%s (Keeper %d)` | name, order |
| 963 | `Powers you hold: %s` | name |
| 967 | `Codex (%d / %d)` | order |
| 976 | `Codex  ·  %d of %d pages` | plural, order |
| 1006 | `%d still hidden` |  |
| 1014 | `Pages unlock as you play: beat a new kind of Hollow, clear ruins, recruit champions of other gods, break through a Pass.` |  |
| 1019 | `Back` |  |
| 1025 | `New Codex page: %s` | name |
| 1046 | `The %s ends` | name |
| 1049 | `%d.  %s  -  %d Dominion` | name, order |
| 1053 | `%s\nYour title: %s. %d Ichor waits in your mail, and %s stands in your Pantheon.` | plural, name, order |
| 1056 | `A new Age begins: %s (%s). Your city, troops, research and seed start again; your champions, Ichor, speed-ups, titles and Pantheon stay. Choose your god again.` | name, order |
| 1066 | `Begin the next Age` |  |
| 1074 | `%s is marching on your city! Bring your army home.` | name |
| 1089 | `%s is at your gates. Defend!` | name |
| 1098 | `Your city held!` |  |
| 1098 | `Your city was plundered` |  |
| 1099 | `%s attacked while you were away. Your city held.` | name |
| 1099 | `%s attacked while you were away and broke through.` | name |
| 1100 | `%s attacked. Your city held.` | name |
| 1100 | `%s attacked and broke through.` | name |
| 1103 | `Losses: %s (wounded go to the Hospital while it has room)` | name |
| 1105 | `Plundered: %s. A bigger Storehouse protects more.` | name |
| 1107 | `Your god is Wounded for %d hours: half the Faith, no powers, and %d Faith toward its next stage is lost.` | order |
| 1108 | `Your god is Wounded for %d hours: half the Faith, no powers.` |  |
| 1111 | `Spoils: %s` | name |
| 1116 | `Continue` |  |
| 1125 | `%s lost. %s` | name, order |
| 1139 | `Rites` |  |
| 1139 | `War Orders` |  |
| 1139 | `Labours` |  |
| 1139 | `God's saga` |  |
| 1139 | `Oaths` |  |
| 1142 | `War Orders: three a day from day 40 to the end of Ascension. In Ascension each pays Dominion, the score that decides the Age.` |  |
| 1143 | `Labours of the week: four bigger tasks, new every seven days of the Age.` |  |
| 1144 | `Each champion has sworn one oath. Lead them to keep it: a kept oath makes them 5% stronger for good, and they swear a deeper one, worth 3% more.` |  |
| 1145 | `Deeds of every Age: each pays Ichor and Sigils and gives a title. Some titles carry a power, some deeds a banner.` |  |
| 1153 | `Saga` |  |
| 1154 | `Eight steps in %s's voice. Finished, it gives a title, a Codex page and a gift for every Age: %s. Each god has a saga; it waits for you in the Age you play that god again.` | name, order |
| 1162 | `Powers you hold: %s` | name |
| 1177 | `Claimed` |  |
| 1177 | `Claim` |  |
| 1181 | `Done: %s` | name |
| 1227 | `Daily Rites  -  day %d` |  |
| 1228 | `Five rites a day. Each pays Faith and resources; finish all five for the Rite of the Day. New rites at the next day (in %dh %02dm).` | order |
| 1251 | `Claimed` |  |
| 1251 | `Claim` |  |
| 1255 | `Rite done: %s` | name |
| 1263 | `Rite of the Day (all five):  %s` | name |
| 1270 | `Claimed` |  |
| 1270 | `Claim` |  |
| 1274 | `Rite of the Day: %s` | name |
| 1285 | `%s: %s  (scouted)` | name, order |
| 1292 | `%s: about %d-%d. Scout it to see exactly what is there.` | name, order |
| 1296 | `Scout (%d Grain)` |  |
| 1303 | `All %d march slots are busy.` | plural |
| 1307 | `No way there yet.` |  |
| 1310 | `Not enough Grain.` |  |
| 1316 | `Scouts sent. A report lasts an hour.` |  |
| 1321 | `A champion joins you` |  |
| 1336 | `%s champion of %s` | name, order |
| 1338 | `Your champion leads every attack and uses the skill without being told. %s: %s Of your god's domain, so %d%% stronger (Kinship).` | name, order |
| 1348 | `Welcome` |  |
| 1353 | `%s speaks` | name |
| 1356 | `Your hunt brought home %d Faith, and your seed drank it. Faith is how a god grows: at %d Faith earned (and Sanctum level 5) your seed becomes a Sapling, with new troops and its first Aspect.` | order |
| 1363 | `Onward` |  |
| 1367 | `Your realm is yours` |  |
| 1369 | `You planted a god, raised a city, won your first battle and sent out gatherers.` |  |
| 1370 | `\u2022  Hunt Hollow lairs for Faith and grow your seed.\n\u2022  Build and upgrade in your city; output waits there to be collected.\n\u2022  From day 5, take an Outer Pass to open the Heartlands. It has walls, so bring siege.\n\u2022  Hold your finger on anything (a resource, a troop, a button) to read about it.\n\u2022  Your realm saves itself, and time keeps running while you are away.` |  |
| 1376 | `A gift from your god: %s. Ichor finishes timers at once; speed-ups cut them short.` | name |
| 1377 | `Your first Daily Rites are waiting: five tasks a day, each with a reward.` |  |
| 1385 | `See the Daily Rites` |  |
| 1424 | `Your god grows: %s! New troops unlocked.` | name |
| 1428 | `Your god becomes %s` | name |
| 1451 | `“You made me %s. I have not forgotten.”` | name |
| 1457 | `New troops open. Choose an Aspect in Powers & Aspects.` |  |
| 1458 | `New troops open. Choose your god's body in God & champion.` |  |
| 1459 | `In battle your god now has x%s the health and damage it had.` | name |
| 1463 | `Onward` |  |
| 1473 | `Your army has arrived: %s. To battle!` | name |
| 1486 | `March home. %s` | name |
| 1486 | `Nothing gained.` |  |
| 1619 | `Level` |  |
| 1621 | `Left` |  |
| 1623 | `Held by` |  |
| 1623 | `You` |  |
| 1623 | `the Hollow` |  |
| 1625 | `State` |  |
| 1630 | `Brood` |  |
| 1633 | `Chief` |  |
| 1634 | `Tap to open it.` |  |
| 1654 | `%s  ·  level %d` | name, order |
| 1656 | `Beaten. %s is rebuilding: back in %s.` | name, order |
| 1658 | `A rival lord with a city and an army of their own. Beat the army at the gate and plunder the city.` |  |
| 1659 | `Army` |  |
| 1660 | `Plunder: %s` | name |
| 1664 | `The Heart of the Godwell` |  |
| 1664 | `Gate of the Godwell` |  |
| 1665 | `Whoever holds the Heart and 2 Gates earns 6 Dominion a minute.` |  |
| 1666 | `Each Gate earns its holder 1 Dominion a minute.` |  |
| 1666 | `The most Dominion when Ascension ends wins the Age, yours or a rival's.` |  |
| 1668 | `A host of the Hollow holds it, far bigger than at any Pass, with a Guardian at its head.` |  |
| 1671 | `You hold it. Every %d hours the rival alliances storm it, and %d times in 100 they get in.%s` | name, order |
| 1673 | ` Below 2 Gates you lose it.` | glue |
| 1677 | `Hold 2 Gates first: only then can the Heart be held.` |  |
| 1679 | `Guardians` |  |
| 1684 | `Searched. Hollow creep back into these ruins in %s.` | name |
| 1686 | `What is left of the gods' old houses. A march led by your champion can search them for Sigils and Relics.` |  |
| 1688 | `Hollow` |  |
| 1689 | `Loot: %s` | name |
| 1691 | `Your champion is away. Ruins need a champion to lead the search.` |  |
| 1695 | `Shrine ring` |  |
| 1698 | `You hold this Pass. Your marches can go through into the %s.%s` | name, order |
| 1699 | ` The Hollow Tide may take it back.` | glue |
| 1701 | `A Hollow Guardian holds the way into the %s. Take the Pass and your marches can go through.` | name |
| 1702 | `Guardians` |  |
| 1709 | `Shrine` |  |
| 1711 | `You hold this shrine: %d Faith an hour.%s` | name, order |
| 1712 | ` Every %d hours a rival alliance comes for one of your shrines, and half the time it wins.` | glue |
| 1713 | ` Every %d hours the Hollow take back one of your Passes or shrines.` | glue |
| 1716 | `The Hollow guard it. It pays you %d Faith an hour for as long as you hold it. Rivals want it too.` |  |
| 1717 | `Guardians` |  |
| 1726 | `Cleared. The Hollow gather here again in %s.` | name |
| 1730 | `The Hollow Tide: this lair fights as level %d, and pays for it.` |  |
| 1731 | `Hollow` |  |
| 1735 | `Loot: %s` | name |
| 1740 | `Slain. Another Behemoth rises from the Hollow in %s.` | name |
| 1742 | `The biggest of the Hollow, and a different one each day. Bring your strongest army and your god.` |  |
| 1743 | `The weekend's Behemoth Raid: half as much loot again.` |  |
| 1745 | `Hollow: %s` | name |
| 1746 | `Loot: %s` | name |
| 1751 | `Depleted. It grows back in %s.` | name |
| 1753 | `%d %s left.` | name, order |
| 1757 | `%s: %s, while you hold it (this Age).` | name, order |
| 1759 | `Changed in the %s.` | name |
| 1776 | `%s, wandering` | name |
| 1777 | `A Behemoth has left its lair and rests here for %s. Beat it for a Behemoth's loot and 5 Sigils more.` | name |
| 1781 | `Caravan of %s` | name |
| 1781 | `A caravan in danger` |  |
| 1782 | `It leaves in %s. Raid it: at least twice a city's plunder, and 10 Relics.` | name |
| 1783 | `It falls to the Hollow in %s. Save it: the merchants pay at least 40 Ichor, Relics, Sigils, resources and a 1-hour speed-up.` | name |
| 1786 | `Besieged by %s` | name |
| 1787 | `Break the siege within %s, or the place falls to them. Broken in Ascension: %d Dominion for you, half of it taken from them.` | name, order |
| 1789 | `Enemy` |  |
| 1795 | `This Pass collapsed in the %s. Rocks fill it from wall to wall: nobody goes through until the next Age.` | name |
| 1803 | `The deep vault` |  |
| 1803 | `Search the ruins` |  |
| 1814 | `Hollow: %s` | name |
| 1814 | `Loot: %s` | name |
| 1815 | `and a Codex tablet while any are left.` |  |
| 1818 | `Hollow` |  |
| 1819 | `Loot: %s` | name |
| 1825 | `A Hollow wave: this lair fights as level %d for now, and pays x%s the loot.` | name, order |
| 1826 | `Hollow` |  |
| 1844 | `Marching to %s` | name |
| 1844 | `Gathering at %s` | name |
| 1844 | `Returning from %s` | name |
| 1844 | `Fighting at %s` | name |
| 1853 | `Carrying: %s` | name |
| 1858 | `Recall` |  |
| 1862 | `Follow` |  |
| 1870 | `Your city  -  %s stage` | name |
| 1872 | `Enter city` |  |
| 1885 | `Speed up` |  |
| 1885 | `Training` |  |
| 1911 | `Train %d` |  |
| 1959 | `Train %d` |  |
| 1962 | `Not enough resources.` |  |
| 1962 | `Locked.` |  |
| 1967 | `Not yet open` |  |
| 2007 | `Your god and champion` |  |
| 2009 | `Your god and champion` |  |
| 2029 | `Awakened: %s` | name |
| 2047 | `%s, %s. Stage: %s (%d Faith earned%s).` | name, order |
| 2048 | `, next at %d` |  |
| 2048 | `Chosen for this Age.` |  |
| 2049 | `Champions (one from your god's domain gets the Kinship bonus, +10%%). Sigils %d  ·  Relics %d.` | order |
| 2050 | `Tap yours to lead; tap another to recruit it with Sigils.` |  |
| 2060 | `%s\nLv %d` | name, order |
| 2061 | `%s\n%d Sigils` | name, order |
| 2090 | `Your champion is away with a march.` |  |
| 2099 | `%s joins you.` | name |
| 2109 | `No second champion` |  |
| 2113 | `Second: %s (Lv%d)` | name, order |
| 2118 | `Second champion` |  |
| 2119 | `Fights beside your lead champion with its own strength and skill.` |  |
| 2120 | `The march's bonuses, talents and gear still come from the lead.` |  |
| 2127 | `Train champion` |  |
| 2137 | `%d talent [point\|points] to spend%s.` | name, order |
| 2138 | ` (from level %d)` | glue |
| 2139 | `Field: marches this champion leads. Garrison and Gathering: your city, while this is your lead champion.` |  |
| 2174 | `Reset talents (50 Ichor)` |  |
| 2181 | `Back` |  |
| 2193 | `%s  ·  level %d  ·  stars %d of %d` | name, order |
| 2197 | `Level, stars, gear` |  |
| 2197 | `Talents (%d)` |  |
| 2208 | `%s, %s. Skill: %s.  Health x%.2f, damage x%.2f%s.  Sigils %d  ·  Relics %d  ·  Ore %d` | name, order |
| 2210 | ` (with Kinship)` | glue |
| 2212 | `XP %d / %d to level %d: champions learn by leading battles (more for wins and harder Hollow).` | order |
| 2217 | `» %s (%d [star\|stars]): %s` | name, order |
| 2217 | `• %s (%d [star\|stars]): %s` | name, order |
| 2226 | `Star up: %d Sigils` |  |
| 2235 | `Gear (forged at the Forge, Forge level %d):` |  |
| 2241 | `%s tier %d` | name, order |
| 2250 | `Forge: %d Relics, %d Ore` | order |
| 2261 | `Back` |  |
| 2272 | `Training: idle` |  |
| 2272 | `OUT OF GRAIN: training and healing have stopped.` |  |
| 2275 | `Training: %s (%s)%s` | name, order |
| 2276 | `  +%d queued` | glue |
| 2283 | `Sanctum %d  ·  builders %d/%d busy` | order |
| 2284 | `output ready` |  |
| 2285 | `%d [troop\|troops] home, eating %d Grain an hour` | order |
| 2286 | `%s is home` | name |
| 2286 | `%s is away` | name |
| 2301 | `Your own walls: the besiegers (strength %d against your %d) are far weaker than your march.` | order |
| 2302 | `Your own walls: the besiegers (strength %d against your %d) are weaker than your march.` | order |
| 2303 | `Your own walls: the besiegers (strength %d against your %d) are a match for your march.` | order |
| 2304 | `Your own walls: the besiegers (strength %d against your %d) are stronger than your march.` | order |
| 2315 | `Your own walls: pick troops to weigh against the besiegers (strength %d).` |  |
| 2346 | `No troops at home. Train some in your city.` |  |
| 2347 | `Attack` |  |
| 2347 | `Gather` |  |
| 2379 | `Clear` |  |
| 2379 | `Fill` |  |
| 2381 | `Sending %d / %d   carries %d of %d` | order |
| 2393 | `Sending %d / %d troops` | plural, order |
| 2394 | `Led by %s` | name |
| 2399 | `%s leads` | name |
| 2420 | `Clear` |  |
| 2456 | `A march holds %d troops (War Camp %d).` | plural, order |
| 2469 | `Save` |  |
| 2473 | `Save a march` |  |
| 2474 | `Switch this on, then tap one of the three marches: it keeps the troops picked now.` |  |
| 2479 | `March %d: %s` | name, order |
| 2491 | `Pick some troops first, then save them.` |  |
| 2496 | `March %d saved.` |  |
| 2511 | `All %d march slots are busy (more at higher stages).` | plural |
| 2529 | `The way is shut. Capture a Pass in the mountain wall first.` |  |
| 2530 | `No way through to there.` |  |
| 2537 | `Choose some troops first.` |  |
| 2545 | `March sent, veiled: it slips through the Passes.` |  |
| 2545 | `March sent.` |  |
| 2580 | `%s attacks your city in %s. They are far weaker than your defence.` | name, order |
| 2581 | `%s attacks your city in %s. They are weaker than your defence.` | name, order |
| 2582 | `%s attacks your city in %s. They are a match for your defence.` | name, order |
| 2583 | `%s attacks your city in %s. They are stronger than your defence.` | name, order |
| 2586 | `Attack on %s\n%s` | name, order |
| 2586 | `Fighting at %s` | name |
| 2586 | `Back from %s\n%s` | name, order |
| 2587 | `To gather at %s\n%s` | name, order |
| 2587 | `Gathering at %s\n%s` | name, order |
| 2587 | `Fighting at %s` | name |
| 2587 | `Back from %s\n%s` | name, order |
| 2588 | `Scouting %s\n%s` | name, order |
| 2588 | `Fighting at %s` | name |
| 2588 | `Back from %s\n%s` | name, order |
| 2589 | `Marching to %s\n%s` | name, order |
| 2589 | `Gathering at %s\n%s` | name, order |
| 2589 | `Fighting at %s` | name |
| 2589 | `Back from %s\n%s` | name, order |
| 2680 | `no troops` |  |
| 2693 | `%d Ichor` |  |
| 2695 | `%d Dominion` |  |
| 2788 | `My city` |  |
| 2789 | `Missions` |  |
| 2792 | `Daily Rites` |  |
| 2794 | `Mail` |  |
| 2796 | `Weekly event` |  |
| 2798 | `Season` |  |
| 2801 | `Godwell` |  |
| 2802 | `Whole map` |  |
| 2805 | `Menu` |  |
| 2887 | `%s: home` | name |
| 2889 | `%s: recovering %s` | name, order |
| 2890 | `%s: marching` | name |
| 2891 | `Day %d  %s  %s   \|   Troops %d   \|   %s   \|   Marches %d/%d` | name, order |
| 2899 | `Daily Rites (%d)` |  |
| 2899 | `Daily Rites` |  |
| 2906 | `Mail (%d)` |  |
| 2906 | `Mail` |  |
| 2911 | `Weekly event (%d)` |  |
| 2911 | `Weekly event` |  |
| 3088 | `Menu` |  |
| 3093 | `Resume` |  |
| 3094 | `Settings` |  |
| 3097 | `Save` |  |
| 3101 | `Realm saved.` |  |
| 3102 | `Save and exit` |  |
| 3113 | `Battle test` |  |
| 3114 | `Showcase` |  |
| 3120 | `%d h %d min` | order |
| 3120 | `%d min` |  |
| 3121 | `Welcome back` |  |
| 3122 | `You were away %s (your realm then slept; time away counts up to 3 days).` | name |
| 3122 | `You were away %s.` | name |
| 3126 | `Brought home: %s` | name |
| 3129 | `Troops trained or back home: %s` | name |
| 3132 | `Waiting in your city: %s (Enter city to collect)` | name |
| 3134 | `Your realm kept watch. Nothing new.` |  |
| 3138 | `Continue` |  |
| 3152 | `Divine powers` |  |
| 3170 | `(rank %d)` |  |
| 3171 | `lasts %s, recharges %s` | name, glue, order |
| 3171 | `recharges %2$s` | glue |
| 3178 | `(Target: a Hollow site.)` |  |
| 3179 | `(Target: a resource field.)` |  |
| 3183 | `Cast` |  |
| 3192 | `Wounded` |  |
| 3199 | `Active` |  |
| 3205 | `Rank %d: %s Faith  (+10%% effect, -10%% recharge)` | name, order |
| 3210 | `%s rises to rank %d.` | name, order |
| 3238 | `%s: tap a place the Hollow hold.` | name |
| 3238 | `%s: tap a resource field.` | name |
| 3252 | `%s needs a Hollow site. Cast again from Divine powers.` | name |
| 3253 | `%s needs a resource field. Cast again from Divine powers.` | name |
| 3274 | `%s on %s!` | name, order |
| 3274 | `%s on %s and %d more!` | name, order |
| 3311 | `Your god is Wounded %s` | name |
| 3313 | `Veilstep: %d [march\|marches]` |  |
| 3320 | `The pick holds: the Rite of Rebirth is used for this Age.` |  |
| 3322 | `Rite of Rebirth` |  |
| 3323 | `Change your %s pick to %s? You have %d [Rite\|Rites] of Rebirth this Age. The new pick holds.` | name, order |
| 3329 | `Change` |  |
| 3338 | `Keep it` |  |
| 3343 | `Aspects: pick one of two at each stage (Awakened: the body, in God & champion).` |  |
| 3344 | `Rite of Rebirth: %d left to swap a pick.` |  |
| 3344 | `The Rite of Rebirth is used.` |  |
| 3361 | `%s chosen.` | name |

### scripts/world/world_overlay.gd

| Line | String | Marks |
|---|---|---|
| 57 | `The Heart` |  |
| 71 | `%s  (yours)` | name |
| 74 | `%s  Guardian Lv %d` | name, order |
| 77 | `Shrine  (yours)` |  |
| 81 | `Hollow  Lv %d` |  |
| 84 | `Cleared  %s` | name |
| 92 | `Behemoth slain  %s` | name |
| 96 | `%s Lv%d  %d` | name, order |
| 99 | `Depleted  %s` | name |
