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

Made by `tools/text/strings.py` (run it again after changing texts): 1601 strings. Marks: see the script's head.

### scripts/city/city_view.gd

| Line | String | Marks |
|---|---|---|
| 342 | `The Godseed takes root.` |  |
| 353 | `Open the world map to go on.` |  |
| 794 | `All builders busy` |  |
| 795 | `Build %s` | name |
| 819 | `%s reached level %d.` | name, order |
| 831 | `%s is marching on your city!` | name |
| 901 | `%s stage  ·  Day %d` | name, order |
| 902 | `Builders %d/%d` | order |
| 908 | `Research: %s %d  %s` | name, order |
| 914 | `Wounded %d` |  |
| 1089 | `World map` |  |
| 1091 | `Collect all` |  |
| 1095 | `Nothing to collect yet.` |  |
| 1098 | `Collected %s` | name |
| 1099 | `Research` |  |
| 1192 | `Upgrading to %d: %s left` | name, order |
| 1202 | `%d %s a minute, holds %d` | name, order |
| 1206 | `other buildings up to level %d` |  |
| 1208 | `%d troops per march` | plural |
| 1210 | `%d beds, heals %d%% faster` | plural, order |
| 1212 | `%d minutes of warning` | plural |
| 1214 | `keeps %d of each resource safe` |  |
| 1216 | `research up to level %d` |  |
| 1218 | `gear up to tier %d` |  |
| 1220 | `+%d%% training speed` |  |
| 1222 | `defenders take %d%% less damage` |  |
| 1239 | `%s  ·  level %d` | name, order |
| 1243 | `Now: %s` | name |
| 1248 | `Ready: %d %s` | name, order |
| 1249 | `Collect` |  |
| 1259 | `Speed up` |  |
| 1259 | `build:` | glue |
| 1263 | `Level %d (%s):  %s   ·   %s` | name, order |
| 1263 | `Level %d%s:  %s   ·   %s` | name, order |
| 1270 | `Build` |  |
| 1270 | `Upgrade` |  |
| 1283 | `Train` |  |
| 1289 | `Healing: %s` | name |
| 1301 | `Research, one at a time. Every level adds the same again. Your stage and the Academy set the limit.` |  |
| 1303 | `Speed up research` |  |
| 1303 | `Research` |  |

### scripts/game/battlefield.gd

| Line | String | Marks |
|---|---|---|
| 521 | `Return to map` |  |
| 585 | `Ember host %d   \|   Rival warband %d   \|   %s` | name, order |
| 587 | `They march!` |  |
| 587 | `They march in %ds` |  |
| 589 | `%s   \|   Your army %d   \|   %s %d` | name, order |
| 589 | `%s   \|   Your march %d   \|   %s %d` | name, order |
| 589 | `Hollow` |  |
| 590 | `Defenders` |  |
| 590 | `Attackers` |  |
| 590 | `Hollow` |  |
| 595 | `Aim: drag` |  |
| 595 | `Fire Burst` |  |
| 595 | `Fire Burst %ds` |  |
| 602 | `Fire Burst` |  |
| 984 | `Tap a unit to select it` |  |
| 992 | `Selected: %s` | name |
| 1036 | `Select all` |  |
| 1037 | `Clear` |  |
| 1038 | `Fire Burst` |  |
| 1044 | `Restart` |  |
| 1045 | `World map` |  |
| 1047 | `Retreat` |  |
| 1051 | `Your army fights on its own. Your god's power button helps when it is ready.` |  |
| 1112 | `Your god` |  |
| 1112 | `Your god is not in this battle.` |  |
| 1113 | `Fire Burst` |  |
| 1114 | `Your god has fallen.` |  |
| 1118 | `Burns every enemy inside the circle. Tap the button, drag the circle over them, let go.` |  |
| 1120 | `Your god also uses it alone when it is ready; the button fires it early.` |  |
| 1135 | `Orders` |  |
| 1135 | `Tap a unit to select it, again for all of its kind.` |  |
| 1136 | `Then tap the ground to move there, or an enemy to attack it.` |  |
| 1136 | `Without orders your troops fight on their own.` |  |
| 1197 | `attack %+d%%` |  |
| 1197 | `damage taken %+d%%` |  |
| 1202 | `%.1f%% health back a second` |  |
| 1204 | `nobody can strike back for the first %d s` |  |
| 1207 | `Your army: %s.` | name |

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
| 46 | `Trade with allies. It does nothing yet: it waits for alliances.` |  |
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
| 60 | `Marches together with allies. It does nothing yet: it waits for alliances.` |  |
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
| 68 | `Room for the troops of allies. It does nothing yet: it waits for alliances.` |  |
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
| 83 | `Aurum only. Makes your help to allies worth more. It does nothing yet: it waits for alliances.` |  |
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
| 18 | `+5% attack for the whole march` |  |
| 19 | `Iron Will` |  |
| 19 | `+5% defence for the whole march` |  |
| 20 | `Legend` |  |
| 20 | `the skill fires twice as often` |  |
| 24 | `Weapon` |  |
| 24 | `Armour` |  |
| 24 | `Charm` |  |
| 25 | `+8% champion damage a tier` |  |
| 25 | `+10% champion health a tier` |  |
| 26 | `+2% attack for the whole march a tier` |  |
| 27 | `Iron` |  |
| 27 | `Steel` |  |
| 27 | `Emberforged` |  |
| 27 | `Godsteel` |  |
| 27 | `Divine` |  |
| 33 | `Field` |  |
| 33 | `Garrison` |  |
| 33 | `Gathering` |  |
| 36 | `Vanguard` |  |
| 36 | `+1% march attack` |  |
| 37 | `Bulwark` |  |
| 37 | `+1% march defence` |  |
| 38 | `Warlord` |  |
| 38 | `+4% champion damage` |  |
| 39 | `Swift Blade` |  |
| 39 | `skill comes 4% sooner` |  |
| 40 | `Stalwart` |  |
| 40 | `defenders take 2% less damage at home` |  |
| 41 | `Mender` |  |
| 41 | `+10% Hospital room` |  |
| 42 | `Sentinel` |  |
| 42 | `+2 minutes of attack warning` |  |
| 43 | `Quartermaster` |  |
| 43 | `+8% Storehouse protection` |  |
| 44 | `Forager` |  |
| 44 | `+2% gathering speed` |  |
| 45 | `Packmaster` |  |
| 45 | `+4% carried by gatherers` |  |
| 46 | `Pathfinder` |  |
| 46 | `+2% march speed` |  |
| 47 | `Steward` |  |
| 47 | `+2% city production` |  |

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
| 64 | `+{0%}% gathering, training and building speed.` |  |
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
| 86 | `+{0%}% march speed, and your archers deal {1%}% more damage` |  |
| 87 | `Pearlkeeper` |  |
| 87 | `+{0%}% gathering` |  |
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
| 100 | `Overgrowth also speeds all your gathering by {0%}%` |  |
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
| 11 | `{hunt} points for every lair, ruin or Behemoth you beat, {capture} for a Pass or shrine.` | plural |
| 13 | `Faith Festival` |  |
| 13 | `1 point for every 10 Faith you earn today.` |  |
| 15 | `War Rite` |  |
| 15 | `{defend} points for a city defended, {capture} for a Pass or shrine, {lord_win} for a rival lord. The Behemoth pays half as much loot again.` | plural |

### scripts/game/game_state.gd

| Line | String | Marks |
|---|---|---|
| 418 | `spent other` |  |
| 528 | `Event rewards` |  |
| 528 | `You reached these rewards in the last event and did not claim them.` |  |
| 683 | `Your domain's colour` |  |
| 683 | `Crimson` |  |
| 683 | `Azure` |  |
| 684 | `Ascended gold` |  |
| 802 | `far weaker than your defence` | glue |
| 802 | `weaker than your defence` | glue |
| 803 | `a match for your defence` | glue |
| 803 | `stronger than your defence` | glue |
| 836 | `%s attacks your city` | name |
| 899 | `%s came while you were away. Your city held.` | name |
| 899 | `%s came to your walls. Your city held.` | name |
| 901 | `%s came while you were away and broke through.` | name |
| 901 | `%s came to your walls and broke through.` | name |
| 907 | `Troops struck down: %d. The Hospital took in as many as it had beds for.` |  |
| 909 | `They took what the Storehouse could not hide. Your god is Wounded for %d hours: half the Faith, no powers.` |  |
| 910 | `Defence report: %s` | name |
| 1033 | `An Outer Pass` |  |
| 1033 | `An Inner Pass` |  |
| 1033 | `A shrine` |  |
| 1033 | `A Gate` |  |
| 1033 | `The Heart` |  |
| 1038 | `Taken by: %s.` | name |
| 1043 | `%s  -  taken by: %s` | name, order |
| 1050 | `Land lost` |  |
| 1050 | `What was taken from you today. March back and take it again.` |  |
| 1067 | `%s of the %s` | name, order |
| 1068 | `The %s ends` | name |
| 1068 | `Your title: %s.` | name |
| 1112 | `Choose another champion than your lead.` |  |
| 1114 | `Your second champion is away with a march.` |  |
| 1123 | `Recruit first.` |  |
| 1127 | `No talent points (one a level from level %d).` |  |
| 1129 | `Highest rank.` |  |
| 1138 | `Nothing to reset.` |  |
| 1140 | `Needs %d Ichor.` |  |
| 1168 | `Already in your service.` |  |
| 1171 | `Needs %d [Sigil\|Sigils].` |  |
| 1182 | `Recruit first.` |  |
| 1184 | `Five stars.` |  |
| 1187 | `Needs %d [Sigil\|Sigils].` |  |
| 1197 | `Recruit first.` |  |
| 1200 | `Highest tier.` |  |
| 1202 | `Needs Forge level %d.` |  |
| 1205 | `Needs %d Relics and %d Ore.` | order |
| 1224 | `build:` |  |
| 1238 | `build:` |  |
| 1270 | `Nothing to finish.` |  |
| 1273 | `Not enough Ichor (%d needed).` |  |
| 1275 | `The weekly limit of 48 hours of finishing with Ichor is reached.` |  |
| 1357 | `spent training` |  |
| 1767 | `Day %d  \u00b7  %s  \u00b7  %d troops at home` | plural, name, order |
| 2159 | `Highest rank.` |  |
| 2161 | `Ranks open at Ascendant.` |  |
| 2163 | `Not your god's power.` |  |
| 2165 | `Needs %d Faith.` |  |
| 2174 | `spent power ranks` |  |
| 2184 | `%s wakes at %s.` | name, order |
| 2186 | `Your god is Wounded and cannot cast.` |  |
| 2188 | `%s is recharging.` | name |
| 2198 | `No battle ended in the last %d minutes.` | plural |
| 2214 | `Nobody fell in your last battle.` |  |
| 2282 | `%s only` | name |
| 2284 | `Opens at %s` | name |
| 2287 | `Highest level` |  |
| 2289 | `Next stage first (%s)` | name |
| 2291 | `Raise the Sanctum first` |  |
| 2293 | `Building` |  |
| 2295 | `All builders busy` |  |
| 2297 | `Not enough resources` |  |
| 2306 | `spent building` |  |
| 2323 | `%s only` | name |
| 2325 | `Build the Academy` |  |
| 2328 | `Highest level` |  |
| 2330 | `Needs Academy %d and %s` | name, order |
| 2332 | `Researching` |  |
| 2334 | `Not enough resources` |  |
| 2343 | `spent research` |  |
| 2390 | `city production` |  |
| 2428 | `spent healing` |  |

### scripts/game/lore.gd

| Line | String | Marks |
|---|---|---|
| 7 | `The myth` |  |
| 7 | `The gods` |  |
| 7 | `The Hollow` |  |
| 7 | `Ruin tablets` |  |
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
| 95 | `...warm... I am warm again. Feed me.` | voiced |
| 95 | `I stand. Give me a hammer and a road, Keeper.` | voiced |
| 96 | `The forges of the island remember my name. Make them say it louder.` | voiced |
| 97 | `Kharzul burns again. Take me to the Godwell, and I will melt its Gates.` | voiced |
| 98 | `...the tide... is turning...` | voiced |
| 98 | `I rise from the deep. Every shore is ours to reach.` | voiced |
| 99 | `The storms answer me now. Point, and they will break your enemies.` | voiced |
| 100 | `Merrowen wears her crown again. The Godwell is only one more shore.` | voiced |
| 101 | `...roots... I feel the soil...` | voiced |
| 101 | `I walk. The beasts walk with me.` | voiced |
| 102 | `The forests lean toward us as we pass. Let them grow over the wars of the old gods.` | voiced |
| 103 | `Sylvara blooms. Carry me to the Godwell, and the island will be green from shore to Heart.` | voiced |
| 104 | `...I hear you, Keeper...` | voiced |
| 104 | `I have a shape again. Shadows bend around it.` | voiced |
| 105 | `Every secret on this island has started whispering to me.` | voiced |
| 106 | `Nocthis is the last voice you will ever need. The Godwell is listening.` | voiced |
| 107 | `...light... order...` | voiced |
| 107 | `I stand, and the law stands with me.` | voiced |
| 108 | `The cities kneel when I pass. Not from fear: from order.` | voiced |
| 109 | `Solenne rules again. The Godwell will keep my law for an Age.` | voiced |
| 120 | `[whispers] ...Keeper... the fire... feed the fire...` | voiced |
| 121 | `[proud] Keeper. My forges are hungry, and so am I.` | voiced |
| 122 | `[laughs] Ash and ember! Who else wants to burn?` | voiced |
| 123 | `[growls] We fall back. Remember their faces, Keeper. We come back hotter.` | voiced |
| 124 | `[shouting] Feel the Burning Hand!` | voiced |
| 125 | `Yes... I feel it in my coals. I am changing.` | voiced |
| 126 | `Open the gates. Kharzul marches!` | voiced |
| 127 | `[proud] A brand for every hand. Let them fear our fire!` | voiced |
| 128 | `My heart is a forge now. It wastes nothing.` | voiced |
| 129 | `[growls] I will leave my brand on them, and the brand will not go out.` | voiced |
| 130 | `Every ash is a prayer, Keeper. I hear them all.` | voiced |
| 131 | `[dramatically] I have swallowed a sun. Watch the sky fall!` | voiced |
| 132 | `I broke the world once. Now I will hammer it whole.` | voiced |
| 133 | `My blade is hot, Keeper. Point it at someone.` | voiced |
| 134 | `[laughs] My sword still glows! Who is next?` | voiced |
| 135 | `Follow the burning sword!` | voiced |
| 136 | `[slowly] The kiln is lit. My fists are ready, Keeper.` | voiced |
| 137 | `[chuckles] They built it of stone. I have eaten harder stone.` | voiced |
| 138 | `[slowly] One step. One wall. Then the next.` | voiced |
| 139 | `[proud] A new wall, a new roof. My coals like the sound of hammers.` | voiced |
| 140 | `[growls] Do you smell that? Something is coming that does not know us yet.` | voiced |
| 141 | `[laughs] They came for our fire, and they got it!` | voiced |
| 142 | `[growls] They robbed my hearth. I have counted every coin they owe us.` | voiced |
| 143 | `You are quiet, Keeper. Quiet fires burn the longest.` | voiced |
| 144 | `I dreamed of the Maker again. His bones made excellent charcoal.` | voiced |
| 145 | `[chuckles] Your smiths hit like children. Good. Children learn.` | voiced |
| 146 | `[sighs] A god should not be bored, Keeper. Find me a war.` | voiced |
| 147 | `[proud] The shrines are open. Let us go and light every one of them.` | voiced |
| 148 | `[growls] The Hollow is rising. Cold things, hungry things. Stoke the fires.` | voiced |
| 149 | `[shouting] The Godwell is in sight! Burn a road to it!` | voiced |
| 150 | `[calm] The Age is ending. Even embers must rest before the next fire.` | voiced |
| 151 | `[growls] Another god takes the Age. Remember the name, Keeper. Next Age, we burn it.` | voiced |
| 153 | `[whispers] ...little Keeper... can you hear the waves...?` | voiced |
| 154 | `[mischievously] Still on dry land, Keeper? How dull. Let's go somewhere.` | voiced |
| 155 | `[laughs] Swept away! Did you see them run from the water?` | voiced |
| 156 | `[sighs] The tide goes out. It always comes back, darling.` | voiced |
| 157 | `[excited] Rise, waters! Take them!` | voiced |
| 158 | `[curious] Ooh, a new shape. I do love a change of current.` | voiced |
| 159 | `Every road is a river if you walk it with me.` | voiced |
| 160 | `[excited] The waves know your soldiers' names now. Run with them!` | voiced |
| 161 | `[mischievously] Pearls, darling. The sea keeps the best things for us.` | voiced |
| 162 | `[softly] Let them walk. I will pull at their ankles.` | voiced |
| 163 | `Round and round in the fog. They will never find the way out.` | voiced |
| 164 | `[dramatically] The deep has crowned me. Let the whole shore drown!` | voiced |
| 165 | `[laughs] Why stop at the sea? I have torn open the sky!` | voiced |
| 166 | `[playfully] Mind my tail, Keeper. It goes all the way round your harbor.` | voiced |
| 167 | `[laughs] One coil, and they all went quiet.` | voiced |
| 168 | `Keep up, little ones. I swim fast, even on grass.` | voiced |
| 169 | `Can you smell the rain, Keeper? That is me, being patient.` | voiced |
| 170 | `[excited] Did you hear that thunder? I was laughing!` | voiced |
| 171 | `[excited] Storm's coming. Oh wait, it's us!` | voiced |
| 172 | `[curious] Ooh, you built something! Is there a pool in it?` | voiced |
| 173 | `[excited] Visitors, Keeper! The rude kind. They did not even knock.` | voiced |
| 174 | `[laughs] They broke on our walls like little waves.` | voiced |
| 175 | `[sighs] They took our pretty things. Never mind. I know where they sleep.` | voiced |
| 176 | `[mischievously] I put a fish in your fountain. You're welcome.` | voiced |
| 177 | `Listen. Even this far from shore, the well water hums my name.` | voiced |
| 178 | `[playfully] Must you always stare at maps? Come and stare at the rain.` | voiced |
| 179 | `[softly] I was an ocean once, you know. Being small is strange.` | voiced |
| 180 | `[excited] The shrines are waking! First one there gets wet!` | voiced |
| 181 | `[whispers] Something hollow is swimming underneath us. I don't like it, darling.` | voiced |
| 182 | `[dramatically] The Godwell is the deepest water there is. I want it.` | voiced |
| 183 | `[softly] The Age runs out with the tide. Say goodbye nicely, Keeper.` | voiced |
| 184 | `[sighs] Someone else drank from the Godwell this time. The tide will turn, darling.` | voiced |
| 186 | `[whispers] ...rest, Keeper... the roots are listening...` | voiced |
| 187 | `[warmly] Be still a moment, Keeper. Everything that grows, grows slowly.` | voiced |
| 188 | `The field is ours. Tend the wounded first.` | voiced |
| 189 | `[softly] Fall back. A seed that waits is not a seed that loses.` | voiced |
| 190 | `Roots, rise and hold!` | voiced |
| 191 | `[warmly] New branches... I can shelter more of you now.` | voiced |
| 192 | `Walk with me. The forest will keep us safe.` | voiced |
| 193 | `[warmly] Every field will give a little more. Take only what you need.` | voiced |
| 194 | `The horses trust you now, Keeper. Be worthy of it.` | voiced |
| 195 | `My thorns have learned to heal, as well as hurt.` | voiced |
| 196 | `[softly] Let it grow wild. The wild is generous.` | voiced |
| 197 | `[dramatically] My roots have found the bones of the world. I will not be moved.` | voiced |
| 198 | `A crown of leaves. It is lighter than gold, and it lives.` | voiced |
| 199 | `[slowly] A bird has nested on my shoulder. Speak softly, Keeper.` | voiced |
| 200 | `[slowly] The storm has passed. The old tree still stands.` | voiced |
| 201 | `[slowly] Make way. The forest is walking.` | voiced |
| 202 | `The herd is restless, Keeper. There is Hollow on the wind.` | voiced |
| 203 | `The hunt is over. Thank the ones we took.` | voiced |
| 204 | `[whispers] Quiet now. We have their scent.` | voiced |
| 205 | `[warmly] Well built. Leave a little earth around it, for the flowers.` | voiced |
| 206 | `The birds have gone silent, Keeper. An army is near.` | voiced |
| 207 | `[warmly] We bent, and we did not break. Well done, all of you.` | voiced |
| 208 | `[softly] They took the harvest, but not the field. We will sow again.` | voiced |
| 209 | `[softly] There is moss on your northern wall. Please let it stay.` | voiced |
| 210 | `Your people sing while they work. It helps the barley, did you know?` | voiced |
| 211 | `[warmly] Have you eaten today, Keeper? Even roots must drink.` | voiced |
| 212 | `I remember when this city was one seed and a worried face.` | voiced |
| 213 | `The old shrines are open. Let us bring them back to life.` | voiced |
| 214 | `[whispers] The soil is afraid. The Hollow is coming up from below.` | voiced |
| 215 | `[dramatically] The Godwell waits. It has been thirsty for a gentle hand.` | voiced |
| 216 | `[softly] Autumn comes for every Age. Let it fall. I will keep the seeds.` | voiced |
| 217 | `[softly] The Age was not ours. Bury the seeds deep, Keeper. Spring remembers.` | voiced |
| 219 | `[whispers] ...I see you, Keeper... I see everything...` | voiced |
| 220 | `[softly] You came back. Good. I have secrets to share.` | voiced |
| 221 | `[chuckles] They never saw us. They never do.` | voiced |
| 222 | `Let them think they won. Shadows are patient.` | voiced |
| 223 | `[whispers] Darkness... take them.` | voiced |
| 224 | `Another face beneath the hood. They will never know which one is mine.` | voiced |
| 225 | `[softly] We move at dusk. Quietly, Keeper.` | voiced |
| 226 | `[softly] Not all of your dead wish to stay dead. I left the door open.` | voiced |
| 227 | `[whispers] I told their watchmen a bedtime story. They are sleeping.` | voiced |
| 228 | `[softly] I have tied their souls with a better knot.` | voiced |
| 229 | `Two armies beneath one veil. How crowded the dark has become.` | voiced |
| 230 | `[dramatically] The sun asked to come back. I said no.` | voiced |
| 231 | `Death came for your soldiers, Keeper. I sent her home.` | voiced |
| 232 | `My scythe is clean, Keeper. I dislike it clean.` | voiced |
| 233 | `[chuckles] A fine harvest. And so early in the season.` | voiced |
| 234 | `[softly] I only need to visit them once.` | voiced |
| 235 | `[softly] I sat on a throne once. This city is a better one.` | voiced |
| 236 | `They bowed at the end. Everyone bows at the end.` | voiced |
| 237 | `[whispers] They will see the king when it is too late.` | voiced |
| 238 | `[softly] A new building. And such lovely dark corners in it.` | voiced |
| 239 | `[whispers] They are marching on us, Keeper. They think we don't know.` | voiced |
| 240 | `[chuckles] They left in such a hurry. They forgot their shadows.` | voiced |
| 241 | `Let them carry our gold. It will be easier to follow them home.` | voiced |
| 242 | `[whispers] Your cook is in love with the gatekeeper. I tell you everything.` | voiced |
| 243 | `[softly] Don't light that lamp on my account. I prefer you as a silhouette.` | voiced |
| 244 | `I have played chess with the dead all morning. They are very patient.` | voiced |
| 245 | `[chuckles] Somebody out there dreams of killing you. I gave him a worse dream.` | voiced |
| 246 | `[softly] The shrines have opened their eyes. Let us close everyone else's.` | voiced |
| 247 | `The Hollow is not darkness, Keeper. It is what is left when darkness leaves.` | voiced |
| 248 | `[dramatically] The Godwell casts no shadow. I intend to give it mine.` | voiced |
| 249 | `[whispers] The Age is closing its eyes. Sleep well. I will be under the bed.` | voiced |
| 250 | `[whispers] They wear the crown now. Let them. Crowns shine so nicely in the dark.` | voiced |
| 252 | `[whispers] ...order... light... rise, Keeper...` | voiced |
| 253 | `Keeper. The law does not rest, and neither shall we.` | voiced |
| 254 | `Justice is done. Let the record show it.` | voiced |
| 255 | `We yield the field, not the law. We will return.` | voiced |
| 256 | `[dramatically] By the light of Solenne: judgment!` | voiced |
| 257 | `A new mantle of the law. I accept it.` | voiced |
| 258 | `Forward, in good order. The sun goes with us.` | voiced |
| 259 | `Your soldiers will learn faster under a fair judge.` | voiced |
| 260 | `I have laid my hand upon every shield. They will hold.` | voiced |
| 261 | `The scales are mine now. Nothing will be weighed falsely.` | voiced |
| 262 | `[calm] Let them strike the sun. See how long their arms last.` | voiced |
| 263 | `[warmly] Judgment need not only burn. It can mend.` | voiced |
| 264 | `[dramatically] It is noon, and noon casts no shadow to hide in!` | voiced |
| 265 | `My armour is polished and my oath is kept. What are your orders, Keeper?` | voiced |
| 266 | `[proud] Well fought, all of you. Sheathe your swords with honour.` | voiced |
| 267 | `Shields up. I will walk in front.` | voiced |
| 268 | `[warmly] I saw your city from above, Keeper. It shines.` | voiced |
| 269 | `[warmly] Look up, all of you. This light is yours.` | voiced |
| 270 | `Follow my wings. Where they shine, the way is safe.` | voiced |
| 271 | `[proud] Straight walls and true corners. I approve.` | voiced |
| 272 | `An army approaches without right or cause. Close the gates.` | voiced |
| 273 | `[proud] The law held, because you held it.` | voiced |
| 274 | `They have stolen from us. I have written down every name.` | voiced |
| 275 | `[calm] The sundial in your square is two minutes slow. I have corrected the sun.` | voiced |
| 276 | `Two farmers asked me to judge a goat today. The goat was innocent.` | voiced |
| 277 | `[warmly] You work late, Keeper. I have kept the light on for you.` | voiced |
| 278 | `A good ruler is like noon. Plain to see, and hard to argue with.` | voiced |
| 279 | `The shrines stand open. Let them see what order looks like.` | voiced |
| 280 | `[dramatically] The Hollow answers to no law. Then it will answer to me.` | voiced |
| 281 | `[dramatically] The Godwell belongs to whoever can be trusted with it. Forward!` | voiced |
| 282 | `[softly] The sun sets on this Age. We have kept our oath, Keeper.` | voiced |
| 283 | `The Age is judged, and not in our favour. We accept the verdict. We will appeal.` | voiced |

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
| 51 | `+20% gathering speed` |  |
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
| 73 | `Ui` |  |

### scripts/game/sfx_bus.gd

| Line | String | Marks |
|---|---|---|
| 9 | `Sfx` |  |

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
| 572 | `Crushing Blow` |  |
| 600 | `Divine Blow` |  |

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
| 18 | `Shrines you hold, Hollow hunts, places you take, Daily Rites.` |  |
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
| 106 | `%d x %s [1$speed-up\|speed-ups]` | name, order |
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
| 163 | `Comes from Daily Rites, the weekly event and the end of an Age.` |  |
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
| 193 | `They are %s.` | name |
| 194 | `A horde comes about once a day while the Tide lasts, each bigger than the last. On day 42 a Behemoth walks with it. Beat one for Faith, Relics and Sigils.` |  |
| 195 | `Troops at home, your god, your champion and the Walls defend. Call your marches back before they arrive.` |  |
| 196 | `If the city falls they plunder a quarter of what the Storehouse does not protect, and your god is Wounded for %d hours.` |  |
| 207 | `%s, %s left: %s` | name, order |
| 212 | `At work now` |  |
| 219 | `%s rises to level %d in %s.` | name, order |
| 219 | `build:` | glue |
| 221 | `No builder at work: tap a building to raise it.` |  |
| 223 | `Research %s %d is done in %s.` | name, order |
| 226 | `%d [troop\|troops] in training, all done in %s.` | name, order |
| 228 | `Wounded, healing one by one: %s.` | name |
| 229 | `Your city` |  |
| 229 | `%s stage, day %d` | name, order |
| 230 | `Sanctum` |  |
| 230 | `level %d of %d` | order |
| 231 | `Builders` |  |
| 231 | `%d of %d busy` | order |
| 232 | `Beds free` |  |
| 232 | `Troops home` |  |
| 241 | `Carrying: %s` | name |
| 248 | `Led by %s.` | name |
| 249 | `Attack march` |  |
| 249 | `Gatherers` |  |
| 249 | `Scout` |  |
| 249 | `March` |  |
| 251 | `Troops` |  |
| 251 | `Speed` |  |
| 259 | `Elite` |  |
| 260 | `Godseed` |  |
| 260 | `Tier %d` |  |
| 267 | `%s, Ascendant` | name |
| 269 | `Ember only` |  |
| 272 | `Build a %s` | name |
| 273 | `%s stage` | name |
| 284 | `%s (%d%% more damage)` | name, order |
| 286 | `%s (they deal %d%% more)` | name, order |
| 288 | `walls (a tenth of a march in siege breaks them)` |  |
| 290 | `troops of every kind (x%s damage)` | name |
| 300 | `%d Grain an hour` |  |
| 301 | `At home` |  |
| 308 | `Strong against %s.` | name |
| 308 | `Weak against %s.` | name |
| 310 | `Cost: %s; %s s to train.` | name, order |
| 311 | `Locked. Opens at: %s%s` | name, order |
| 319 | ` (%s Faith earned, Sanctum %d).` | name, glue, order |
| 330 | `Uses it after 5 s of fighting, then every %s s.` | name |
| 331 | `%s: %d%% more health, damage and skill than a Rare champion.` | name, order |
| 337 | `%d of %d` | order |
| 337 | `%d of %d` | order |
| 342 | `The march gets +%d%% attack, +%d%% defence.` | order |
| 344 | `Recruit for` |  |
| 344 | `You have` |  |
| 346 | `Kinship: of your god's domain, so +%d%% health and damage.` |  |
| 353 | `Awakened body of %s` | name |
| 354 | `Strength now` |  |
| 355 | `Health and damage grow with the stage: %s.` | name |
| 356 | `You pick one body for the Age. Only the Rite of Rebirth swaps it (%d left).` |  |
| 365 | `Powers: %s. Elite troop: %s.` | name, order |
| 366 | `You can change your god for free until the seed becomes a Sapling.` |  |
| 373 | `Wakes at` |  |
| 373 | `%d (effect x%.1f)` | order |
| 374 | `Recharges in` |  |
| 376 | `Lasts` |  |
| 379 | `Ready again in %s.` | name |
| 380 | `Asleep until your god is %s.` | name |
| 382 | `Divine power of %s` | name |
| 383 | `Cast it, then tap a place the Hollow hold.` |  |
| 384 | `Cast it, then tap a resource field.` |  |
| 384 | `Works for your whole realm at once.` |  |
| 391 | `Pick one of the two; the pick holds for the Age.` |  |
| 393 | `This is your pick.` |  |
| 395 | `You picked %s. The Rite of Rebirth can swap them (%d left).` | name, order |
| 397 | `Opens when your god is %s.` | name |
| 398 | `%s Aspect of %s` | name, order |
| 399 | `The other: %s, %s.` | name, order |
| 409 | `%s talent` | name |
| 410 | `Rank` |  |
| 410 | `%d of %d` | order |
| 410 | `Points left` |  |
| 411 | `Each rank: %s.` | name |
| 411 | `Works on the marches this champion leads.` |  |
| 412 | `Works for your city while this is your lead champion.` |  |
| 419 | `Next: %s, for %s. Needs Forge level %d (yours: %d).` | name, order |
| 421 | `%s, tier %d` | name, order |
| 421 | `Nothing forged yet` |  |
| 422 | `Relics` |  |
| 422 | `Ore` |  |
| 427 | `Banner` |  |
| 427 | `Opens at` |  |
| 427 | `Keeper level %d` |  |
| 428 | `You are` |  |
| 428 | `level %d` |  |
| 428 | `The colour of the cloth over your city and on your marches. Looks only.` |  |
| 429 | `Keeper levels come from all the Faith you ever earn.` |  |
| 437 | `Saved march %d` |  |
| 438 | `with your god` |  |
| 438 | `without your god` |  |
| 438 | `Empty` |  |
| 439 | `Pick troops below, then tap here to save them.` |  |
| 440 | `Tap to pick these troops from the ones at home. To replace it, switch Save on and tap it.` |  |
| 447 | `%s, level %d of %d` | name, order |
| 455 | `%s of %s` | name, order |
| 458 | `Time` |  |
| 462 | `Now: %s.` | name |
| 464 | `Level %d: %s.` | name, order |
| 466 | `Missing %s.` | name |
| 468 | `The highest level.` |  |
| 476 | `%s a level.` | name |
| 478 | `Level %d costs %s and takes %s.` | plural, name, order |
| 480 | `%s research, level %d of 5` | name, order |
| 485 | `Pays: %s.` | name |

### scripts/ui/intro.gd

| Line | String | Marks |
|---|---|---|
| 8 | `The world of Vael was once a body: the body of the Maker, the first god.` |  |
| 9 | `The five gods who served him killed him, then each other. Their power hardened into seeds.` |  |
| 10 | `A thousand years later, the seeds are waking. One has chosen you.` |  |
| 50 | `Skip` |  |
| 132 | `Choose your god` |  |
| 134 | `You can change your mind for free until your seed becomes a Sapling.` |  |
| 146 | `Plant this seed` |  |
| 224 | `Plant the %s seed` | name |

### scripts/ui/lang.gd

| Line | String | Marks |
|---|---|---|
| 16 | `English` |  |
| 16 | `Deutsch` |  |
| 16 | `Italiano` |  |
| 21 | `Husk` |  |
| 21 | `Stonegrub` |  |
| 21 | `Rotwing` |  |
| 21 | `Hollow Knight` |  |
| 23 | `Dread Rider` |  |
| 24 | `Starshot Archer` |  |
| 25 | `Siege Tower` |  |
| 25 | `Titan Engine` |  |
| 26 | `Ashborn Berserker` |  |
| 26 | `Rootbreaker Treant` |  |
| 27 | `Veil Archer` |  |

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
| 51 | `Plant a god. Take the Godwell.` |  |
| 64 | `Continue` |  |
| 68 | `New realm` |  |
| 69 | `Settings` |  |
| 71 | `Quit` |  |
| 83 | `Prototype build · Season 1` |  |
| 105 | `Waking your realm…` |  |
| 110 | `Planting the Godseed…` |  |
| 112 | `Start a new realm?` |  |
| 113 | `Your current realm (%s) will be lost.` | name |
| 119 | `New realm` |  |
| 121 | `Planting the Godseed…` |  |
| 122 | `Keep mine` |  |
| 133 | `That save could not be read.` |  |

### scripts/ui/ui_kit.gd

| Line | String | Marks |
|---|---|---|
| 167 | `Settings` |  |
| 170 | `Sound effects` |  |
| 202 | `Graphics` |  |
| 205 | `High` |  |
| 211 | `Low` |  |
| 220 | `Battery saver` |  |
| 222 | `Off` |  |
| 225 | `Off` |  |
| 231 | `Notifications` |  |
| 233 | `On` |  |
| 233 | `Off` |  |
| 236 | `On` |  |
| 236 | `Off` |  |
| 246 | `Subtitles` |  |
| 247 | `Vibration` |  |
| 248 | `Larger text` |  |
| 249 | `Less motion` |  |
| 251 | `Low graphics draws the 3D at 75% resolution without shadows: smoother on older phones. Notifications: builds done, attacks coming (at most 3 a day besides attack alerts).` |  |
| 257 | `Done` |  |
| 266 | `Language` |  |
| 273 | `Automatic (%s)` | name |
| 296 | `On` |  |
| 296 | `Off` |  |
| 299 | `On` |  |
| 299 | `Off` |  |
| 455 | `Daily Rites` |  |
| 455 | `See the Daily` |  |
| 455 | `Weekly event` |  |
| 458 | `Battle test` |  |
| 459 | `Train champion` |  |
| 460 | `Forge:` |  |
| 460 | `Speed up` |  |
| 460 | `Finish now` |  |
| 461 | `Select all` |  |
| 461 | `Fire Burst` |  |
| 462 | `Star up` |  |
| 463 | `New realm` |  |
| 463 | `Reset talents` |  |
| 463 | `Yes, tell me` |  |
| 463 | `Begin the next` |  |
| 464 | `Save and exit` |  |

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
| 134 | `Outer Wilds` |  |
| 134 | `Heartlands` |  |
| 134 | `Shrine ring` |  |
| 134 | `The Godwell` |  |
| 339 | `The Heart` |  |
| 343 | `Gate of the Godwell` |  |
| 347 | `Outer Pass` |  |
| 350 | `Inner Pass` |  |
| 354 | `Shrine` |  |
| 355 | `home` |  |
| 355 | `Your city` |  |
| 369 | `Behemoth` |  |
| 419 | `Ruins` |  |

### scripts/world/world_map.gd

| Line | String | Marks |
|---|---|---|
| 15 | `Grain field` |  |
| 15 | `Timber forest` |  |
| 15 | `Stone quarry` |  |
| 15 | `Ore mine` |  |
| 81 | `Pass captured!` |  |
| 81 | `Shrine captured!` |  |
| 285 | `%s Lv %d` | name, order |
| 287 | `Hollow lair Lv %d` |  |
| 289 | `%s (Guardian Lv %d)` | name, order |
| 291 | `Shrine` |  |
| 293 | `Ruins Lv %d` |  |
| 295 | `Behemoth: %s` | name |
| 519 | `\u26A0 %s attacks your city in %s, %s` | name, order |
| 552 | `Onward` |  |
| 565 | `Enter your city to go on.` |  |
| 632 | `Nothing yet. Reports, rewards and the Age's story arrive here.` |  |
| 642 | `%sDay %d  ·  %s` | name, order |
| 651 | `Day %d  ·  %s` | name, order |
| 656 | `Attached: %s` | name |
| 658 | `Claimed` |  |
| 658 | `Claim` |  |
| 662 | `Claimed: %s` | name |
| 669 | `Back` |  |
| 687 | `Ends in %d h %02d m.` | order |
| 688 | `Every week: Builder's Rite (Mon-Tue), Hunter's Rite (Wed-Thu), Faith Festival (Fri), War Rite and the Behemoth Raid (Sat-Sun).` |  |
| 693 | `%d points:  %s` | plural, name, order |
| 709 | `Claimed` |  |
| 709 | `Claim` |  |
| 713 | `Event reward: %s` | name |
| 717 | `%d points` | plural |
| 722 | `Welcome back, Keeper` |  |
| 724 | `Your god kept a gift for your return: %s.` | name |
| 725 | `Catch up: claim today's Daily Rites, check this week's event, and send your marches out again.` |  |
| 729 | `Thank you` |  |
| 740 | `Age %d: %s  ·  day %d of %d` | name, order |
| 742 | `This Age's rule: %s.` | name |
| 746 | `%s  Days %d-%d  %s%s` | name, order |
| 754 | `You: %d (Gates held %d)` | order |
| 757 | `Dominion:  %s` | name |
| 759 | `Whoever is first when day %d ends takes the Godwell. The Heart pays as much as six Gates.` | plural |
| 763 | `Age %d: %s (%s), %s, rank %d` | name, order |
| 765 | `Pantheon:  %s` | name |
| 766 | `Keeper level %d (from all the Faith you have ever earned). Titles: %s` | name, order |
| 767 | `none yet` |  |
| 773 | `Banners:` |  |
| 776 | `%s (Keeper %d)` | name, order |
| 788 | `Codex (%d / %d)` | order |
| 797 | `Codex  ·  %d of %d pages` | plural, order |
| 826 | `%d still hidden` |  |
| 834 | `Pages unlock as you play: beat a new kind of Hollow, clear ruins, recruit champions of other gods, break through a Pass.` |  |
| 839 | `Back` |  |
| 845 | `New Codex page: %s` | name |
| 859 | `The %s ends` | name |
| 862 | `%d.  %s  -  %d Dominion` | name, order |
| 864 | `%s\nYour title: %s. %d Ichor waits in your mail, and %s stands in your Pantheon.` | plural, name, order |
| 867 | `A new Age begins: %s (%s). Your city, troops, research and seed start again; your champions, Ichor, speed-ups, titles and Pantheon stay. Choose your god again.` | name, order |
| 871 | `Begin the next Age` |  |
| 879 | `%s is marching on your city! Bring your army home.` | name |
| 894 | `%s is at your gates. Defend!` | name |
| 903 | `Your city held!` |  |
| 903 | `Your city was plundered` |  |
| 904 | `%s attacked while you were away. Your city held.` | name |
| 904 | `%s attacked while you were away and broke through.` | name |
| 905 | `%s attacked. Your city held.` | name |
| 905 | `%s attacked and broke through.` | name |
| 908 | `Losses: %s (wounded go to the Hospital while it has room)` | name |
| 910 | `Plundered: %s. A bigger Storehouse protects more.` | name |
| 912 | `Your god is Wounded for %d hours: half the Faith, no powers, and %d Faith toward its next stage is lost.` | order |
| 913 | `Your god is Wounded for %d hours: half the Faith, no powers.` |  |
| 916 | `Spoils: %s` | name |
| 921 | `Continue` |  |
| 928 | `%s lost. %s` | name, order |
| 947 | `Daily Rites  -  day %d` |  |
| 948 | `Five rites a day. Each pays Faith and resources; finish all five for the Rite of the Day. New rites at the next day (in %dh %02dm).` | order |
| 970 | `Claimed` |  |
| 970 | `Claim` |  |
| 974 | `Rite done: %s` | name |
| 982 | `Rite of the Day (all five):  %s` | name |
| 989 | `Claimed` |  |
| 989 | `Claim` |  |
| 993 | `Rite of the Day: %s` | name |
| 1004 | `%s: %s  (scouted)` | name, order |
| 1011 | `%s: about %d-%d. Scout it to see exactly what is there.` | name, order |
| 1015 | `Scout (%d Grain)` |  |
| 1022 | `All %d march slots are busy.` | plural |
| 1026 | `No way there yet.` |  |
| 1029 | `Not enough Grain.` |  |
| 1035 | `Scouts sent. A report lasts an hour.` |  |
| 1040 | `A champion joins you` |  |
| 1055 | `%s champion of %s` | name, order |
| 1057 | `Your champion leads every attack and uses the skill without being told. %s: %s Of your god's domain, so %d%% stronger (Kinship).` | name, order |
| 1062 | `Welcome` |  |
| 1070 | `%s speaks` | name |
| 1073 | `Your hunt brought home %d Faith, and your seed drank it. Faith is how a god grows: at %d Faith earned (and Sanctum level 5) your seed becomes a Sapling, with new troops and its first Aspect.` | order |
| 1076 | `Onward` |  |
| 1082 | `Your realm is yours` |  |
| 1084 | `You planted a god, raised a city, won your first battle and sent out gatherers.` |  |
| 1085 | `\u2022  Hunt Hollow lairs for Faith and grow your seed.\n\u2022  Build and upgrade in your city; output waits there to be collected.\n\u2022  From day 5, take an Outer Pass to open the Heartlands. It has walls, so bring siege.\n\u2022  Hold your finger on anything (a resource, a troop, a button) to read about it.\n\u2022  Your realm saves itself, and time keeps running while you are away.` |  |
| 1091 | `A gift from your god: %s. Ichor finishes timers at once; speed-ups cut them short.` | name |
| 1092 | `Your first Daily Rites are waiting: five tasks a day, each with a reward.` |  |
| 1095 | `See the Daily Rites` |  |
| 1136 | `Your god grows: %s! New troops unlocked.` | name |
| 1140 | `Your god becomes %s` | name |
| 1163 | `“You made me %s. I have not forgotten.”` | name |
| 1169 | `New troops open. Choose an Aspect in Powers & Aspects.` |  |
| 1170 | `New troops open. Choose your god's body in God & champion.` |  |
| 1171 | `In battle your god now has x%s the health and damage it had.` | name |
| 1175 | `Onward` |  |
| 1185 | `Your army has arrived: %s. To battle!` | name |
| 1194 | `March home. %s` | name |
| 1194 | `Nothing gained.` |  |
| 1322 | `%s  ·  level %d` | name, order |
| 1324 | `Beaten. %s is rebuilding: back in %s.` | name, order |
| 1326 | `A rival lord with a city and an army of their own. Beat the army at the gate and plunder the city.` |  |
| 1327 | `Army` |  |
| 1328 | `Plunder: %s` | name |
| 1332 | `The Heart of the Godwell` |  |
| 1332 | `Gate of the Godwell` |  |
| 1333 | `Whoever holds the Heart and 2 Gates earns 6 Dominion a minute.` |  |
| 1334 | `Each Gate earns its holder 1 Dominion a minute.` |  |
| 1334 | `The most Dominion when Ascension ends wins the Age, yours or a rival's.` |  |
| 1336 | `A host of the Hollow holds it, far bigger than at any Pass, with a Guardian at its head.` |  |
| 1339 | `You hold it. Every %d hours the rival alliances storm it, and %d times in 100 they get in.%s` | name, order |
| 1341 | ` Below 2 Gates you lose it.` | glue |
| 1345 | `Hold 2 Gates first: only then can the Heart be held.` |  |
| 1347 | `Guardians` |  |
| 1352 | `Searched. Hollow creep back into these ruins in %s.` | name |
| 1354 | `What is left of the gods' old houses. A march led by your champion can search them for Sigils and Relics.` |  |
| 1356 | `Hollow` |  |
| 1357 | `Loot: %s` | name |
| 1359 | `Your champion is away. Ruins need a champion to lead the search.` |  |
| 1363 | `Shrine ring` |  |
| 1366 | `You hold this Pass. Your marches can go through into the %s.%s` | name, order |
| 1367 | ` The Hollow Tide may take it back.` | glue |
| 1369 | `A Hollow Guardian holds the way into the %s. Take the Pass and your marches can go through.` | name |
| 1370 | `Guardians` |  |
| 1377 | `Shrine` |  |
| 1379 | `You hold this shrine: %d Faith an hour.%s` | name, order |
| 1380 | ` Every %d hours a rival alliance comes for one of your shrines, and half the time it wins.` | glue |
| 1381 | ` Every %d hours the Hollow take back one of your Passes or shrines.` | glue |
| 1384 | `The Hollow guard it. It pays you %d Faith an hour for as long as you hold it. Rivals want it too.` |  |
| 1385 | `Guardians` |  |
| 1394 | `Cleared. The Hollow gather here again in %s.` | name |
| 1399 | `The Hollow Tide: this lair fights as level %d, and pays for it.` |  |
| 1400 | `Hollow` |  |
| 1401 | `Loot: %s` | name |
| 1406 | `Slain. Another Behemoth rises from the Hollow in %s.` | name |
| 1408 | `The biggest of the Hollow, and a different one each day. Bring your strongest army and your god.` |  |
| 1409 | `The weekend's Behemoth Raid: half as much loot again.` |  |
| 1411 | `Hollow: %s` | name |
| 1412 | `Loot: %s` | name |
| 1417 | `Depleted. It grows back in %s.` | name |
| 1419 | `%d %s left.` | name, order |
| 1433 | `Marching to %s` | name |
| 1433 | `Gathering at %s` | name |
| 1433 | `Returning from %s` | name |
| 1433 | `Fighting at %s` | name |
| 1442 | `Carrying: %s` | name |
| 1447 | `Recall` |  |
| 1451 | `Follow` |  |
| 1459 | `Your city  -  %s stage` | name |
| 1461 | `Enter city` |  |
| 1474 | `Speed up` |  |
| 1474 | `Training` |  |
| 1541 | `Train %d` |  |
| 1544 | `Not enough resources.` |  |
| 1544 | `Locked.` |  |
| 1549 | `Not yet open` |  |
| 1576 | `Your god and champion` |  |
| 1577 | `%s, %s. Stage: %s (%d Faith earned%s).` | name, order |
| 1578 | `, next at %d` |  |
| 1578 | `Chosen for this Age.` |  |
| 1595 | `Awakened: %s` | name |
| 1611 | `Champions (one from your god's domain gets the Kinship bonus, +10%%). Sigils %d  ·  Relics %d.` | order |
| 1611 | `Tap yours to lead; tap another to recruit it with Sigils.` |  |
| 1617 | `%s\nLv %d  %s` | name, order |
| 1618 | `%s\n%d Sigils` | name, order |
| 1640 | `Your champion is away with a march.` |  |
| 1649 | `%s joins you.` | name |
| 1654 | `%s - %s, %s. Skill: %s.%s` | name, order |
| 1655 | `  (away with a march)` | glue |
| 1663 | `No second champion` |  |
| 1667 | `Second: %s (Lv%d)` | name, order |
| 1672 | `Second champion` |  |
| 1673 | `Fights beside your lead champion with its own strength and skill.` |  |
| 1674 | `The march's bonuses, talents and gear still come from the lead.` |  |
| 1681 | `Train champion` |  |
| 1689 | `%d talent [point\|points] to spend%s.` | name, order |
| 1690 | ` (from level %d)` | glue |
| 1691 | `Field: marches this champion leads. Garrison and Gathering: your city, while this is your lead champion.` |  |
| 1725 | `Reset talents (50 Ichor)` |  |
| 1732 | `Back` |  |
| 1744 | `%s  ·  level %d  ·  %s` | name, order |
| 1749 | `Level, stars, gear` |  |
| 1749 | `Talents (%d)` |  |
| 1759 | `%s, %s. Skill: %s.  Health x%.2f, damage x%.2f%s.  Sigils %d  ·  Relics %d  ·  Ore %d` | name, order |
| 1761 | ` (with Kinship)` | glue |
| 1763 | `XP %d / %d to level %d: champions learn by leading battles (more for wins and harder Hollow).` | order |
| 1777 | `Star up: %d Sigils` |  |
| 1785 | `Gear (forged at the Forge, Forge level %d):` |  |
| 1791 | `%s tier %d` | name, order |
| 1800 | `Forge: %d Relics, %d Ore` | order |
| 1811 | `Back` |  |
| 1822 | `Training: idle` |  |
| 1822 | `OUT OF GRAIN: training and healing have stopped.` |  |
| 1825 | `Training: %s (%s)%s` | name, order |
| 1826 | `  +%d queued` | glue |
| 1833 | `Sanctum %d  ·  builders %d/%d busy` | order |
| 1834 | `output ready` |  |
| 1835 | `%d [troop\|troops] home, eating %d Grain an hour` | order |
| 1836 | `%s is home` | name |
| 1836 | `%s is away` | name |
| 1876 | `No troops at home. Train some in your city.` |  |
| 1877 | `Attack` |  |
| 1877 | `Gather` |  |
| 1901 | `Clear` |  |
| 1901 | `Fill` |  |
| 1903 | `Sending %d / %d   carries %d of %d` | order |
| 1906 | `Sending %d / %d troops%s%s%s` | plural, name, order |
| 1911 | `%s leads` | name |
| 1932 | `Clear` |  |
| 1965 | `A march holds %d troops (War Camp %d).` | plural, order |
| 1978 | `Save` |  |
| 1982 | `Save a march` |  |
| 1983 | `Switch this on, then tap one of the three marches: it keeps the troops picked now.` |  |
| 1988 | `March %d: %s` | name, order |
| 2000 | `Pick some troops first, then save them.` |  |
| 2005 | `March %d saved.` |  |
| 2020 | `All %d march slots are busy (more at higher stages).` | plural |
| 2038 | `The way is shut. Capture a Pass in the mountain wall first.` |  |
| 2039 | `No way through to there.` |  |
| 2045 | `Choose some troops first.` |  |
| 2053 | `March sent, veiled: it slips through the Passes.` |  |
| 2053 | `March sent.` |  |
| 2171 | `no troops` |  |
| 2184 | `%d Ichor` |  |
| 2187 | `%d x %s [1$speed-up\|speed-ups]` | name, order |
| 2277 | `My city` |  |
| 2278 | `Daily Rites` |  |
| 2280 | `Mail` |  |
| 2282 | `Weekly event` |  |
| 2284 | `Season` |  |
| 2287 | `Godwell` |  |
| 2288 | `Whole map` |  |
| 2291 | `Menu` |  |
| 2367 | `%s: home` | name |
| 2369 | `%s: recovering %s` | name, order |
| 2370 | `%s: marching` | name |
| 2371 | `Day %d  %s  %s   \|   Troops %d   \|   %s   \|   Marches %d/%d` | name, order |
| 2378 | `Daily Rites (%d)` |  |
| 2378 | `Daily Rites` |  |
| 2384 | `Mail (%d)` |  |
| 2384 | `Mail` |  |
| 2388 | `Weekly event (%d)` |  |
| 2388 | `Weekly event` |  |
| 2497 | `Menu` |  |
| 2502 | `Resume` |  |
| 2503 | `Settings` |  |
| 2506 | `Save` |  |
| 2510 | `Realm saved.` |  |
| 2511 | `Save and exit` |  |
| 2522 | `Battle test` |  |
| 2523 | `Showcase` |  |
| 2529 | `%d h %d min` | order |
| 2529 | `%d min` |  |
| 2530 | `Welcome back` |  |
| 2531 | `You were away %s (your realm then slept; time away counts up to 3 days).` | name |
| 2531 | `You were away %s.` | name |
| 2535 | `Brought home: %s` | name |
| 2538 | `Troops trained or back home: %s` | name |
| 2541 | `Waiting in your city: %s (Enter city to collect)` | name |
| 2543 | `Your realm kept watch. Nothing new.` |  |
| 2547 | `Continue` |  |
| 2561 | `Divine powers` |  |
| 2562 | `%s: three powers wake at Sapling, Exalted and Ascendant. Aspects can change them.` | name |
| 2580 | `(rank %d)` |  |
| 2581 | `lasts %s, recharges %s` | name, glue, order |
| 2581 | `recharges %2$s` | glue |
| 2587 | `(Target: a Hollow site.)` |  |
| 2588 | `(Target: a resource field.)` |  |
| 2592 | `Cast` |  |
| 2601 | `Wounded` |  |
| 2608 | `Active` |  |
| 2614 | `Rank %d: %s Faith  (+10%% effect, -10%% recharge)` | name, order |
| 2619 | `%s rises to rank %d.` | name, order |
| 2643 | `%s: tap a place the Hollow hold.` | name |
| 2643 | `%s: tap a resource field.` | name |
| 2657 | `%s needs a Hollow site. Cast again from Divine powers.` | name |
| 2658 | `%s needs a resource field. Cast again from Divine powers.` | name |
| 2679 | `%s on %s!` | name, order |
| 2679 | `%s on %s and %d more!` | name, order |
| 2715 | `Your god is Wounded %s` | name |
| 2717 | `Veilstep: %d [march\|marches]` |  |
| 2724 | `The pick holds: the Rite of Rebirth is used for this Age.` |  |
| 2726 | `Rite of Rebirth` |  |
| 2727 | `Change your %s pick to %s? You have %d [Rite\|Rites] of Rebirth this Age. The new pick holds.` | name, order |
| 2733 | `Change` |  |
| 2742 | `Keep it` |  |
| 2747 | `Aspects: pick one of two at each stage (Awakened: the body, in God & champion).` |  |
| 2748 | `Rite of Rebirth: %d left to swap a pick.` |  |
| 2748 | `The Rite of Rebirth is used.` |  |
| 2765 | `%s chosen.` | name |

### scripts/world/world_overlay.gd

| Line | String | Marks |
|---|---|---|
| 56 | `The Heart` |  |
| 66 | `%s  (yours)` | name |
| 69 | `%s  Guardian Lv %d` | name, order |
| 72 | `Shrine  (yours)` |  |
| 76 | `Hollow  Lv %d` |  |
| 79 | `Cleared  %s` | name |
| 87 | `Behemoth slain  %s` | name |
| 91 | `%s Lv%d  %d` | name, order |
| 94 | `Depleted  %s` | name |
