#!/usr/bin/env python3
"""The download split: what the APK holds and what comes later in the extra pack (godseed_more.zip).

  python3 tools/packs.py              writes the presets in export_presets.cfg ("Android" = the test APK,
                                      "Android pack" = the extra pack, "Android release" = the bundle for Google
                                      Play, always with everything) from "Android" and MORE below. Run it on an imported
                                      project (the GLB textures exist only then) and commit the result; the
                                      workflow runs it again after its import.
  python3 tools/packs.py --whole      no split: the "Android" preset carries the extra pack's files too (the workflow
                                      does this while the repository is private: a phone cannot fetch the pack from
                                      a private release, it would show stand-ins for good). Do not commit the result.
  python3 tools/packs.py --estimate X.apk   what the split would weigh, read from a built APK (or .zip)
  python3 tools/packs.py --list       the files of the extra pack

MORE is the one list: globs on res:// paths (fnmatch). Everything that matches leaves the APK and goes in the pack;
the game shows stand-ins until the pack is there (scripts/game/packs.gd), so anything may be moved here as long as
the stand-in code covers it. The same globs are in scripts/game/packs.gd (PACK_GLOBS) for the GODSEED_NO_PACK=1 test
mode; `--check` says when the two differ."""
import fnmatch, os, re, sys, zipfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TROOPS_LATER = ["shieldwardens", "templars", "godguard", "knights", "dreadriders", "paragons", "longbows",
                "arbalests", "starshot", "trebuchet", "siegetower", "titanengine"]
# Kael (the default) and the first Epic of each domain, who joins in the tutorial (Tutorial.first_champion)
STARTERS = ["kael", "dorran", "nerys", "fenn", "vesper", "tavian"]
MORE = (
    # champions: all but the ones a game starts with (STARTERS)
    ["art/champions/champ_*"]
    # troops tier 3-5 and the domain elites (stand-in: the tier below, down to tier 2)
    + ["art/troops/troop_%s*" % t for t in TROOPS_LATER] + ["art/troops/elite_*"]
    # every god's second Awakened body, and the Exalted / Ascendant parts
    + ["art/gods/god_ember_kilnwalker*", "art/gods/god_tide_tempest*", "art/gods/god_verdant_huntmother*",
       "art/gods/god_umbra_wraithlord*", "art/gods/god_aurum_radiant*", "art/gods/parts/*"]
    # the Behemoths (late Hollow Tide bosses)
    + ["art/hollow/behemoth_*"]
    # Grand buildings (Sanctum 21+)
    + ["art/city/*/*Grand*"]
    # domain themes (the world theme plays meanwhile) and the god's lines after the first ones
    + ["audio/music/theme_*", "audio/voice/*_*"]
    # the interface's full figures but the starters', the first bodies' and the seeds' (stand-in: the card's picture)
    + ["art/ui/figures/*"]
)
KEEP = [g for c in STARTERS for g in ("art/champions/champ_%s/*" % c, "art/champions/champ_%s_*" % c)] + [
       
        "audio/voice/god_*", "audio/voice/*_greet_soft.*", "audio/voice/*_stage1.*", "audio/voice/*_chapter1.*"] + [
        "art/ui/figures/%s.*" % n for n in ["Kael", "Dorran", "Nerys", "Fenn", "Vesper", "Tavian", "Flameborn", "Leviathan",
                                            "Elderwood", "Reaper", "Sunknight"]] + ["art/ui/figures/seed_*"]
# never exported at all (already excluded from the APK before the split)
NEVER = (
    "addons/*, tests/*, tools/*, docs/*, art/champions/champ_aldric/SM_*, art/champions/champ_benedikt/SM_*, "
    "art/champions/champ_bram/SM_*, art/champions/champ_corin/SM_*, art/champions/champ_dorran/SM_*, "
    "art/champions/champ_edda/SM_*, art/champions/champ_fenn/SM_*, art/champions/champ_hale/SM_*, "
    "art/champions/champ_iria/SM_*, art/champions/champ_kael/SM_*, art/champions/champ_kaya/SM_*, "
    "art/champions/champ_lio/SM_*, art/champions/champ_mira/SM_*, art/champions/champ_morvane/SM_*, "
    "art/champions/champ_nerys/SM_*, art/champions/champ_odrin/SM_*, art/champions/champ_oona/SM_*, "
    "art/champions/champ_pip/SM_*, art/champions/champ_sela/SM_*, art/champions/champ_seraphine/SM_*, "
    "art/champions/champ_silas/SM_*, art/champions/champ_tavian/SM_*, art/champions/champ_toma/SM_*, "
    "art/champions/champ_vesper/SM_*, art/champions/champ_ysra/SM_*, art/gods/god_aurum_radiant/SM_*, "
    "art/gods/god_aurum_sapling/SM_*, art/gods/god_aurum_sunknight/SM_*, art/gods/god_ember_kilnwalker/SM_*, "
    "art/gods/god_tide_sapling/SM_*, art/gods/god_umbra_reaper/SM_*, art/gods/god_umbra_sapling/SM_*, "
    "art/gods/god_umbra_wraithlord/SM_*, art/gods/god_verdant_elderwood/SM_*, "
    "art/gods/god_verdant_huntmother/SM_*, art/gods/god_verdant_sapling/SM_*, art/troops/elite_ashborn/SM_*, "
    "art/troops/elite_rootbreaker/SM_*, art/troops/elite_stormriders_mount/SM_*, "
    "art/troops/elite_stormriders_rider/SM_*, art/troops/elite_sunguard/SM_*, art/troops/elite_veil/SM_*, "
    "art/troops/troop_arbalests/SM_*, art/troops/troop_bowmen/SM_*, art/troops/troop_dreadriders_horse/SM_*, "
    "art/troops/troop_dreadriders_rider/SM_*, art/troops/troop_godguard/SM_*, art/troops/troop_knights_horse/SM_*, "
    "art/troops/troop_knights_rider/SM_*, art/troops/troop_lancers_horse/SM_*, "
    "art/troops/troop_lancers_rider/SM_*, art/troops/troop_longbows/SM_*, art/troops/troop_paragons_horse/SM_*, "
    "art/troops/troop_paragons_rider/SM_*, art/troops/troop_shieldwardens/SM_*, art/troops/troop_spearmen/SM_*, "
    "art/troops/troop_starshot/SM_*, art/troops/troop_templars/SM_*, art/city/renders/*, "
    "art/hollow/hollow_husk/SM_*, art/hollow/hollow_knight/SM_*, art/hollow/hollow_stonegrub/SM_*, "
    "art/hollow/hollow_passguardian/SM_*, art/hollow/behemoth_ashmaw/SM_*, art/hollow/behemoth_bonebell/SM_*, "
    "art/hollow/behemoth_drownedchoir/SM_*, art/hollow/behemoth_gildedtyrant/SM_*, art/hollow/renders/*, "
    "art/hollow/*/blend/*, art/hollow/*/textures/*, art/militia/SM_*, art/slinger/SM_*, art/outrider/SM_*, "
    "art/ram/SM_*, art/ember_sapling/SM_*, art/flameborn/SM_*, art/ember_seed/SM_Ember_Seed*, "
    "art/world/alliance_fortress/*, art/ui/skin/bar_blue.png")
RESOURCE_EXT = (".glb", ".png", ".jpg", ".webp", ".ogg", ".wav", ".mp3", ".tscn", ".tres", ".res")


def in_pack(path: str) -> bool:
    p = path.replace("res://", "")
    if any(fnmatch.fnmatch(p, g.strip()) for g in NEVER.split(",")):   # not shipped at all
        return False
    if any(fnmatch.fnmatch(p, g) for g in KEEP):
        return False
    return any(fnmatch.fnmatch(p, g) for g in MORE)


def pack_files():
    out = []
    for top in ("art", "audio"):
        for d, dirs, files in os.walk(os.path.join(ROOT, top)):
            dirs[:] = sorted(x for x in dirs if x not in ("renders", "blend", "textures"))
            rel = os.path.relpath(d, ROOT).replace(os.sep, "/")
            for f in sorted(files):
                if f.endswith(RESOURCE_EXT) and os.path.exists(os.path.join(d, f + ".import")) or f.endswith((".tscn", ".tres")):
                    p = rel + "/" + f
                    if in_pack(p):
                        out.append(p)
    return out


def write_presets(whole=False):
    path = os.path.join(ROOT, "export_presets.cfg")
    text = open(path).read()
    files = pack_files()
    # APK: the art of the pack is excluded by its own names (one entry a file, exact)
    excl = NEVER if whole else NEVER + ", " + ", ".join(files)
    text = re.sub(r'(\[preset\.0\][^\[]*?exclude_filter=)"[^"]*"', lambda m: m.group(1) + '"%s"' % excl, text, count=1)
    # the pack preset: preset.0 copied, selected resources only (their dependencies come with them)
    text = re.split(r"\n\[preset\.1\]", text)[0].rstrip() + "\n"
    p0 = re.search(r"\[preset\.0\]\n(.*?)\n\[preset\.0\.options\]\n(.*)", text, re.S)
    head, opts = p0.group(1), p0.group(2)
    head = re.sub(r'name="[^"]*"', 'name="Android pack"', head, count=1)
    head = re.sub(r'runnable=\w+', 'runnable=false', head, count=1)
    head = re.sub(r'export_filter="[^"]*"', 'export_filter="resources"', head, count=1)
    head = re.sub(r'include_filter="[^"]*"', 'include_filter=""', head, count=1)
    head = re.sub(r'exclude_filter="[^"]*"', 'exclude_filter=""', head, count=1)
    head = re.sub(r'export_path="[^"]*"', 'export_path="build/godseed_more.zip"', head, count=1)
    head = re.sub(r'(export_filter="resources")', r'\1\nexport_files=PackedStringArray(%s)'
                  % ", ".join('"res://%s"' % f for f in files), head, count=1)
    text += "\n[preset.1]\n\n" + head.strip() + "\n\n[preset.1.options]\n\n" + opts.strip() + "\n"
    # Google Play: an app bundle with the whole game in Godot's install-time asset pack (nothing to fetch later)
    head = p0.group(1)
    for key, value in (("name", '"Android release"'), ("runnable", "false"), ("include_filter", '"lang/*.po"'),
                       ("exclude_filter", '"%s"' % NEVER), ("export_path", '"build/godseed.aab"')):
        head = re.sub(r'(?m)^%s=.*$' % key, lambda m: "%s=%s" % (key, value), head, count=1)
    for key, value in (("gradle_build/export_format", "1"),          # AAB
                       ("gradle_build/compress_native_libraries", "false"),   # Google Play packs the download itself
                       ("version/name", '"1.0"')):
        opts, n = re.subn(r'(?m)^%s=.*$' % key, lambda m: "%s=%s" % (key, value), opts, count=1)
        assert n == 1, key
    text += "\n[preset.2]\n\n" + head.strip() + "\n\n[preset.2.options]\n\n" + opts.strip() + "\n"
    open(path, "w").write(text)
    print("export_presets.cfg: %d files in the extra pack%s" % (len(files), ", all of them in the APK as well" if whole else ""))


def estimate(apk):
    z = zipfile.ZipFile(apk)
    files = [(re.sub(r"^assets/", "", i.filename), i) for i in z.infolist()]
    source = {}
    for name, i in files:
        if name.endswith(".import"):
            for m in re.findall(r'"res://(\.godot/imported/[^"]+)"', z.read(i).decode("utf8", "replace")):
                source[m] = name[:-7]
    app = more = 0
    groups = {}
    for name, i in files:
        src = source.get(name, name[:-7] if name.endswith(".import") else name)
        if in_pack(src):
            more += i.compress_size
            g = "/".join(src.split("/")[:2])
            groups[g] = groups.get(g, 0) + i.compress_size
        else:
            app += i.compress_size
    total = os.path.getsize(apk)
    print("APK now %.1f MB: the app would keep %.1f MB, the extra pack %.1f MB" % (total / 1e6, (total - more) / 1e6, more / 1e6))
    for g, s in sorted(groups.items(), key=lambda x: -x[1]):
        print("  %6.1f  %s" % (s / 1e6, g))


def check():
    gd = open(os.path.join(ROOT, "scripts/game/packs.gd")).read()
    want = set(MORE)
    keep = set(KEEP)
    got = set(re.findall(r'"([^"]+)"', re.search(r"PACK_GLOBS := \[(.*?)\]", gd, re.S).group(1)))
    gotk = set(re.findall(r'"([^"]+)"', re.search(r"KEEP_GLOBS := \[(.*?)\]", gd, re.S).group(1)))
    ok = want == got and keep == gotk
    print("packs.gd globs match" if ok else "packs.gd differs: %s / %s" % (want ^ got, keep ^ gotk))
    return ok


if __name__ == "__main__":
    if "--estimate" in sys.argv:
        estimate(sys.argv[sys.argv.index("--estimate") + 1])
    elif "--list" in sys.argv:
        print("\n".join(pack_files()))
    elif "--check" in sys.argv:
        sys.exit(0 if check() else 1)
    else:
        write_presets("--whole" in sys.argv)
        sys.exit(0 if check() else 1)
