#!/usr/bin/env python3
"""Measures every file and writes scripts/game/sound_levels.gd: the gain that brings each one to the level of its kind.
Run it after adding or changing a sound.   python3 tools/audio/levels.py
Effects are matched on their loudest 400 ms, music, beds and voices on their whole length (both LUFS). Files stay as
they are. The limits keep a thin, spiky sound from being pushed into the limiter: peak after gain at most PEAK."""
import glob, os
from measure import measure, ROOT

MUSIC, VOICE, AMBIENT = -17.0, -16.0, -26.0
PEAK = {"sfx": -1.0, "voice": 2.0, "music": 0.0, "ambient": 0.0}     # voices: the limiter may shave a consonant
WHISPER = {"aurum_stage1", "verdant_stage1", "tide_stage1", "tide_greet_soft", "aurum_greet_soft"}     # meant to be quiet
BED = {"forest": -27.0, "coast": -27.0, "battle": -22.0, "city": -25.0, "war": -28.0}   # war: drums under the map bed when at war
SFX = [   # loudest 400 ms
    (-24.0, "panel_open panel_close research select order_move"),
    (-22.0, "click order_attack mail collect tap_*"),
    (-20.5, "swing swing_spear hit hit_shield hit_light arrow_hit bow crossbow sling hollow_attack hooves"),
    (-19.0, "error train build_start forge speedup claim spell ram catapult hit_structure death hollow_death order_done blessing oath caravan tiding tiding_return tiding_good tiding_bad saga_step"),
    (-17.0, "boulder collapse skill* march_* build_done site_lost battle_start roar siege_broken truce vault_open deed age_gong island_change vow_sworn vow_kept vow_broken chief_call chief_fall saga_told"),
    (-15.0, "alarm hollow_horn capture champion stage_up seed_root victory defeat god_fall fire_burst power_* war_declared siege_start last_night crown_won crown_lost"),
]


def target(n):
    import fnmatch
    for t, names in SFX:
        if any(fnmatch.fnmatch(n, p) for p in names.split()):
            return t
    print("no level named for", n)
    return -20.0


out = ["class_name SoundLevels", "extends RefCounted",
       "## Gain in dB for every sound file, written by tools/audio/levels.py from measured loudness. Do not edit by hand.", "",
       "const GAIN := {"]
for kind in ("music", "ambient", "sfx", "voice"):
    row = []
    for p in sorted(glob.glob(f"{ROOT}/{kind}/*.ogg")):
        n = os.path.basename(p)[:-4]
        m = measure(p)
        if kind == "sfx":
            g = target(n) - m["short"]
        else:
            t = {"music": MUSIC, "voice": VOICE - (3.0 if n in WHISPER else 0.0), "ambient": BED.get(n, AMBIENT)}[kind]
            g = t - m["lufs"]
        g = min(g, PEAK[kind] - m["peak"])
        row.append(f'"{n}": {g:.1f}')
    out.append(f'\t"{kind}": {{')
    line = "\t\t"
    for r in row:
        if len(line) + len(r) > 118:
            out.append(line.rstrip()); line = "\t\t"
        line += r + ", "
    out += [line.rstrip(), "\t},"]
out += ["}", "", "", "static func gain(kind: String, n: String) -> float:", "\treturn float(GAIN[kind].get(n, 0.0))", ""]
# normpath: audio/ may be a link to another checkout, whose scripts/ must not be written
open(os.path.normpath(os.path.join(ROOT, "..", "scripts", "game", "sound_levels.gd")), "w").write("\n".join(out))
