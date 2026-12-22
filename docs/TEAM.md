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
| technical-artist (working) | Interface draw calls on the world map (about 500 a frame, Godot 4.3 draws each letter by itself): measure Godot 4.4, or cache still text as pictures |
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

## Next jobs (from 21 Dec 2026)
| Role | Job |
|---|---|
| build-engineer | When GitHub Actions builds again (billing): check the APK and the 68 MB pack; run the APK on an Android emulator here with the pack download; a two-minute phone checklist for Saba to use only if she wants |
| gameplay-designer | Sanctum 25 near day 52 on the steadier simulation: decide whether to slow the late economy a little; overall win rate 58% |
| writer + sound-designer | Mission chapter lines in each god's own voice, voiced (credits: 48k) |
| qa-tester (2) | Play the mission chain by hand-like taps through a whole Age |
| ux-engineer (2) | Ember's day-33 vow shows a stage number as progress; tiding "find it on the map" when the event already stands |
| gameplay-designer (2) | The moneylender's return lost at the Age's end |
| ux-engineer | Academy card scrolls slightly at 16:9 with larger text; screenshots in fr, es, it, pt_BR, pl |
| technical-artist | Vault door's gold runes and dim rock wall; Rotwing chief crown |
| animator | Benedikt's staff detached in a skill frame |
| sound-designer | War versions of themes only if credits allow (750 each) |
| qa-tester | Longer monkey runs (30 min per god) on the merged rounds 38-41 |
| everyone | Native readers for six languages; a real phone |
