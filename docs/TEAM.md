# GODSEED team

Ten roles, each with its own instructions in `.claude/agents/<role>.md`. The producer hands out jobs, reviews, merges and reports. Nothing goes to main without Saba's yes.

## Job board (17 Dec 2026)

| Role | Job | Finish line | Status |
|---|---|---|---|
| producer | Run the board, review and merge every branch, full check list, report | Every merged job checked together | working |
| build-engineer | Shrink the download (546 MB) | As near 150 MB as looks allow, with before and after shots | done, merged 17 Dec |
| ux-engineer | Long-press for details; panels and HUD on phones | Hold anything to learn what it does; nothing off screen | done, merged 17 Dec |
| technical-artist | Umbra's circle; look at every place and fix the weak spots | Before and after shots; draw calls not higher | done, merged 17 Dec |
| sound-designer | Level the mix; sounds for silent actions | Measured loudness in range; no silent button or event | done, merged 17 Dec |
| gameplay-designer | The five gods, champions and late game measured and balanced | No trap pick, no only pick; 56 days still paced | done, merged 17 Dec |
| animator | Every character's motion, blow timing, deaths | Pose strips and films clean | done, merged 17 Dec |
| writer | Every description matches the rules; story gaps | No wrong number or rule in any text | done, merged 17 Dec |
| localization | Languages from the GDD | Every screen translated, nothing cut off | done, merged 17 Dec |
| qa-tester | Play the merged game to break it, every god and stage | No open serious bug | done, merged 17 Dec |

## Next jobs (after round 1 to 4)

| Role | Job |
|---|---|
| technical-artist (working) | Interface draw calls on the world map (about 500 a frame, Godot 4.7.2 draws each letter by itself): measure Godot 4.4, or cache still text as pictures |
| build-engineer | From 181 MB to under 150: first download with the engine, map, city and first god; the rest after the first start |
| gameplay-designer (working) | Big hordes fight the same as small ones; Sanctum ends at 24; losing battles replay after closing the app |
| sound-designer | Re-record tide_raid, ember_raid, ember_aspect_pyrelord; an "Age lost" line per god |
| localization | Polish; native readers for German, French, Spanish, Italian, Portuguese |
| animator | Sliding feet of the Saplings, the Bone Bell, the Huntmother and the Knights' horse |

Each worktree needs its own save folder: set XDG_DATA_HOME.

## Day two (18 Dec 2026), done and merged
- technical-artist: interface drawn in far fewer calls (world at home 1,479 -> 258).
- gameplay-designer: army size counts truthfully, Behemoth a raid boss, battles survive closing the app, pacing back (Ascendant ~35, Sanctum 25 ~day 54).
- build-engineer: APK 109 MB plus a 68 MB pack fetched after the first start, with stand-ins meanwhile.
- sound-designer: three lines re-recorded, an "Age lost" line per god, a Hollow horn.
- animator: sliding feet gone, smooth blends, stand-ins fight with their own moves.
- localization: Polish; notification channel names translated (built by the workflow).

## Done 18-19 Dec (all on main, see HANDOFF items 34-37)
Saga content and its look, Paragons' horse re-rig, fair Dominion, Saga sounds, names in sentences, memory leak fix, toasts/chips/claim locks, daily tidings, second sagas, alliance stories, first-hour speed-ups, Ages 4-6 tested.

## Done 21-22 Dec (HANDOFF item 38, on claude/godseed-assets)
- qa-tester: test round on rounds 36-37, five bugs fixed (Android back froze the tutorial for good, stale and repeated tidings, Mail order).
- gameplay-designer (+ writer's voice): 34 tidings, Age events, broods and chiefs, second oaths, god vows; War Orders 3%.

## Done 22 Dec (HANDOFF item 39)
- ux-engineer: Champions list fits, relief line, toasts off headers, Mail font, grouped numbers.
- technical-artist: cave vault, flat siege camps, draped rings, skill close-ups, chief look.

## Done 22 Dec (HANDOFF item 40)
- gameplay-designer: steady pacing simulation, Tide's Aspects, moods side by side, late alliance stories.
- sound-designer: 11 sounds for tidings, vows, chiefs, Age events and saga steps (44 credits).

## Done 22 Dec (HANDOFF item 41)
- qa-tester: test round on rounds 38-40, five bugs fixed (chief re-rolled after closing the app, panel vs battle chief, wrong alliance's caravan, day-55 follow-up, 5 px scroll).
- writer: 358 new texts read, 29 rewritten, 168 translations redone.

## Done 22 Dec (HANDOFF item 42)
- gameplay-designer: the mission chain (86 missions, 10 chapters), rules, rewards, API.
- ux-engineer: Missions button and card, Go to every target, Claim, waiting, toasts.
- writer: deeper oaths in each champion's own voice.

## Done 22-23 Dec (HANDOFF item 43)
All roles: the whole game re-checked and repaired, final gate passed, on main.

## Done 23 Dec (HANDOFF item 44)
- gameplay-designer: the Behemoth once a day, only real lairs count as Hollow lairs, goals eased, pacing re-measured.
- writer: 50 chapter lines, ten per god, six languages.
- sound-designer: 44 of them recorded and spoken when a chapter opens (2,497 credits); six left (chapter 10, Verdant 9).

## Done 23 Dec (HANDOFF item 45)
- animator: runs for the Militia and the Slinger, footsteps without credits, chimes one after another.
- localization: the 1,871 older texts re-read, about 680 corrections, tiding answers in the imperative.

## Done 23 Dec (HANDOFF item 46)
- animator: runs for the Flameborn and the Ember Sapling, blow times.
- gameplay-designer: Tide and Umbra over 100 Ages (luck, no change), troop card texts.

## Done 24 Dec (HANDOFF item 47)
- qa-tester: test round on rounds 44-46, nine faults fixed.
- animator: hooves, wheels and legs that meet the ground, room for wings on marches.

## Working: the look (from 24 Dec 2026, HANDOFF item 48)
- technical-artist A: characters, battles, phone textures. Two passes merged.
- technical-artist B: map and city. Two passes merged.
- ux-engineer: the interface made anew (item 50). Merged.
- technical-artist: people, faces, bosses, Automatic graphics (item 50). Merged.

- all: test round on round 50, Rotroot and the Tidelord rigged (item 51). Merged.
- all: the shop, Season Pass, looks, Google Play plugin (item 52). Merged.

## Next jobs (from 24 Dec 2026)
| Role | Job |
|---|---|
| animator | Blows and deaths of their own for the Drowned Choir and the Bone Bell (sculpt_bosses.py, as Rotroot's) |
| build-engineer | The APK under 150 MB again without losing the sharper ground |
| build-engineer | If the repository goes private again: build the full APK (the split needs a public place for the 71 MB pack) |
| gameplay-designer | The Crown decides most Ages (41 of 42 with it, 13 of 58 without): too much? (Saba decides) |
| sound-designer | The six chapter lines left (about 360 credits, when Saba agrees) |
| sound-designer | War versions of the themes (costs credits: ask Saba first) |
| animator | The Huntmother's blow on her new stride; draw calls of the engines in a siege |
| localization | Native readers |
| everyone | A six-mission prologue campaign, if Saba wants it; a real phone |
