class_name Lang
extends RefCounted
## The game in other languages. English text is the key: lang/<code>.po holds the translations.
##
## Rules for player-facing text:
## - A whole text goes to a Label or Button as plain English; the control translates it by itself, and follows a change
##   of language. Code can go on comparing `button.text` with English.
## - Anything with a number or a name in it: Lang.f("%s reached level %d.", [name, 5]). Text arguments are translated
##   too when they are known (building names, resources). A translation may move them: "%2$d ... %1$s".
## - Plurals stand in the text: "%d [march|marches]" follows the number before it (or the first one after it);
##   "[2$march|marches]" follows argument 2. Languages with three forms write three.
## - Never glue pieces of a sentence together with +. Whole sentences can be: Lang.t("One.") + " " + Lang.t("Two.").
## - Text that is kept in the save: Lang.k(...) instead of Lang.f, and Lang.show() where it is read.
## - Names in sentences (translations only; English stays plain %s): "von %s:dat" asks for a grammatical form of the
##   name ("dem Eisernen Pakt"), kept in lang/<code>.po as msgctxt "dat" of that name; a name without that form stays as
##   it is (an article at its start in small letters). A preposition and an article that the language joins are joined
##   ("de le" -> "du", "von dem" -> "vom", "di il" -> "del"). "[1$m:wędrujący|f:wędrująca|n:wędrujące]" follows the
##   gender of argument 1 (msgctxt "gender": m, f, n or p). docs/GODOT.md "Names in sentences".
## tools/text/lang.py collects the texts and checks the translations; docs/GODOT.md "Languages".

const NAMES := {"en": "English", "de": "Deutsch", "fr": "Français", "es": "Español", "it": "Italiano", "pt_BR": "Português", "pl": "Polski"}
## The forms a translation may ask a name for: cases, and "art" (with its article, in small letters).
const FORMS := ["nom", "gen", "dat", "acc", "ins", "loc", "art"]
## Articles a name may start with, put in small letters when the name stands in a sentence with a form.
const ARTICLES := {"de": ["Der", "Die", "Das"], "fr": ["Le", "La", "Les", "L'"], "es": ["El", "La", "Los", "Las"],
		"it": ["Il", "Lo", "La", "L'", "I", "Gli", "Le"], "pt_BR": ["O", "A", "Os", "As"]}
## A preposition and an article that the language writes as one word.
const JOIN := {"de": {"von dem": "vom", "zu dem": "zum", "zu der": "zur", "in dem": "im", "an dem": "am", "bei dem": "beim",
		"in das": "ins", "an das": "ans"},
	"fr": {"de le": "du", "de les": "des", "à le": "au", "à les": "aux"},
	"es": {"de el": "del", "a el": "al"},
	"pt_BR": {"de o": "do", "de a": "da", "de os": "dos", "de as": "das", "em o": "no", "em a": "na", "em os": "nos",
		"em as": "nas", "a o": "ao", "a a": "à", "a os": "aos", "a as": "às", "por o": "pelo", "por a": "pela",
		"por os": "pelos", "por as": "pelas"}}
const PSEUDO := "eo"                 # tests only: every known text 40% longer, between ‹ ›
const OPEN := "\uE000"               # around a text kept as key and values (k)
const CLOSE := "\uE001"
## "1 Stonegrubs": names that stand in the plural in the tables.
const ONE := {"Husks": "Husk", "Stonegrubs": "Stonegrub", "Rotwings": "Rotwing", "Hollow Knights": "Hollow Knight",
		"Dreamweavers": "Dreamweaver", "Spearmen": "Spearman", "Shieldwardens": "Shieldwarden", "Templars": "Templar",
		"Lancers": "Lancer", "Knights": "Knight", "Dread Riders": "Dread Rider", "Paragons": "Paragon", "Bowmen": "Bowman",
		"Longbows": "Longbow", "Arbalests": "Arbalest", "Starshot Archers": "Starshot Archer", "Catapults": "Catapult",
		"Trebuchets": "Trebuchet", "Siege Towers": "Siege Tower", "Titan Engines": "Titan Engine",
		"Ashborn Berserkers": "Ashborn Berserker", "Stormriders": "Stormrider", "Rootbreaker Treants": "Rootbreaker Treant",
		"Veil Archers": "Veil Archer"}
## "20 Slinger": names that stand in the singular (Militia and Godguard are the same for one and many).
const MANY := {"Slinger": "Slingers", "Outrider": "Outriders", "Ram": "Rams", "Ember Sapling": "Ember Saplings",
		"Sunguard Phalanx": "Sunguard Phalanxes"}

static var code := "en"
static var _loaded: Translation
static var _tokens := {}             # text -> its parts
static var _rev := {}                # shown text -> [English, args]
static var _rx: RegEx


## The language of the phone, as one we have.
static func of_phone() -> String:
	var loc := OS.get_locale()
	for c in NAMES:
		if loc == c or loc.get_slice("_", 0) == String(c).get_slice("_", 0):
			return c
	return "en"


## Switches the language: "" follows the phone.
static func use(want: String) -> void:
	var c := want if NAMES.has(want) or want == PSEUDO else of_phone()
	if c == code and (_loaded != null or c == "en"):
		return
	if _loaded != null:
		TranslationServer.remove_translation(_loaded)
		_loaded = null
	_rev.clear()
	code = c
	if c == PSEUDO:
		_loaded = _pseudo()
	elif c != "en":
		_loaded = load("res://lang/%s.po" % c)
	if _loaded != null:
		TranslationServer.add_translation(_loaded)
	TranslationServer.set_locale(c)


## A whole text in the player's language.
static func t(s: String) -> String:
	if s.contains(OPEN):
		return show(s)
	if code == "en" or s == "":
		return s
	var r := String(TranslationServer.translate(s))
	if r != s:
		_remember(r, s, null)
	return r


## A text with values: an Array for %s and %d, a Dictionary for {name}, or one value.
static func f(s: String, args: Variant = []) -> String:
	var a: Variant = args if args is Array or args is Dictionary else [args]
	var r := _fill(s if code == "en" else String(TranslationServer.translate(s)), a, false)
	if code != "en":
		_remember(r, s, a)
	return r


## "3 Stonegrubs", "1 Stonegrub"; "20 Slingers", "1 Slinger".
static func count(n: int, name: String) -> String:
	return f("%d %s", [n, ONE.get(name, name) if n == 1 else MANY.get(name, name)])


## "grain" -> "Grain", in the player's language.
static func cap(s: String) -> String:
	var r := t(s)
	return r.left(1).to_upper() + r.substr(1)


## A text to keep in the save: it is put into words by show(), in the language of that moment.
static func k(s: String, args: Variant = []) -> String:
	return OPEN + var_to_str([s, args if args is Array or args is Dictionary else [args]]) + CLOSE


static func show(s: String) -> String:
	if not s.contains(OPEN):
		return s
	var out := ""
	var at := 0
	while true:
		var a := s.find(OPEN, at)
		if a < 0:
			return out + s.substr(at)
		out += s.substr(at, a - at)
		var depth := 1
		var b := a + 1
		while b < s.length() and depth > 0:
			depth += 1 if s[b] == OPEN else (-1 if s[b] == CLOSE else 0)
			b += 1
		var v: Variant = str_to_var(s.substr(a + 1, b - a - 2))
		if v is Array and v.size() == 2:
			out += f(v[0], v[1]) if not (v[1] is Array and v[1].is_empty()) else t(v[0])
		at = b
	return out


## A number written by the code ("1.5") with the language's decimal sign.
static func num(s: String) -> String:
	return s if code in ["en", PSEUDO] else s.replace(".", ",")


## A whole number as the language groups it, from 10,000 up (four figures stay as they are, like the top bar's
## "8450"): "220,000", "220.000" in German, Spanish, Italian and Portuguese, "220 000" (no-break space) in French and Polish.
static func group(n: int, english := false) -> String:
	var s := str(absi(n))
	if absi(n) < 10000:
		return str(n)
	var sep := "," if english or code in ["en", PSEUDO] else (char(0xA0) if code in ["fr", "pl"] else ".")
	var out := ""
	while s.length() > 3:
		out = sep + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## The English of a text made by t() or f(); other texts as they are. For icons, the tutorial pointer and probes.
static func en(s: String) -> String:
	if not _rev.has(s):
		return s
	var e: Array = _rev[s]
	if e[1] == null:
		return e[0]
	return _fill(e[0], e[1], true)


static func _remember(shown: String, s: String, a: Variant) -> void:
	if _rev.size() > 3000:
		_rev.clear()
	_rev[shown] = [s, a]


## The text cut into parts: String as it is, or [kind, which argument, format / forms].
static func _parse(s: String) -> Array:
	if _tokens.has(s):
		return _tokens[s]
	if _rx == null:
		_rx = RegEx.create_from_string("%%|%(?:(\\d+)\\$)?([-+0-9.]*)([dsf])(?::(" + "|".join(FORMS) + "))?|\\{(\\w+)(?::(" + "|".join(FORMS) + "))?\\}|\\[(?:(\\w+)\\$)?([^\\[\\]|]*(?:\\|[^\\[\\]|]*)+)\\]")
	var out: Array = []
	var at := 0
	var next := 0
	for m in _rx.search_all(s):
		if m.get_start() > at:
			out.append(s.substr(at, m.get_start() - at))
		at = m.get_end()
		var whole := m.get_string()
		if whole == "%%":
			out.append(["%", 0, ""])
		elif whole[0] == "%":
			var i := next
			if m.get_string(1) != "":
				i = int(m.get_string(1)) - 1
			else:
				next += 1
			if m.get_string(3) != "s" and m.get_string(4) != "":   # a form only follows %s
				out.append([m.get_string(3), i, "%" + m.get_string(2) + m.get_string(3), whole.get_slice(":", 0), ""])
				out.append(":" + m.get_string(4))
			else:
				out.append([m.get_string(3), i, "%" + m.get_string(2) + m.get_string(3), whole, m.get_string(4)])
		elif whole[0] == "{":
			out.append(["{", m.get_string(5), whole, m.get_string(6)])
		else:
			var opts := m.get_string(8).split("|")
			var genders := {}
			for o in opts:
				if o.length() > 1 and o[1] == ":" and o[0] in ["m", "f", "n", "p"]:
					genders[o[0]] = o.substr(2)
			if genders.size() == opts.size() and m.get_string(7) != "":
				out.append(["g", m.get_string(7), genders, opts[0].substr(2)])
			else:
				out.append(["|", m.get_string(7), opts])
	if at < s.length():
		out.append(s.substr(at))
	_tokens[s] = out
	return out


static func _fill(s: String, a: Variant, english: bool) -> String:
	var parts := _parse(s)
	var named: bool = a is Dictionary
	var out := PackedStringArray()
	var last: Variant = null
	for p in parts:
		if p is String:
			out.append(p)
			continue
		match p[0]:
			"%":
				out.append("%%" if named else "%")
			"{":
				if named and a.has(p[1]):
					last = a[p[1]]
					out.append(_word(last, english) if english or p[3] == "" else _formed(out, last, p[3]))
				else:
					out.append(p[2])
			"g":
				var who: Variant = a.get(p[1]) if named else (a[int(p[1]) - 1] if p[1].is_valid_int() and int(p[1]) - 1 < a.size() else null)
				out.append(p[2].get(gender(who), p[3]))
			"|":
				var n: Variant = last
				if p[1] != "":
					n = a.get(p[1]) if named else a[int(p[1]) - 1]
				elif n == null:   # the number comes after the word
					n = _first_number(parts, parts.find(p), a, named)
				out.append(p[2][mini(_form(n, english), p[2].size() - 1)])
			_:
				if named or p[1] >= a.size():
					out.append(p[3])
					continue
				var v: Variant = a[p[1]]
				if p[0] == "s" and p[2] == "%s":
					out.append(_word(v, english) if english or p[4] == "" else _formed(out, v, p[4]))
					if not (v is String) or (v as String).is_valid_int():
						last = v
				else:
					var w: String = group(int(v), english) if p[0] == "d" and p[2] == "%d" and (v is int or v is float) else p[2] % v
					out.append(w if english or p[0] != "f" else num(w))
					last = v
	return "".join(out)


static func _word(v: Variant, english: bool) -> String:
	if v is String or v is StringName:
		return en(v) if english else t(v)
	if v is int:
		return group(v, english)
	return str(v) if english or not v is float else num(str(v))


## The gender of a name in the language in use ("m", "f", "n", "p"; "" when the file does not say).
static func gender(v: Variant) -> String:
	if code == "en" or not (v is String or v is StringName):
		return ""
	var e := String(v)
	if _rev.has(e):
		e = _rev[e][0]
	var r := String(TranslationServer.translate(e, "gender"))
	return "" if r == e else r


## A name in a form the sentence asks for ("dat"): its own form from the file, else the name with a starting article
## in small letters; then joined with a preposition before it where the language does ("von dem" -> "vom").
static func _formed(out: PackedStringArray, v: Variant, form: String) -> String:
	if not (v is String or v is StringName):
		return _word(v, false)
	var key := String(v)
	var args: Variant = null
	if _rev.has(key):
		args = _rev[key][1]
		key = _rev[key][0]
	var w := String(TranslationServer.translate(key, form))
	if w == key:
		w = t(key) if args == null else String(v)
		for art in ARTICLES.get(code, []):
			if w.begins_with(art + ("" if art.ends_with("'") else " ")):
				w = art.to_lower() + w.substr(art.length())
				break
	elif args != null:
		w = _fill(w, args, false)
	if out.is_empty():
		return w
	var prev := out[out.size() - 1]
	var at := prev.rstrip(" ").rfind(" ") + 1
	if not prev.ends_with(" ") or prev.length() < 2:
		return w
	var prep := prev.substr(at, prev.length() - 1 - at)
	var cut := w.find("'") + 1 if w.find("'") >= 0 and (w.find(" ") < 0 or w.find("'") < w.find(" ")) else w.find(" ")
	var art2 := w.substr(0, cut).strip_edges() if cut > 0 else ""
	var joined := _join(prep.to_lower(), art2.to_lower())
	if joined != "":
		if prep.left(1) != prep.left(1).to_lower():
			joined = joined.left(1).to_upper() + joined.substr(1)
		out[out.size() - 1] = prev.substr(0, at)
		return joined + ("" if joined.ends_with("'") else " ") + w.substr(cut).strip_edges(true, false)
	if code == "fr" and prep.to_lower() in ["de", "que"] and w.left(1).to_lower() in ["a", "e", "i", "o", "u", "y", "é", "è", "ê", "à", "â", "î", "ô", "û", "œ"]:
		out[out.size() - 1] = prev.substr(0, at)
		return prep.left(prep.length() - 1) + "'" + w
	return w


static func _join(prep: String, art: String) -> String:
	if art == "":
		return ""
	if code == "it" and prep in ["di", "a", "da", "in", "su"]:
		var stem: String = {"di": "de", "a": "a", "da": "da", "in": "ne", "su": "su"}[prep]
		var tail: Variant = {"il": "l", "lo": "llo", "la": "lla", "l'": "ll'", "i": "i", "gli": "gli", "le": "lle"}.get(art)
		return "" if tail == null else stem + tail
	return JOIN.get(code, {}).get(prep + " " + art, "")


static func _first_number(parts: Array, from: int, a: Variant, named: bool) -> Variant:
	for i in range(from, parts.size()):
		var p: Variant = parts[i]
		if p is Array and p[0] in ["d", "f", "{"]:
			return a.get(p[1]) if named else a[p[1]]
	return 2


## Which plural form a number takes: 0 = one, 1 = more; Slavic languages: 0 = one, 1 = a few, 2 = many.
static func _form(n: Variant, english: bool) -> int:
	var v := float(str(n)) if str(n).is_valid_float() else 2.0
	var c := "en" if english else code
	if c in ["fr", "pt_BR"]:
		return 0 if absf(v) < 2.0 else 1
	if c == "pl":
		var i := int(v)
		return 0 if i == 1 else (1 if i % 10 in [2, 3, 4] and not i % 100 in [12, 13, 14] else 2)
	return 0 if v == 1.0 else 1


## Every text we have, 40% longer and marked: shows what does not fit and what has no translation.
static func _pseudo() -> Translation:
	var tr := Translation.new()
	tr.locale = PSEUDO
	var de: Translation = load("res://lang/de.po")
	for key in de.get_message_list():
		if key != "":
			tr.add_message(key, "‹%s%s›" % [key, " ~~~~".repeat(ceili(String(key).length() * 0.4 / 5.0)) if key.length() > 4 else "~~"])
	return tr
