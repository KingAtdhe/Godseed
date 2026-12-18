extends SceneTree
## The translations (not shipped): placeholders, plurals, kept texts, the letters of both fonts, the language choice.
## godot --headless --path . -s tests/probes/lang_probe.gd     (the files themselves: python3 tools/text/lang.py --check)
var bad := 0
var n := 0


func _check(ok: bool, what: String) -> void:
	n += 1
	if not ok:
		bad += 1
	print(("ok    " if ok else "FAIL  ") + what)


func _is(got: String, want: String) -> void:
	_check(got == want, "%s%s" % [got.c_escape().left(150), "" if got == want else "   (wanted: %s)" % want])


func _initialize() -> void:
	var g := root.get_node_or_null("Game")
	print("phone language ", OS.get_locale(), " -> ", Lang.of_phone())
	Lang.use("en")
	_is(Lang.t("World map"), "World map")
	_is(Lang.f("%s reached level %d.", ["Farm", 5]), "Farm reached level 5.")
	_is(Lang.f("%d [Sigil|Sigils]", 1), "1 Sigil")
	_is(Lang.f("%d [Sigil|Sigils]", 12), "12 Sigils")
	_is(Lang.f("%d x %s [1$speed-up|speed-ups]", [1, "8 hours"]), "1 x 8 hours speed-up")
	_is(Lang.count(1, "Stonegrubs") + ", " + Lang.count(3, "Stonegrubs"), "1 Stonegrub, 3 Stonegrubs")
	_is(Lang.f("attack %+d%%", 12), "attack +12%")
	_is(Lang.f("%.1f%% health back a second", 1.5), "1.5% health back a second")
	_is(Lang.f("{defend} points for {x} 10% of it", {"defend": 40, "x": "ore"}), "40 points for ore 10% of it")
	_is(Lang.f("lasts %s, recharges %s", ["5:00", "1h 02m"]), "lasts 5:00, recharges 1h 02m")
	_is(Lang.f("recharges %2$s", ["5:00", "1h 02m"]), "recharges 1h 02m")
	_is(UiKit.short(90100), "90.1k")
	# a kept text is put into words when it is read
	var kept := Lang.k("Defence report: %s", "Lord Hrafn") + "\n" + Lang.k("Land lost")
	var nested := Lang.k("%s  -  taken by: %s", [Lang.k("A shrine"), "The Thornbound"])
	_is(Lang.show(kept), "Defence report: Lord Hrafn\nLand lost")
	_is(Lang.show(nested), "A shrine  -  taken by: The Thornbound")
	_is(Lang.show("An old letter: %s [a|b]"), "An old letter: %s [a|b]")
	var told: PackedStringArray = ["en"]
	Lang.use("de")
	_is(Lang.t("World map"), "Weltkarte")
	_is(Lang.f("%s reached level %d.", ["Farm", 5]), "Bauernhof hat Stufe 5 erreicht.")
	_is(Lang.f("%d %s", [300, "grain"]), "300 Getreide")
	_is(Lang.en(Lang.f("%s reached level %d.", ["Farm", 5])), "Farm reached level 5.")
	_is(Lang.en(Lang.t("World map")), "World map")
	_is(UiKit.short(90100), "90,1k")
	_is(Lang.show(kept), "Verteidigungsbericht: Fürst Hrafn\nLand verloren")
	_is(Lang.show(nested), "Ein Schrein  -  genommen von: Die Dornengebundenen")
	_is(Divine.power_text("stormroad"), "Deine Märsche ziehen 2-mal so schnell.")
	_is(Events.text("festival"), "1 Punkt für je 10 Glaube, die du heute verdienst.")
	var b := Button.new()
	b.text = "Attack"
	root.add_child(b)
	_is(b.atr(b.text), "Angriff")
	Lang.use("fr")
	_is(b.atr(b.text), "Attaque")
	_is(Lang.f("%d [troop|troops] in training, all done in %s.", [0, "5:00"]).left(8), "0 troupe")
	_is(Lang.f("%s: %s", ["Farm", "Walls"]), "Ferme : Remparts")
	# Polish: three plural forms (1, 2-4 but not 12-14, the rest)
	Lang.use("pl")
	var sig := []
	for n in [1, 3, 5, 12, 22, 25]:
		sig.append(Lang.f("%d [Sigil|Sigils]", [n]))
	_is(", ".join(sig), "1 Pieczęć, 3 Pieczęcie, 5 Pieczęci, 12 Pieczęci, 22 Pieczęcie, 25 Pieczęci")
	_is(Lang.f("%d [Relic|Relics]", [3]) + ", " + Lang.f("%d [Relic|Relics]", [14]), "3 Relikwie, 14 Relikwii")
	_is(Lang.f("%d %s a minute, holds %d", [40, "grain", 900]), "zboże: 40 na minutę, mieści 900")
	_is(Lang.en(Lang.f("%d [Relic|Relics]", [2])), "2 Relics")
	# every letter of every language in both fonts (the title font falls back to the other)
	var title := UiKit.display_font()
	for c in Lang.NAMES:
		if c == "en":
			continue
		var tr: Translation = load("res://lang/%s.po" % c)
		var keys := tr.get_message_list()
		var no := {}
		var no_title := {}
		for key in keys:
			for ch in String(tr.get_message(key)):
				var u := ch.unicode_at(0)
				if u < 32 or String(key).contains(ch):   # (the arrow and the warning sign are in the English too)
					continue
				if not ThemeDB.fallback_font.has_char(u):
					no[ch] = true
				if not title.has_char(u):
					no_title[ch] = true
		_check(keys.size() > 1300 and no.is_empty(), "%s: %d texts, letters missing in the body font: %s, in Cinzel: %s" % [c, keys.size(), no.keys(), no_title.keys()])
		Lang.use(c)
		_check(Lang.t("Settings") != "Settings" and TranslationServer.get_locale() == c, "%s: %s, %s" % [c, Lang.t("Settings"), Lang.f("%s stage  ·  Day %d", ["Seed", 3])])
		told.append(c)
	_check(told.size() == Lang.NAMES.size(), "languages: " + ", ".join(told))
	# the choice is kept
	var before := GameSettings.language
	GameSettings.language = "es"
	GameSettings.save()
	GameSettings.language = ""
	GameSettings.load_and_apply(null)
	_check(GameSettings.language == "es" and (Lang.code == "es" or OS.has_environment("GODSEED_LANG")), "the choice is kept in the settings: " + Lang.code)
	GameSettings.language = before
	GameSettings.save()
	Lang.use("en")
	_is(Lang.t("World map") + " " + b.atr(b.text), "World map Attack")
	# a letter in a save, read in another language
	if g != null:
		g._reset()
		g._lost("pass1_0", "The Hollow Tide")
		var m: Dictionary = g.mail[0]
		m["text"] = str_to_var(var_to_str(m["text"]))
		_is(Lang.show(m["title"]), "Land lost")
		Lang.use("it")
		_is(Lang.show(m["text"]).get_slice("\n", 1), "Un Passo esterno  -  preso da: La Marea dei Vuoti")
	print("LANG %s  %d checks, %d failed" % ["PASS" if bad == 0 else "FAIL", n, bad])
	quit()
