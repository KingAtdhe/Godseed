class_name Tutorial
## The first session (GDD "First session"), one player: the fall, choosing a domain, planting the seed, the first
## builds, troops and champion, the first Hollow hunt, the first Faith, gathering. Game.tut holds the step; each
## scene shows the step's line and pointer with a Guide (scripts/ui/guide.gd) and moves it on when it is done.
## Every step teaches by doing; nothing waits on a timer (first builds and the first troops finish at once).

enum { PLANT, FARM, BARRACKS, TRAIN, CHAMPION, HUNT, MARCHING, FAITH, GATHER, DONE }

const TRAIN_N := 5          # Militia the player trains (instantly)
const LINES := {
	PLANT: "Tap the Seed to plant your Godseed.",
	FARM: "Build a Farm. Every soldier eats Grain.",
	BARRACKS: "Build a Barracks to train infantry.",
	TRAIN: "Open the Barracks and train %d Militia.",
	CHAMPION: "A champion has come to fight for your god.",
	HUNT: "The Hollow nest next to your city. Tap their lair and attack.",
	MARCHING: "Your army is marching. The battle opens when it arrives.",
	FAITH: "Victory! Your seed drinks the Faith you won.",
	GATHER: "Tap a field and send gatherers to bring its harvest home.",
}
## The scene each step happens in (the Guide tells the player where to go otherwise).
const WHERE := {PLANT: "city", FARM: "city", BARRACKS: "city", TRAIN: "city", CHAMPION: "world", HUNT: "world",
		MARCHING: "world", FAITH: "world", GATHER: "world"}

## One voiced line per domain (GDD: "Five cards, each with the god's silhouette and one voiced line").
const VOICE := {
	"ember": "Feed me fire, and I will burn a path to the Godwell.",
	"tide": "The deep remembers every shore. Give me your tides.",
	"verdant": "Root by root, we take back the world.",
	"umbra": "Every shadow is a door. I will open them all.",
	"aurum": "Order is a crown. Kneel, and rise with me.",
}
const PITCH := {
	"ember": "Fire and forge. Troops that hit hard and powers that burn.",
	"tide": "Sea and storm. Marches that arrive early and fogs that hide them.",
	"verdant": "Root and beast. Full fields, and troops that heal as they fight.",
	"umbra": "Shadow and death. Raise the fallen and slip past guarded Passes.",
	"aurum": "Law and light. Shielded troops and a city that builds faster.",
}


static func voice_path(dm: String) -> String:
	return "res://audio/voice/god_%s.ogg" % dm


## The first Epic champion of the domain joins in the tutorial.
static func first_champion(dm: String) -> String:
	for c in UnitDefs.CHAMPION_ORDER:
		var d: Dictionary = UnitDefs.CHAMPIONS[c]
		if d["domain"] == dm and d["rarity"] == "Epic":
			return c
	return "Kael"


static func instant_build(step: int, id: String) -> bool:
	return (step == FARM and id == "farm") or (step == BARRACKS and id == "barracks")


static func instant_train(step: int) -> bool:
	return step == TRAIN


static func line(step: int) -> String:
	return Lang.f(LINES[TRAIN], TRAIN_N) if step == TRAIN else String(LINES.get(step, ""))   # (its number was filled in before the translation: English everywhere)


## (`state` is Game.sites: this script can't name the Game autoload, which uses it.)
## The home-side Hollow lair or field nearest the player's city (what HUNT and GATHER point at).
static func nearest_site(gen: Object, kind: String, state: Dictionary) -> Dictionary:
	var home: Vector2 = gen.site("home")["pos"]
	var best := {}
	var best_d := INF
	for s in gen.sites:
		if s["kind"] != kind:
			continue
		if kind == "lair" and int(s.get("level", 1)) > 1:
			continue
		if state.has(s["id"]) and not state[s["id"]].get("alive", true):
			continue
		var d: float = (s["pos"] as Vector2).distance_to(home)
		if d < best_d:
			best_d = d
			best = s
	return best
