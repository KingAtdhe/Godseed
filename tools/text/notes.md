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

Lines to re-record when there is credit, because the rules moved on since they were spoken:

| Line | Now | Why | Suggested |
|---|---|---|---|
| tide_raid | "Visitors, Keeper! The rude kind, with spears." | also plays for a Hollow horde, which carries no spears | "Visitors, Keeper! The rude kind. They did not even knock." |
| ember_raid | "Do you smell that? Iron and fear. Someone is coming." | the Hollow feel no fear | "Do you smell that? Something is coming that does not know us yet." |
| ember_aspect_pyrelord | "Their walls will be my kindling." | Pyrelord burns the garrison, not walls | "I will leave my brand on them, and the brand will not go out." |
| umbra_age_interregnum, aurum_age_interregnum | "Sleep well..." / "We have kept our oath, Keeper." | fine for a win; nothing is said when a rival takes the Age | one new line per god for a lost Age |
