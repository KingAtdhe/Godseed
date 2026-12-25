class_name OnlineWords
extends RefCounted
## What the online world's codes, marches and reports are called in the game's words (English here; Lang makes them the player's).
## The server's own English (`err.msg`) is for logs and never shown.

## Every error code of PROTOCOL.md section 9, and those of the phone itself. online_probe.gd fails when one is missing.
const REFUSED := {
	"bad_request": "The world did not understand that.",
	"unknown_command": "This world does not know that order. Is the app up to date?",
	"need_key": "The world did not understand that.",
	"key_reused": "The world did not understand that.",
	"rate_limited": "Slow down a little, Keeper.",
	"unavailable": "The world cannot save at the moment. Try again soon.",
	"internal": "Something went wrong in the world. Try again.",
	"sign_in": "This world does not know the account on this phone.",
	"token_expired": "Signing in again.",
	"version": "The app is too old for this world.",
	"banned": "This account is locked.",
	"no_player": "You have no city yet.",
	"have_player": "You have a city already.",
	"not_found": "It is not there any more.",
	"bad_name": "That name is not allowed.",
	"name_taken": "Somebody has this name, or one that looks like it.",
	"not_enough": "Not enough resources",
	"locked": "This is not open yet.",
	"max_level": "Highest level",
	"busy": "Everybody is at work already.",
	"full": "There is no room left.",
	"no_troops": "These troops are not at home.",
	"too_many": "That is more than a march can hold.",
	"no_slot": "All your marches are out.",
	"no_path": "There is no open way there. A Pass is closed.",
	"shielded": "That city is under a newcomer's shield.",
	"stage_gap": "That city's god is too far below yours.",
	"is_ally": "That is an ally.",
	"not_ally": "Only for allies.",
	"own_city": "That is your own city.",
	"empty": "Nothing is there until it comes back.",
	"wrong_state": "That is not possible at the moment.",
	"bad_spot": "A city cannot stand there.",
	"no_right": "Your rank in the alliance is too low.",
	"wait": "Too soon. Try again in a while.",
	"muted": "You may not write at the moment.",
	"world_full": "No ground is left for a city in this world.",
	# the phone's own
	"offline": "No connection. Your order was not sent.",
	"no_answer": "The world does not answer.",
	"no_room": "This phone could not save the account. Is its storage full?",
	"deleted": "The account is deleted.",
	"restart": "The world is starting again.",
}
## The same code means something else for some commands.
const REFUSED_BY := {
	"train": {"locked": "This troop is not open yet.", "full": "The training yards hold ten orders at most."},
	"research": {"busy": "The Academy is at work already.", "locked": "This research is not open yet."},
	"build": {"busy": "All builders busy"},
	"march": {"wrong_state": "Your god is not at home.", "locked": "Your god leads marches from Awakened on.", "full": "Their city has no room for so many troops.",
			"not_enough": "Scouts need 50 Grain."},
	"recall": {"wrong_state": "It is on its way home already."},
	"teleport": {"wrong_state": "Call your marches home first, and wait until no attack is on its way.", "locked": "Only newcomers can move their city."},
	"alliance_new": {"wrong_state": "Leave your alliance first.", "not_enough": "An alliance costs 500 Grain and 500 Timber."},
	"alliance_join": {"wrong_state": "Leave your alliance first.", "full": "This alliance is full."},
	"alliance_answer": {"full": "The alliance is full."},
	"help_ask": {"wrong_state": "You have asked already."},
	"chat": {"not_ally": "You are in no alliance."},
	"domain": {"locked": "Your god is chosen for good from Sapling on."},
	"join": {"bad_request": "That name is not allowed."},
}


static func refusal(code: String, command := "") -> String:
	if REFUSED_BY.has(command) and REFUSED_BY[command].has(code):
		return REFUSED_BY[command][code]
	return REFUSED.get(code, REFUSED["internal"])


## What is wrong with a name while it is written, "" when the world will probably take it (it has the last word: rude words, taken names).
## The rules of server/names: letters of one alphabet, digits, single spaces, dots, dashes, apostrophes and underscores between them.
static func name_fault(text: String, least := 3, most := 16) -> String:
	var n := text.strip_edges()
	if n == "":
		return ""
	var alphabet := ""
	var was := " "
	for ch in n:
		var c := ch.unicode_at(0)
		if ch in " -.'_":
			if was in " -.'_":
				return "One sign between two letters is enough."
		elif not (c >= 48 and c <= 57):
			if (c < 0x41) or (c > 0x5A and c < 0x61) or (c > 0x7A and c < 0xAA) or (c > 0x1FFF and c < 0x2C60) or (c >= 0x3000 and c < 0x3041) or c >= 0x1F000 or (c >= 0xE000 and c < 0xF900):
				return "Only letters, digits, spaces and - . ' _"
			var a := "greek" if c >= 0x370 and c < 0x400 else ("cyrillic" if c >= 0x400 and c < 0x530 else ("latin" if c < 0x250 or (c >= 0x1E00 and c < 0x1F00) else ""))
			if a != "":
				if alphabet != "" and alphabet != a:
					return "Letters of one alphabet only."
				alphabet = a
		was = ch
	if n.length() < least:
		return Lang.f("At least %d letters.", least)
	if n.length() > most:
		return Lang.f("At most %d letters.", most)
	return ""


## Why a march turned around (push `march`).
const TURNED := {
	"empty": "Your march found nothing there and comes home.",
	"gone": "The city is gone. Your march comes home.",
	"shielded": "The city is under a shield. Your march comes home.",
	"is_ally": "They are your allies now. Your march comes home.",
	"not_ally": "They are no allies of yours. Your march comes home.",
	"stage_gap": "Their god is too far below yours. Your march comes home.",
	"own_city": "Your march comes home.",
	"full": "Their city had no room. Your march comes home.",
}


static func turned(why: String) -> String:
	return TURNED.get(why, "Your march comes home.")


# ------------------------------------------------------------------------------------------------------ places

const FIELD := {"grain": "Grain field", "timber": "Timber forest", "stone": "Stone quarry", "ore": "Ore mine"}
const PLACE := {"lair": "Hollow lair", "shrine": "Shrine", "pass1": "Outer Pass", "pass2": "Inner Pass", "gate": "Gate of the Godwell", "heart": "The Heart"}
const RING := ["The Godwell", "Shrine ring", "Heartlands", "Outer Wilds"]


static func place(s: Dictionary) -> String:
	if s.is_empty():
		return Lang.t("Unknown")
	return Lang.t(FIELD.get(s["good"], "Field") if s["kind"] == "node" else PLACE.get(s["kind"], "Place"))


## "Hollow lair Lv 3"
static func place_lv(s: Dictionary) -> String:
	return Lang.f("%s Lv %d", [place(s), int(s["level"])]) if s.get("kind", "") in ["node", "lair"] else place(s)


static func spot(q: int, r: int) -> String:
	return "%d : %d" % [q, r]


# ------------------------------------------------------------------------------------------------------ marches

const KIND := {"gather": "Gather", "hunt": "Hunt", "scout": "Scout", "attack": "Attack", "reinforce": "Reinforce"}
const KIND_ICON := {"gather": "ui_gather", "hunt": "ui_attack", "scout": "ui_scout", "attack": "ui_attack", "reinforce": "ui_defend"}
const GOING := {
	"gather": {"out": "Gathering at %s", "work": "Gathering at %s", "back": "Back from %s"},
	"hunt": {"out": "Hunt at %s", "back": "Back from %s"},
	"scout": {"out": "Scouting %s", "back": "Scout back from %s"},
	"attack": {"out": "Attack on %s", "back": "Back from %s"},
	"reinforce": {"out": "Help for %s", "camp": "Standing with %s", "back": "Back from %s"},
}
const SIZE := ["A handful of troops", "A small army", "A big army", "A host"]


## One of the player's marches in a sentence. `to`: the name of the place or player.
static func march(m: Dictionary, to: String) -> String:
	var by: Dictionary = GOING.get(String(m.get("k", "")), GOING["hunt"])
	return Lang.f(by.get(String(m.get("ph", "out")), "Back from %s"), to)


static func rank(n: int) -> String:
	return OnlineRules.RANKS[clampi(n - 1, 0, 4)]


## How long ago, from unix seconds.
static func ago(at: float) -> String:
	var s := maxf(0.0, Time.get_unix_time_from_system() - at)
	if s < 60.0:
		return Lang.t("just now")
	if s < 3600.0:
		return Lang.f("%d min ago", int(s / 60.0))
	if s < 86400.0:
		return Lang.f("%d h ago", int(s / 3600.0))
	return Lang.f("%d [day|days] ago", int(s / 86400.0))


# ------------------------------------------------------------------------------------------------------ mail

## Who a mail is about: names come with it, a deleted player has none any more.
static func who(mail: Dictionary, id: Variant) -> String:
	var names: Dictionary = mail.get("names", {}) if mail.get("names") is Dictionary else {}
	return String(names.get(str(int(id)), Lang.t("a Keeper who is gone")))


## [title, icon, good (1), bad (-1) or neither (0)]
static func mail_head(mail: Dictionary, land: OnlineLand) -> Array:
	var d: Dictionary = mail.get("d", {}) if mail.get("d") is Dictionary else {}
	var won := bool(d.get("won", false))
	match String(mail.get("k", "")):
		"hunt":
			var at := place_lv({"kind": "lair", "good": "", "level": int(d.get("level", 1))})
			return [Lang.f("Victory at %s" if won else "Beaten at %s", at), "ui_attack", 1 if won else -1]
		"attack":
			return [Lang.f("You sacked the city of %s" if won else "Your attack on %s failed", who(mail, d.get("foe", 0))), "ui_attack", 1 if won else -1]
		"defence":
			return [Lang.f("You beat off %s" if won else "%s sacked your city", who(mail, d.get("foe", 0))), "ui_defend", 1 if won else -1]
		"relief":
			return [Lang.f("Your troops held the city of %s" if won else "The city of %s fell with your troops in it", who(mail, d.get("host", 0))), "ui_defend", 1 if won else -1]
		"scout":
			if d.has("city"):
				return [Lang.f("Scouts back from %s", who(mail, d["city"])), "ui_scout", 0]
			var s := land.site(int(d.get("site", -1))) if land != null else {}
			if not s.is_empty():
				s["level"] = int(d.get("level", s["level"]))
			return [Lang.f("Scouts back from %s", place_lv(s) if not s.is_empty() else Lang.t("the field")), "ui_scout", 0]
		"scouted":
			return [Lang.f("%s scouted your city", who(mail, d.get("by", 0))), "ui_horn", -1]
	return [Lang.t("A letter"), "ui_mail", 0]
