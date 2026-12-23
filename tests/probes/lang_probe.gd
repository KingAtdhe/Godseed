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
	_is(Lang.f("%d [speed-up|speed-ups] (%s)", [1, "8 hours"]), "1 speed-up (8 hours)")
	_is(Lang.count(1, "Stonegrubs") + ", " + Lang.count(3, "Stonegrubs"), "1 Stonegrub, 3 Stonegrubs")
	_is(Lang.count(1, "Slinger") + ", " + Lang.count(20, "Slinger"), "1 Slinger, 20 Slingers")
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
	_is(Lang.count(1, "Ram") + ", " + Lang.count(3, "Ram"), "1 Rammbock, 3 Rammböcke")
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
	_is(Lang.f("%s: %s", ["Farm", "Walls"]), "Ferme : Remparts")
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
		_is(Lang.show(m["text"]).get_slice("\n", 1), "Un Passo esterno  -  in mano a: La Marea dei Vuoti")
	_names()
	Lang.use("en")
	print("LANG %s  %d checks, %d failed" % ["PASS" if bad == 0 else "FAIL", n, bad])
	quit()


## Names in sentences: forms (%s:dat), joined prepositions and genders, in each language; English as it was.
func _names() -> void:
	var back := "Back from %s\n%s"
	var want := {
		"en": ["Besieged by The Iron Covenant", "Caravan of The Thornbound", "Back from Hollow lair Lv 2\n1:00", "Attack on Gate of the Godwell\n1:00", "Ashmaw, wandering"],
		"de": ["Belagert vom Eisernen Pakt", "Karawane der Dornengebundenen", "Zurück vom Bau der Hohlen St. 2\n1:00", "Angriff auf das Tor des Götterquells\n1:00", "Aschenschlund, wandernd"],
		"pl": ["Oblegane przez Żelazne Przymierze", "Karawana Związanych Cierniem", "Powrót z Legowiska Wydrążonych, poz. 2\n1:00", "Atak na Bramę Boskiego Źródła\n1:00", "Popielna Paszcza, wędrująca"],
		"fr": ["Assiégé par le Pacte de fer", "Caravane des Liés d'épines", "Retour du Repaire des Creux niv. 2\n1:00", "Attaque contre la Porte du Puits des Dieux\n1:00", "Gueule-de-cendre, errante"],
		"es": ["Asediado por el Pacto de Hierro", "Caravana de los Atados de Espinas", "Vuelta de la Guarida de Huecos nv. 2\n1:00", "Ataque a la Puerta del Pozo de los Dioses\n1:00", "Faucenizas, errante"],
		"it": ["Assediato dal Patto di Ferro", "Carovana dei Legati di Spine", "Ritorno dalla Tana dei Vuoti liv. 2\n1:00", "Attacco alla Porta del Pozzo degli Dei\n1:00", "Fauci di cenere, errante"],
		"pt_BR": ["Sitiado pelo Pacto de Ferro", "Caravana dos Atados por Espinhos", "Volta do Covil dos Vazios nv. 2\n1:00", "Ataque ao Portão do Poço dos Deuses\n1:00", "Goela de Cinza, vagando"]}
	for c in want:
		Lang.use(c)
		var w: Array = want[c]
		_is(Lang.f("Besieged by %s", "The Iron Covenant"), w[0])
		_is(Lang.f("Caravan of %s", "The Thornbound"), w[1])
		_is(Lang.f(back, [Lang.f("Hollow lair Lv %d", 2), "1:00"]), w[2])
		_is(Lang.f("Attack on %s\n%s", [Lang.t("Gate of the Godwell"), "1:00"]), w[3])
		_is(Lang.f("%s, wandering", "Ashmaw"), w[4])
	Lang.use("de")
	_is(Lang.f("Zurück %s", "x") + "|" + Lang.f(back, [Lang.f("%s Lv %d", ["Grain field", 3]), "2:00"]), "Zurück x|Zurück vom Getreidefeld St. 3\n2:00")
	_is(Lang.show(Lang.k("Siege: %s besieges one of your places. %d h left to break it.", ["The Thornbound", 4])), "Belagerung: Die Dornengebundenen belagern einen deiner Orte. Noch 4 h, um sie zu brechen.")
	_is(Lang.f("Fighting at %s", "The Heart"), "Kampf beim Herzen")
	Lang.use("fr")
	_is(Lang.f("Fighting at %s", "The Heart"), "Combat au Cœur")
	_is(Lang.f("Back from %s\n%s", ["Lady Vesna", "1:00"]), "Retour de la dame Vesna\n1:00")
	Lang.use("it")
	_is(Lang.f("Back from %s\n%s", [Lang.f("Ruins Lv %d", 3), "1:00"]), "Ritorno dalle Rovine liv. 3\n1:00")
	_is(Lang.f("Scouts in %s report the Hollow moving in their thousands. For %d hours the lairs there fight %d levels stronger and pay half as much loot again.", ["the Snowfields", 6, 2]).left(30), "Gli esploratori dei Campi di n")
	Lang.use("pt_BR")
	_is(Lang.f("Attack on %s\n%s", [Lang.f("%s Lv %d", ["Timber forest", 2]), "1:00"]), "Ataque à Floresta nv. 2\n1:00")
	Lang.use("pl")
	var car := Lang.show(Lang.k("A caravan of %s rests at a field for %d hours, heavy with goods. Its guards are few. Raid it.", ["The Iron Covenant", 6]))
	_is(car.get_slice(",", 0), "Karawana Żelaznego Przymierza odpoczywa przy polu przez 6 godzin")
	for st in Tutorial.LINES:   # every hint of the first minutes speaks the language
		_check(Lang.t(Tutorial.line(st)) != String(Tutorial.LINES[st]) and not Lang.t(Tutorial.line(st)).contains("Militia"), "tutorial step %s in Polish: %s" % [st, Tutorial.line(st)])
	# (23 Dec 2026) a truce's price was English in the letter; a price in Polish is "300 drewna", not "300 drewno"
	_is(Lang.show(Lang.k("Their price: %s", ["x"])) + Lang.show(load("res://scripts/game/saga.gd")._cost_k({"timber": 300, "stone": 12000})), "Their price: x300 drewna, 12\u00A0000 kamienia")
	_is(Lang.f("“I heard something in the dark about %s, Keeper. It costs Faith to repeat. Secrets are not free between friends. Especially between friends.”", "The Thornbound").get_slice(",", 1), " co dotyczy Związanych Cierniem")
	_is(Lang.f("Tap a rival lord's city on the world map and attack. A beaten lord rebuilds for {h} hours, so the next one is another.", {"h": 3}).get_slice("przez ", 1).get_slice(",", 0), "3 godziny")
	_is(Lang.f("%s, wandering", "the Drowned Choir") + " / " + Lang.f("Attack on %s\n%s", ["Lady Vesna", "1"]), "Zatopiony Chór, wędrujący / Atak na Panią Vesnę\n1")
	_is(Lang.gender("The Thornbound") + Lang.gender("Hollow lair Lv %d") + Lang.gender("nothing"), "p")
