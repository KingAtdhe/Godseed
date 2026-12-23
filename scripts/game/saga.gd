class_name Saga
## Content for one player against computer rivals (18 Dec 2026, design): the late Age war (rival alliances that declare
## war, besiege what you hold and offer truces; War Orders every day from day 40; the Godwell Crown at the end of
## Ascension), what makes each Age new (its Hollow, its Behemoth order, three Age events, changes to the island that
## reuse the props), what carries over (Keeper level rewards, titles that do something, the Pantheon), quests (a saga
## of eight steps for each god, Weekly Labours, a personal oath for each champion), events on the map (a wandering
## Behemoth, a Hollow wave over one sector, caravans to raid or save, deep vaults in the ruins, shrine blessings) and
## Deeds (achievements with titles and banners).
## The game state holds one Dictionary, `saga` (fresh(), fix(), carry()). This script must not name the autoload: every
## rule takes the game state as `g`.

const OPEN_DAY := 2               # quests, Labours, oaths and Deeds show from day 2 (or the second Age): the first hour stays as it was
const TICK := 60.0                # the rules below look at the clock once a game minute

# ------------------------------------------------------------------------------------------------ the late Age war
const WAR_DAY := 40               # the alliances choose sides
const SECOND_WAR_DAY := 46
const TRUCE_DAYS := [44, 48, 52]
const TRUCE_SECS := 36 * 3600
const SIEGE_EVERY := 10 * 3600    # an alliance at war besieges one of your places this often
const SIEGE_SECS := 6 * 3600      # ...and takes it when nobody breaks the siege in time
const SIEGE_DOMINION := 600       # Dominion for breaking a siege (in Ascension); the alliance loses half of it
const CROWN := 15000              # the Godwell Crown: Dominion to whoever holds the Heart when Ascension ends
const LAST_DAY := 54
const ASC_END := 54
const ORDERS_PER_DAY := 3
const ORDER_DOMINION := 500      # a War Order in Ascension: this much Dominion or ORDER_SHARE of the leader's
const ORDER_SHARE := 0.03         # 21 Dec, attentive bot: 0.025 won 4 of 20 (seeds 1-4); 0.0275 9 of 30, 0.029 8 of 30 (seeds 1-6); 0.03 31 of 60 (seeds 1-12)
const SIEGE_SHARE := 0.01

## What the alliances say, each day of the war (mail; the standings follow).
const WAR_NEWS := {
	40: {"text": "The alliances have chosen. The Iron Covenant declares war on you: their hosts will besiege what you hold. Break the sieges, and fill the day's War Orders."},
	41: {"text": "Covenant scouts were seen on the mountain roads. Wherever your banner flies, they will come."},
	42: {"text": "The Tide is ebbing. When it is gone, the Godwell's Gates open, and the war moves to the centre of the island."},
	43: {"text": "The Gates are open. Every Gate you hold is Dominion, and every War Order you fill is Dominion too."},
	44: {"text": "A rider under a white flag waits at your gate. One of the alliances wants a truce. Read its letter."},
	45: {"text": "The Covenant's smiths work all night. Their next host will be bigger than the last."},
	46: {"text": "The House of the Drowned Moon has made its choice about you. Their letter came at dawn."},
	47: {"text": "Half of Ascension is gone. Count your Gates, Keeper, and count the rivals' Dominion."},
	48: {"text": "Another white flag. Peace costs grain and stone, and war costs troops. Choose."},
	49: {"text": "The Thornbound move by night. Whoever is weakest at the Gates will be their prey."},
	50: {"text": "Pilgrims crowd the roads to the Godwell. They will sing for whoever holds the Heart at the end."},
	51: {"text": "Four days left. Every siege you break now is Dominion taken from a rival."},
	52: {"text": "The last white flag of this Age. After this, nobody will ask for peace."},
	53: {"text": "Tomorrow is the last day. Whoever holds the Heart when day 54 ends wears the Godwell Crown: {crown} Dominion."},
	54: {"text": "The Last Night. If you hold the Heart, an alliance at war with you marches on it. Hold it until the day ends."},
	55: {"text": "The war is over. The Godwell has chosen, and the island holds its breath."},
}
const ORDERS := {
	"hold": {"text": "Hold %d Gates at the same time", "goal": 2, "state": "gates", "asc": true},
	"siege": {"text": "Break %d [siege|sieges]", "goal": 1, "ev": "siege"},
	"lord": {"text": "Beat %d rival lords", "goal": 2, "ev": "lord_win"},
	"gate": {"text": "Take %d Gates (the Heart counts too)", "goal": 2, "ev": "gate", "asc": true},
	"hunt": {"text": "Defeat %d Hollow lairs", "goal": 5, "ev": "hunt"},   # (8 while lords counted too)
	"champ": {"text": "Win %d battles led by your champion", "goal": 4, "ev": "champion_win"},
	"caravan": {"text": "Raid or save %d [caravan|caravans]", "goal": 1, "ev": "caravan"},
}

# ------------------------------------------------------------------------------------------------ each Age is new
## The Age's Hollow: some Husks in every garrison are swapped for this kind at equal strength; the Behemoth order turns.
const AGE_HOLLOW := {
	"plenty": {"kind": "Stonegrub", "text": "The Hollow of this Age: Stonegrubs burrow under the full fields."},
	"ash": {"kind": "Rotwing", "text": "The Hollow of this Age: Rotwings ride the ash clouds."},
	"storms": {"kind": "Dreamweaver", "text": "The Hollow of this Age: Dreamweavers walk in the lightning."},
	"iron": {"kind": "HollowKnight", "text": "The Hollow of this Age: Hollow Knights in black iron."},
	"hunt": {"kind": "Husk", "text": "The Hollow of this Age: Husks, more of them than ever."},
}
const AGE_SWAP := 0.4             # of the Husks in a garrison
## Three Age events: a day-long boon on these days.
const BOON_DAYS := [10, 25, 46]
const BOON_SECS := 86400
const BOONS := {
	"plenty": [{"name": "The Harvest Moon", "text": "For a day your marches gather half as much again.", "gather": 1.5},
			{"name": "The Granary Fair", "text": "For a day your city's fields and camps make a quarter more.", "production": 1.25},
			{"name": "The Fat Herds", "text": "For a day your troops train a fifth faster.", "train_speed": 1.2}],
	"ash": [{"name": "Ashfall", "text": "For a day every source of Faith pays a quarter more.", "faith": 1.25},
			{"name": "The Cinder Pilgrims", "text": "For a day the Hollow you beat drop half as much loot again.", "loot": 1.5},
			{"name": "The Ember Rain", "text": "For a day your troops strike a tenth harder.", "attack": 1.1}],
	"storms": [{"name": "Lightning Roads", "text": "For a day your marches move a third faster.", "march": 1.33},
			{"name": "The Charged Sky", "text": "For a day your builders work a fifth faster.", "build_speed": 1.2},
			{"name": "The Eye of the Storm", "text": "For a day your troops take a tenth less damage.", "defence": 0.9}],
	"iron": [{"name": "The Deep Vein", "text": "For a day your city's fields and camps make a third more.", "production": 1.33},
			{"name": "The Smiths' Oath", "text": "For a day your troops train a quarter faster.", "train_speed": 1.25},
			{"name": "The Iron Wall", "text": "For a day your troops take a tenth less damage.", "defence": 0.9}],
	"hunt": [{"name": "The Blood Moon", "text": "For a day the Hollow you beat drop twice the loot.", "loot": 2.0},
			{"name": "The Hunters' Feast", "text": "For a day every source of Faith pays a fifth more.", "faith": 1.2},
			{"name": "The Long Chase", "text": "For a day your marches move a quarter faster.", "march": 1.25}],
}
## The island changes each Age, with the props it has: a lair turned to ruins, a Pass collapsed, a lair and a field
## that changed places. The first Age is the island as it was made.
const AGE_MAP := {
	"plenty": [],
	"ash": [{"id": "outer_lair2", "to": "ruin", "level": 3}, {"id": "pass1_3", "collapse": true}],
	"storms": [{"swap": ["outer_lair5", "outer_node7"]}, {"id": "pass1_1", "collapse": true}, {"id": "heart_lair3", "to": "ruin", "level": 7}],
	"iron": [{"id": "heart_lair2", "to": "ruin", "level": 7}, {"swap": ["heart_lair4", "heart_node3"]}, {"id": "pass2_4", "collapse": true}],
	"hunt": [{"id": "outer_node3", "to": "lair", "level": 3}, {"id": "outer_node12", "to": "lair", "level": 4},
			{"id": "heart_ruin1", "to": "lair", "level": 8}, {"id": "pass1_4", "collapse": true}],
}
const AGE_MAP_TEXT := {
	"ash": {"text": "The ash buried a Hollow lair in the Outer Wilds: ruins stand where it was. One Outer Pass collapsed in the ash storms."},
	"storms": {"text": "The storms moved the land: a lair and a field changed places, a Heartlands lair fell to ruins, and the Pass nearest your city collapsed."},
	"iron": {"text": "Miners broke into an old vault: a Heartlands lair is ruins now. A lair and a field changed places, and one Inner Pass caved in."},
	"hunt": {"text": "The Hollow breed everywhere: two fields in the Outer Wilds and a Heartlands ruin are lairs now. One Outer Pass collapsed under them."},
}

# ------------------------------------------------------------------------------------------------ what carries over
## Titles that do something: each kind of title you hold gives its power once, in every Age.
const TITLE_POWERS := {
	"Ascended": {"text": "+5% Faith", "faith": 1.05},
	"Exalted": {"text": "+5% gathering", "gather": 1.05},
	"Steadfast": {"text": "troops take 3% less damage", "defence": 0.97},
	"Hollowbane": {"text": "+5% loot from the Hollow", "loot": 1.05},
	"Behemoth-slayer": {"text": "+2% attack", "attack": 1.02},
	"Siege-breaker": {"text": "troops take 2% less damage", "defence": 0.98},
	"Lord-breaker": {"text": "+3% march speed", "march": 1.03},
	"Delver": {"text": "+3% building speed", "build_speed": 1.03},
	"Chiefbane": {"text": "+3% training speed", "train_speed": 1.03},
}
const PANTHEON_PER_GOD := 0.02    # production for each different god in your Pantheon
const KEEPER_SIGIL_EVERY := 5

# ------------------------------------------------------------------------------------------------ quests
## A saga for each god: eight steps in its voice. "ev" counts events (Game.note), "st" reads the realm.
const CHAINS := {
	"ember": {"name": "The Saga of the Burning Hand", "gift": {"attack": 1.05}, "gift_text": "+5% attack in every Age",
		"title": "Chosen of Kharzul", "page": "saga_ember",
		"end": "“Listen, Keeper. That is not a forge. That is me, laughing. I have not done it since before the knife.”", "steps": [
		{"ev": "build", "n": 5, "text": "Five works of stone and fire, Keeper. I want to hear hammers before I hear prayers."},
		{"ev": "hunt", "n": 10, "text": "The Hollow gnaw at my roots like rats at a bellows. Burn ten of their lairs, and let the smoke carry my name."},
		{"st": "stage", "n": 2, "text": "Give me a body. I have been coals in a pot long enough, and a smith needs hands."},
		{"ev": "lord_win", "n": 3, "text": "Three of your neighbours hoard iron they do not know how to use. Take it. I will teach it to be useful."},
		{"ev": "ruin", "n": 3, "text": "My old forges lie in the ruins. Search three. If you find a stone mould shaped like a knife, do not bring it to me. Break it."},
		{"ev": "behemoth", "n": 1, "text": "So you found it. Yes: I made the knife that killed the Maker. Ashmaw ate the city where I made it, and wears my brand. Kill one Behemoth, and let that fire go out."},
		{"ev": "capture", "n": 4, "text": "I will not make another knife. I will make walls. Take four Passes or shrines, under banners that guard instead of cut."},
		{"st": "stage", "n": 4, "text": "Make me Ascendant, Keeper. I broke the world once. This time I will hammer it whole."}]},
	"tide": {"name": "The Saga of the Drowned Crown", "gift": {"march": 1.08}, "gift_text": "+8% march speed in every Age",
		"title": "Chosen of Merrowen", "page": "saga_tide",
		"end": "“A crown I can keep, darling. Fancy that. Pass me a towel, I am crying salt again.”", "steps": [
		{"ev": "gather", "n": 20000, "text": "The tide always comes back with something, darling. Bring twenty thousand home from the fields."},
		{"ev": "power", "n": 5, "text": "Call on me five times. Shout, if you like. A queen likes to be needed."},
		{"ev": "hunt", "n": 12, "text": "The Hollow foul my rivers. Twelve lairs, Keeper. Wash them out, and do not wipe your feet."},
		{"st": "stage", "n": 2, "text": "Lift me out of the deep. Give me a body the sea will remember."},
		{"ev": "capture", "n": 3, "text": "Three Passes or shrines. Water finds every crack, darling. I should know: on the last day of the war it found the cracks in my own court, and I drowned everyone inside."},
		{"ev": "champion_win", "n": 15, "text": "Your champions remind me of my court. Let them lead fifteen victories, and come home, every one of them."},
		{"ev": "defend", "n": 2, "text": "Twice the land will come against your walls. Be the cliff, not the flood. I have been the flood. It is lonely."},
		{"st": "stage", "n": 4, "text": "Crown me Ascendant, Keeper. This time the crown is for keeping, not for drowning in."}]},
	"verdant": {"name": "The Saga of the Mother of Roots", "gift": {"gather": 1.08}, "gift_text": "+8% gathering in every Age",
		"title": "Chosen of Sylvara", "page": "saga_verdant",
		"end": "“Everything I hid is in the light now, little one. Look how green it is.”", "steps": [
		{"ev": "collect", "n": 10, "text": "Tend what you planted, little one. Gather your city's harvest ten times, and thank the soil each time."},
		{"ev": "train", "n": 100, "text": "A forest needs many trees. Raise a hundred soldiers, and feed them well."},
		{"ev": "heal", "n": 50, "text": "Nothing that grows should be wasted. Heal fifty of your wounded."},
		{"st": "stage", "n": 2, "text": "Let me stand up out of the soil. Give me a body of bark and leaf."},
		{"ev": "gather", "n": 60000, "text": "Bring sixty thousand in from the fields, little one. While you do, I will dig down to my oldest root. Something is buried there that I put there myself."},
		{"ev": "ruin", "n": 3, "text": "I hid the knife that killed the Maker. In my roots, where nobody would look. I told myself it was only a knife. Search three of my old groves, and see what grew from it."},
		{"st": "sanctum", "n": 18, "text": "Nothing good grew there. So we will grow something else. Raise your Sanctum to level 18, a tree tall enough to be seen from every ruin."},
		{"st": "stage", "n": 4, "text": "Raise me to Ascendant, and I will plant this island over again, from coast to Godwell, and hide nothing."}]},
	"umbra": {"name": "The Saga of the Last Whisper", "gift": {"defence": 0.96}, "gift_text": "troops take 4% less damage in every Age",
		"title": "Chosen of Nocthis", "page": "saga_umbra",
		"end": "“That was the last of my secrets. No. I have one more: I like you, Keeper. Tell no one.”", "steps": [
		{"ev": "hunt", "n": 15, "text": "Fifteen lairs. The Hollow are dreams that forgot how to end. Teach them."},
		{"ev": "power", "n": 6, "text": "Say my name in the dark six times. I always answer. Ask anyone."},
		{"st": "stage", "n": 2, "text": "Give me a shape. Even a shadow needs something to fall from."},
		{"ev": "lord_win", "n": 4, "text": "Four lords sleep badly tonight. Visit them, and leave the doors as you found them."},
		{"ev": "ruin", "n": 4, "text": "The dead keep secrets in the ruins. Search four, and listen. One of the secrets is mine. I would rather you heard it from them."},
		{"ev": "behemoth", "n": 2, "text": "Very well. It was me. I told the others the Maker could die, and where to cut. The Bone Bell tolls that secret every night. Kill two Behemoths, and let some of the noise stop."},
		{"ev": "defend", "n": 3, "text": "I am done whispering behind doors. Now I guard them. Let them come to your gates three times, and leave with nothing."},
		{"st": "stage", "n": 4, "text": "Make me Ascendant, Keeper. I will keep the island's secrets this time. Even from myself."}]},
	"aurum": {"name": "The Saga of the Lawgiver", "gift": {"build_speed": 1.08}, "gift_text": "+8% building speed in every Age",
		"title": "Chosen of Solenne", "page": "saga_aurum",
		"end": "“Let the record show: the Keeper kept every law, even the hard ones. So will I.”", "steps": [
		{"ev": "research", "n": 4, "text": "Law begins with learning. Start four research projects, and keep the notes."},
		{"ev": "build", "n": 10, "text": "A city is a law made of stone. Start ten builds: straight walls, true corners."},
		{"st": "stage", "n": 2, "text": "Give me a body, so that my judgments can walk."},
		{"ev": "capture", "n": 5, "text": "Five Passes or shrines under my seal. Order spreads outward, one road at a time."},
		{"ev": "defend", "n": 2, "text": "Hold your walls against two attacks. And Keeper: I found my last law today, carved in a ruin. No god shall rule Vael for longer than one Age. I wrote it. I had forgotten."},
		{"ev": "gate", "n": 2, "text": "If I win, my own law takes the crown from me when the Age ends. Take two Gates of the Godwell anyway. A law that bends for its maker is no law."},
		{"st": "sanctum", "n": 20, "text": "Raise your Sanctum to level 20. If I may rule for only one Age, let it be an Age worth remembering."},
		{"st": "stage", "n": 4, "text": "Make me Ascendant. I will rule for one Age, Keeper, and then I will keep my word. Write that down."}]},
}
## Weekly Labours: four a week (a week of the Age), bigger than the Rites.
const WEEKLY := {
	"hunt": {"text": "Defeat %d Hollow lairs", "goal": 12},   # 36 for an Ascendant (20 and 60 while lords counted too)
	"gather": {"text": "Bring home %d resources from fields", "goal": 25000},
	"train": {"text": "Train %d troops", "goal": 120},
	"build": {"text": "Start %d builds or upgrades", "goal": 8},
	"champion_win": {"text": "Win %d battles led by your champion", "goal": 10},
	"power": {"text": "Cast a divine power %d times", "goal": 6, "stage": 1},
	"capture": {"text": "Take %d Passes or shrines", "goal": 3, "day": 15},
	"lord_win": {"text": "Beat %d rival lords", "goal": 3, "day": 7},
	"ruin": {"text": "Search %d ruins", "goal": 3, "day": 5},
}
const WEEKLY_N := 4
const WEEKLY_REWARD := {"sigils": 6, "relics": 12, "ichor": 15, "m5": 2}
const WEEKLY_ALL := {"sigils": 10, "h1": 1, "ichor": 20}
## A champion's oath (one each, by the order of UnitDefs.CHAMPIONS): kept, it is +5% health and damage for good.
const OATHS := {
	"lead": {"text": "%s swore to lead %d victories.", "n": 12},
	"high": {"text": "%s swore to beat %d lairs of level 8 or more, or Behemoths.", "n": 6},
	"ruin": {"text": "%s swore to search %d ruins.", "n": 4},
	"land": {"text": "%s swore to take %d Passes, shrines or Gates.", "n": 4},
	"lord": {"text": "%s swore to beat %d rival lords.", "n": 4},
}
const OATH_ORDER := ["lead", "high", "ruin", "land", "lord"]
const OATH_POWER := 0.05
const OATH_REWARD := {"sigils": 10, "relics": 10}

# ------------------------------------------------------------------------------------------------ events on the map
const MAP_FROM := 6               # the first day of map events
const WANDER_EVERY := 40 * 3600
const WANDER_SECS := 8 * 3600
const WAVE_EVERY := 60 * 3600
const WAVE_SECS := 6 * 3600
const WAVE_UP := 2                # lair levels in the flooded sector
const WAVE_LOOT := 1.5
const CARAVAN_EVERY := 30 * 3600
const CARAVAN_SECS := 6 * 3600
const VAULT_UP := 4               # the deep vault of a ruin: levels harder...
const VAULT_HOST := 2             # ...twice the Hollow...
const VAULT_LOOT := 2.5           # ...and this much more loot, a Codex tablet and Ichor
const VAULT_SHUT := 3.0           # the ruin stays empty this many times longer after its vault
## Shrine blessings: every shrine pays Faith; each adds one of these while you hold it (they turn each Age).
const BLESSINGS := [
	{"name": "Blessing of Plenty", "text": "+6% gathering", "gather": 1.06},
	{"name": "Blessing of the Forge", "text": "+5% attack", "attack": 1.05},
	{"name": "Blessing of the Hearth", "text": "+6% training speed", "train_speed": 1.06},
	{"name": "Blessing of Stone", "text": "troops take 4% less damage", "defence": 0.96},
	{"name": "Blessing of Roads", "text": "+6% march speed", "march": 1.06},
	{"name": "Blessing of the Hunt", "text": "+8% loot from the Hollow", "loot": 1.08},
]
const SECTOR_NAMES := ["the Green Reach", "the Marsh", "the Snowfields", "the Steppe", "the Old Forest", "the Golden Vale"]

# ------------------------------------------------------------------------------------------------ Deeds
const DEEDS := {
	"hunter": {"stat": "hunt", "n": 100, "title": "Hollowbane", "text": "Defeat %d Hollow lairs"},
	"behemoth": {"stat": "behemoth", "n": 10, "title": "Behemoth-slayer", "text": "Slay %d Behemoths", "banner": "bone"},
	"delver": {"stat": "ruin", "n": 20, "title": "Delver", "text": "Search %d ruins"},
	"lords": {"stat": "lord_win", "n": 25, "title": "Lord-breaker", "text": "Beat %d rival lords"},
	"sieges": {"stat": "siege", "n": 5, "title": "Siege-breaker", "text": "Break %d sieges", "banner": "iron"},
	"caravans": {"stat": "caravan", "n": 5, "title": "Caravan-master", "text": "Raid or save %d caravans"},
	"vaults": {"stat": "vault", "n": 3, "title": "Vault-diver", "text": "Break into %d deep vaults"},
	"ages": {"stat": "ages", "n": 2, "title": "Veteran of Ages", "text": "See %d Ages to their end"},
	"crown": {"stat": "crown", "n": 1, "title": "Crowned at the Godwell", "text": "Win the Godwell Crown %d time", "banner": "crown"},
	"sagas": {"stat": "sagas", "n": 1, "title": "Voice of the Gods", "text": "Finish %d god's saga", "banner": "saga"},
	"oaths": {"stat": "oaths", "n": 5, "title": "Friend of Champions", "text": "See %d champions keep their oaths"},
	"stars": {"stat": "stars", "n": 1, "title": "Starmaker", "text": "Raise %d champion to 5 stars"},
	"sets": {"stat": "sets", "n": 1, "title": "Master Smith", "text": "Forge %d champion a full set of Emberforged gear"},
	"chiefs": {"stat": "chiefs", "n": 10, "title": "Chiefbane", "text": "Beat %d named chiefs of the Hollow"},
}
const DEED_REWARD := {"ichor": 50, "sigils": 10}
const BANNERS := [["bone", "Behemoth bone"], ["iron", "Siege iron"], ["crown", "Godwell crown"], ["saga", "Saga silver"]]
const BANNER_COL := {"bone": Color(0.88, 0.84, 0.72), "iron": Color(0.35, 0.37, 0.42), "crown": Color(1.0, 0.62, 0.1),
		"saga": Color(0.8, 0.85, 0.95)}

const CARRY := ["chain", "stats", "deeds", "keeper_paid", "oaths_told", "vows"]
static var map := {}
static var map_age := ""          # the Age `map` was patched for
static var _t := 0.0              # time since the rules last looked (not saved: a save round trip must not change)              # site id -> {kind, pos, ring, level}: the island as this Age has it (patch_map)


# ================================================================================================ state

static func fresh() -> Dictionary:
	return {"chain": {}, "stats": {}, "deeds": [], "keeper_paid": 1,
			"war": {"stance": ["", "", ""], "truce": [0, 0, 0], "declared": false, "second": false, "offers": [], "news": 0},
			"siege": {}, "orders": [], "orders_day": 0, "orders_bonus": false,
			"weekly": [], "weekly_week": -1, "weekly_bonus": false,
			"boons": [], "boon": {}, "wander": {}, "wave": {}, "caravan": {},
			"next": {"wander": 0, "wave": 0, "caravan": 0, "siege": 0}, "crown": "", "map_told": false, "vaults": {}, "oaths_told": [],
			"tidings": Tidings.fresh(), "rivals": [_rival0(), _rival0(), _rival0()],
			"age_ev": [], "vow_n": {}, "vows": [], "vow_told": false, "chief_down": {}}


static func _rival0() -> Dictionary:
	return {"start": 0, "ch": 0, "broke": 0, "lords": 0, "tlords": 0, "truce": false, "end": ""}


## An old save (or one from before a key existed): every missing key comes in empty.
static func fix(s: Variant) -> Dictionary:
	var f := fresh()
	if typeof(s) != TYPE_DICTIONARY:
		return f
	for k in f:
		if not s.has(k) or typeof(s[k]) != typeof(f[k]):
			s[k] = f[k]
	for k in f["war"]:
		if not s["war"].has(k):
			s["war"][k] = f["war"][k]
	for k in f["next"]:
		if not s["next"].has(k):
			s["next"][k] = 0
	for k in f["tidings"]:
		if not s["tidings"].has(k) or typeof(s["tidings"][k]) != typeof(f["tidings"][k]):
			s["tidings"][k] = f["tidings"][k]
	Tidings.fix_mood(s["tidings"])   # one mood (before 22 Dec 2026) -> a boon and a bane
	if s["rivals"].size() != 3:
		s["rivals"] = f["rivals"]
	return s


## The next Age: sagas, lifetime counts, Deeds and Keeper rewards stay; the war and the map events start again.
static func carry(s: Dictionary) -> Dictionary:
	var f := fresh()
	for k in CARRY:
		if s.has(k):
			f[k] = s[k]
	if s.has("tidings") and s["tidings"].has("count"):   # which tidings were seen, so the next Age begins with others
		f["tidings"]["count"] = s["tidings"]["count"]
	return f


static func open(g) -> bool:
	return int(g.season) > 1 or int(g.day) >= OPEN_DAY


static func _now(g) -> int:
	return int(g.clock)


static func _stat_n(g, k: String) -> int:
	return int(g.saga["stats"].get(k, 0))


static func _stat(g, k: String, n: int = 1) -> void:
	var st: Dictionary = g.saga["stats"]
	st[k] = int(st.get(k, 0)) + n


# ================================================================================================ the clock

static func tick(g, delta: float) -> void:
	if g.tut >= 0:
		return
	var s: Dictionary = g.saga
	_t += delta
	if _t < TICK:
		return
	_t = 0.0
	UnitDefs.behemoth_shift = Season.AGE_ORDER.find(g.age)
	_tick_boons(g)
	_tick_map(g)
	_tick_war(g)
	_tick_rivals(g)
	Tidings.tick(g)
	SagaMore.tick(g)
	if open(g):
		_tick_keeper(g)
		_tick_deeds(g)


## A moment with a sound of its own (Sfx.CUES); the simulation has nobody listening.
static func _cue(g, n: String) -> void:
	if g.has_signal("saga_cue"):
		g.saga_cue.emit(n)


## An alliance is at war with you and not in truce (the war drums under the map).
static func at_war(g) -> bool:
	if g.saga.is_empty() or int(g.day) < WAR_DAY or int(g.day) > ASC_END:
		return false
	for i in 3:
		if g.saga["war"]["stance"][i] == "war" and not in_truce(g, i):
			return true
	return false


static func _tick_boons(g) -> void:
	var s: Dictionary = g.saga
	if not s["map_told"] and int(g.season) > 1 and (AGE_MAP_TEXT.has(g.age) or int(g.season) > Season.AGE_ORDER.size()):
		s["map_told"] = true
		var told := Lang.k(AGE_MAP_TEXT[g.age]["text"]) if AGE_MAP_TEXT.has(g.age) else Lang.k(SagaText.RETURN_MAP)
		if int(g.season) > Season.AGE_ORDER.size():   # the five come round again
			told = Lang.k(SagaText.RETURN, [Season.AGES[g.age]["name"], int(g.season)]) + "\n" + told
		g.send_mail(Lang.k("The island has changed"), told + "\n" + Lang.k(AGE_HOLLOW[g.age]["text"]))
		_cue(g, "island_change")
	if open(g):
		g.unlock_lore("age_" + String(g.age))
	for i in BOON_DAYS.size():
		if int(g.day) >= BOON_DAYS[i] and not s["boons"].has(i) and int(g.day) <= ASC_END:
			s["boons"].append(i)
			if int(g.day) > BOON_DAYS[i] + 1:
				continue   # a save that slept through it
			var b: Dictionary = BOONS[g.age][i]
			s["boon"] = {"i": i, "until": _now(g) + BOON_SECS}
			g.send_mail(Lang.k("%s: %s", [Season.AGES[g.age]["name"], b["name"]]), Lang.k(SagaText.BOON_LORE[g.age][i]) + "\n" + Lang.k(b["text"]))
			_cue(g, "age_event")
	if not s["boon"].is_empty() and _now(g) >= int(s["boon"]["until"]):
		s["boon"] = {}


static func boon(g) -> Dictionary:
	var s: Dictionary = g.saga
	if s["boon"].is_empty() or _now(g) >= int(s["boon"]["until"]):
		return {}
	return BOONS[g.age][int(s["boon"]["i"])]


# ================================================================================================ bonuses

## A multiplier for Game.bonus(key) (and "loot" for the Hollow's loot): shrine blessings, the Age event, titles,
## the Pantheon, finished sagas. "defence" is lower-is-better like Game.bonus.
static func bonus(g, key: String) -> float:
	var s: Dictionary = g.saga
	var k := 1.0
	var b := boon(g)
	k *= float(b.get(key, 1.0))
	k *= Tidings.mood(g, key)
	k *= SagaMore.bonus(g, key)
	for id in g.sites:
		if String(id).begins_with("shrine") and g.sites[id].get("held", false):
			k *= float(blessing(g, id).get(key, 1.0))
	var seen := {}
	for t in g.titles:
		for p in TITLE_POWERS:
			if String(t).begins_with(p) and not seen.has(p):
				seen[p] = true
				k *= float(TITLE_POWERS[p].get(key, 1.0))
	for dm in s["chain"]:
		if int(s["chain"][dm].get("step", 0)) >= 8 and not chain_of(dm).is_empty():
			k *= float(chain_of(dm)["gift"].get(key, 1.0))
	if key == "production":
		var gods := {}
		for e in g.pantheon:
			gods[e.get("domain", "")] = true
		k *= 1.0 + PANTHEON_PER_GOD * gods.size()
	return k


## What a shrine blesses this Age (they turn each Age).
static func blessing(g, id: String) -> Dictionary:
	var n := int(String(id).trim_prefix("shrine"))
	return BLESSINGS[(n + Season.AGE_ORDER.find(g.age)) % BLESSINGS.size()]


## The powers you hold through titles, the Pantheon and finished sagas, in words.
static func powers_text(g) -> String:
	var out := PackedStringArray()
	var seen := {}
	for t in g.titles:
		for p in TITLE_POWERS:
			if String(t).begins_with(p) and not seen.has(p):
				seen[p] = true
				out.append(Lang.f("%s: %s", [Lang.t(p), Lang.t(TITLE_POWERS[p]["text"])]))
	for dm in g.saga["chain"]:
		if int(g.saga["chain"][dm].get("step", 0)) >= 8 and not chain_of(dm).is_empty():
			out.append(Lang.f("%s: %s", [Lang.t(chain_of(dm)["title"]), Lang.t(chain_of(dm)["gift_text"])]))
	out.append_array(SagaMore.powers(g))
	var gods := {}
	for e in g.pantheon:
		gods[e.get("domain", "")] = true
	if not gods.is_empty():
		out.append(Lang.f("Pantheon of %d [god|gods]: +%d%% production", [gods.size(), int(round(PANTHEON_PER_GOD * 100 * gods.size()))]))
	return "   ·   ".join(out)


# ================================================================================================ the Age's Hollow, the island

## Swaps some Husks of a garrison for the Age's own Hollow at equal strength.
static func age_garrison(age: String, gar: Dictionary) -> Dictionary:
	var kind: String = AGE_HOLLOW.get(age, {}).get("kind", "Husk")
	if kind == "Husk" or not gar.has("Husk") or int(gar["Husk"]) < 3:
		return gar
	var take := int(int(gar["Husk"]) * AGE_SWAP)
	var put := int(round(take * UnitDefs.weight("Husk") / UnitDefs.weight(kind)))
	if put <= 0:
		return gar
	gar["Husk"] = int(gar["Husk"]) - take
	gar[kind] = int(gar.get(kind, 0)) + put
	return gar


## Applies this Age's changes to the island's sites (in place; the first call keeps each site's own values to come
## back to). Also fills `map` for the map events.
static func patch_map(sites: Array, age: String) -> void:
	var by := {}
	for s in sites:
		if s.has("base"):
			var base: Dictionary = s["base"]
			for k in ["collapsed", "age_new"]:
				s.erase(k)
			for k in base:
				s[k] = base[k]
		by[s["id"]] = s
	for p in AGE_MAP.get(age, []):
		if p.has("swap"):
			var a: Dictionary = by.get(p["swap"][0], {})
			var b: Dictionary = by.get(p["swap"][1], {})
			if a.is_empty() or b.is_empty():
				continue
			_keep(a)
			_keep(b)
			var t: Vector2 = a["pos"]
			a["pos"] = b["pos"]
			b["pos"] = t
			a["age_new"] = true
			b["age_new"] = true
			continue
		var s: Dictionary = by.get(p["id"], {})
		if s.is_empty():
			continue
		_keep(s)
		s["age_new"] = true
		if p.get("collapse", false):
			s["collapsed"] = true
		elif p.has("to"):
			s["kind"] = p["to"]
			s["level"] = int(p["level"])
			s["r"] = 5.0 if p["to"] == "ruin" else 7.0
			if p["to"] == "ruin":
				s["name"] = "Ruins"
	map.clear()
	map_age = age
	for s in sites:
		map[s["id"]] = {"kind": s["kind"], "pos": s["pos"], "level": int(s.get("level", 1)), "ring": WorldGen.ring_of(s["pos"]),
				"collapsed": s.get("collapsed", false)}


static func _keep(s: Dictionary) -> void:
	if not s.has("base"):
		s["base"] = {"kind": s["kind"], "pos": s["pos"], "level": s.get("level", 1), "r": s["r"], "name": s.get("name", "")}


static func sector_of(pos: Vector2) -> int:
	var a := fposmod(rad_to_deg(atan2(pos.y, pos.x)) - 60.0, 360.0)
	return int(a / 60.0) % 6


# ================================================================================================ events on the map

static func _tick_map(g) -> void:
	var s: Dictionary = g.saga
	var now := _now(g)
	for k in ["wander", "wave", "caravan"]:
		if not s[k].is_empty() and now >= int(s[k]["until"]):
			s[k] = {}
	if int(g.day) < MAP_FROM or int(g.day) > ASC_END:
		return
	if map.is_empty() or map_age != String(g.age):   # the world map was not opened yet (city, time away after loading)
		patch_map(WorldGen.island().sites, g.age)
	var nx: Dictionary = s["next"]
	if int(nx["wander"]) == 0:   # the first of each comes a few hours into day MAP_FROM
		nx["wander"] = now + 4 * 3600
		nx["wave"] = now + 20 * 3600
		nx["caravan"] = now + 9 * 3600
	if s["wander"].is_empty() and now >= int(nx["wander"]):
		nx["wander"] = now + WANDER_EVERY
		spawn_wander(g)
	if s["wave"].is_empty() and now >= int(nx["wave"]):
		nx["wave"] = now + WAVE_EVERY
		spawn_wave(g)
	if s["caravan"].is_empty() and now >= int(nx["caravan"]):
		nx["caravan"] = now + CARAVAN_EVERY
		spawn_caravan(g, int(g.day / 2) % 2 == 0)


## A wandering Behemoth now (the map events' clock, or a tiding); false when one already walks or no lair is free.
static func spawn_wander(g, told := true) -> bool:
	var s: Dictionary = g.saga
	var now := _now(g)
	if not s["wander"].is_empty():
		return false
	if map.is_empty() or map_age != String(g.age):
		patch_map(WorldGen.island().sites, g.age)
	if true:
		var pick := _pick(g, "lair", "heart" if int(g.day) >= 12 else "outer")
		if pick != "":
			# each in turn (by the day it was 3 of the 5 only: 40 h is 5 days in 3 steps, so two Codex pages never came)
			s["next"]["wander"] = maxi(int(s["next"]["wander"]), now + WANDER_EVERY / 2)
			s["wander"] = {"site": pick, "until": now + WANDER_SECS, "boss": UnitDefs.BEHEMOTHS[(_stat_n(g, "wanders") + int(g.season)) % 5]}
			_stat(g, "wanders")
			if told:   # an Age event (SagaMore) writes its own letter
				g.send_mail(Lang.k("A Behemoth wanders"), Lang.k(SagaText.WANDER[s["wander"]["boss"]],
						[UnitDefs.HOLLOW[s["wander"]["boss"]]["name"], WANDER_SECS / 3600]))
			g.unlock_lore("wander")
			_cue(g, "behemoth")
			return true
	return false


## A Hollow wave over a sector now; false when one is already on.
static func spawn_wave(g, told := true) -> bool:
	var s: Dictionary = g.saga
	var now := _now(g)
	if not s["wave"].is_empty():
		return false
	if true:
		var sec := randi() % 6
		s["wave"] = {"sector": sec, "until": now + WAVE_SECS}
		_stat(g, "wave_n")
		var wn := _stat_n(g, "wave_n") + int(g.season)
		s["next"]["wave"] = maxi(int(s["next"]["wave"]), now + WAVE_EVERY / 2)   # a tiding's wave: the timed one waits
		if told:
			g.send_mail(Lang.k("A Hollow wave"), Lang.k(SagaText.pick(SagaText.WAVE, wn),
					[SECTOR_NAMES[sec], WAVE_SECS / 3600, WAVE_UP]))
		g.unlock_lore("surge")
		_cue(g, "hollow_wave")
	return true


## A caravan to raid (a rival's) or save (from the Hollow) now; false when one is already on the road.
static func spawn_caravan(g, raid: bool, told := true, who := -1) -> bool:
	var s: Dictionary = g.saga
	var now := _now(g)
	if not s["caravan"].is_empty():
		return false
	if map.is_empty() or map_age != String(g.age):
		patch_map(WorldGen.island().sites, g.age)
	if true:
		var node := _pick(g, "node", "heart" if int(g.day) >= 15 else "outer")
		if node != "":
			s["next"]["caravan"] = maxi(int(s["next"]["caravan"]), now + CARAVAN_EVERY / 2)
			var ri := 2 if randf() < SagaText.THORN_CARAVANS else randi() % Season.RIVALS.size()   # the Thornbound run the roads
			if who >= 0 and who < Season.RIVALS.size():   # a tiding that names the alliance (the captain's maps)
				ri = who
			s["caravan"] = {"site": node, "until": now + CARAVAN_SECS, "raid": raid, "who": Season.RIVALS[ri]["name"]}
			_cue(g, "caravan")
			if not told:
				if not raid:
					_stat(g, "saved_n")
			elif raid:
				g.send_mail(Lang.k("A caravan on the road"), Lang.k("A caravan of %s rests at a field for %d hours, heavy with goods. Its guards are few. Raid it.",
						[s["caravan"]["who"], CARAVAN_SECS / 3600]) + "\n" + Lang.k(SagaText.rival_line(ri, "caravan", int(g.day))) +
						("\n" + Lang.k("You are in a truce with them: raiding it breaks your word, and they will remember.") if in_truce(g, ri) else ""))
				g.unlock_lore(SagaText.RIVAL_VOICE[ri]["page"])
			else:
				_stat(g, "saved_n")
				var sn := _stat_n(g, "saved_n") + int(g.season)
				g.send_mail(Lang.k("A caravan in danger"), Lang.k(SagaText.pick(SagaText.CARAVAN_SAVE, sn),
						CARAVAN_SECS / 3600))
			return true
	return false


static func _pick(g, kind: String, ring: String) -> String:
	var ids: Array = []
	for id in map:
		var m: Dictionary = map[id]
		if m["kind"] == kind and m["ring"] == ring and g.site_state(id)["alive"]:
			ids.append(id)
	return "" if ids.is_empty() else ids[randi() % ids.size()]


## Levels a lair fights above its own (a Hollow wave over its sector).
static func level_up(g, id: String) -> int:
	var w: Dictionary = g.saga["wave"]
	if w.is_empty() or _now(g) >= int(w["until"]) or not map.has(id) or map[id]["kind"] != "lair":
		return 0
	return int(w.get("up", WAVE_UP)) if sector_of(map[id]["pos"]) == int(w["sector"]) else 0


## The level a lair fights at now: the Tide's and a Hollow wave's levels on top (start_battle, and the lair's panel and
## hold card, so today's chief and brood there are the battle's; QA 22 Dec 2026).
static func lair_level(g, id: String, base: int) -> int:
	var lv := base
	if Season.is_phase(int(g.day), "tide"):
		lv += Season.TIDE_LEVEL_UP
	return lv + level_up(g, id)


## The loot of a lair a Hollow wave floods (an Age's own wave pays more).
static func wave_loot(g, id: String) -> float:
	return float(g.saga["wave"].get("loot", WAVE_LOOT)) if level_up(g, id) > 0 else 1.0


static var _top := {}              # Age -> level of its strongest lair


## The strongest lair of an Age's map without the Tide or a Hollow wave (the Age of Storms and its like take one away:
## 7 there, 8 elsewhere). Reads the island as made and AGE_MAP, so it does not touch the map in use.
static func top_lair(age: String) -> int:
	if not _top.has(age):
		var to := {}
		for p in AGE_MAP.get(age, []):
			if p.has("to"):
				to[p["id"]] = p
		var lv := 1
		for s in WorldGen.island().sites:
			var b: Dictionary = s.get("base", s)
			var kind: String = to[s["id"]]["to"] if to.has(s["id"]) else b["kind"]
			if kind == "lair":
				lv = maxi(lv, int(to[s["id"]]["level"] if to.has(s["id"]) else b["level"]))
		_top[age] = lv
	return _top[age]


## A Pass this Age's storms or ash closed: it cannot be taken until the next Age.
static func collapsed(id: String) -> bool:
	return map.get(id, {}).get("collapsed", false)


## The event waiting at a site ("" = none): "wander", "caravan", "siege".
static func event_at(g, id: String) -> String:
	var s: Dictionary = g.saga
	var now := _now(g)
	if not s["wander"].is_empty() and s["wander"]["site"] == id and now < int(s["wander"]["until"]):
		return "wander"
	if not s["caravan"].is_empty() and s["caravan"]["site"] == id and now < int(s["caravan"]["until"]):
		return "caravan"
	if not s["siege"].is_empty() and s["siege"]["site"] == id and now < int(s["siege"]["ends"]) and g.held(id):
		return "siege"
	return ""


## What fights for an event: {level, enemy, site_kind, name}.
static func event_battle(g, event: String, id: String, level: int) -> Dictionary:
	var s: Dictionary = g.saga
	if event in ["wander", "caravan", "siege"] and s[event].is_empty():
		return {}   # it left or was beaten while a march was on its way (a battle resumed after closing the app)
	match event:
		"wander":
			var host := maxf(1.0, float(g.BEHEMOTH_HOST[g.stage()]) * 0.6)
			return SagaMore.battle(s["wander"], {"level": 12, "site_kind": "behemoth", "name": UnitDefs.HOLLOW[s["wander"]["boss"]]["name"],
					"enemy": {s["wander"]["boss"]: 1, "Husk": int(10 * host), "Rotwing": int(4 * host), "HollowKnight": int(3 * host)}})
		"caravan":
			var ring: String = map.get(id, {}).get("ring", "outer")
			if s["caravan"].get("raid", true):
				var lv: int = maxi(2, g.lord_level("outer") - (1 if ring == "outer" else 0))
				return SagaMore.battle(s["caravan"], {"level": lv, "site_kind": "caravan", "name": s["caravan"]["who"], "enemy": g.lord_army(lv)})
			var lv2: int = {"outer": 4, "heart": 8}.get(ring, 10) + 1
			return SagaMore.battle(s["caravan"], {"level": lv2, "site_kind": "lair", "name": "Hollow ambush", "enemy": g.guards(lv2, "lair")})
		"siege":
			var lv3 := siege_level(g)
			return {"level": lv3, "site_kind": "siege", "name": Season.RIVALS[int(s["siege"]["r"])]["name"], "enemy": g.lord_army(lv3)}
		"vault":
			var e: Dictionary = g.guards(level + VAULT_UP, "lair")
			for t in e:
				e[t] = int(e[t]) * VAULT_HOST
			return {"level": level + VAULT_UP, "site_kind": "ruin", "name": "The deep vault", "enemy": e}
	return {}


## What a wandering Behemoth pays (an Age event's own share comes on top, SagaMore.loot). It is fought apart from the
## one in the lair, which falls once a day and pays Game.BEHEMOTH_PRIZE times as much.
static func wander_loot(g) -> Dictionary:
	var out: Dictionary = g.loot(12, "behemoth", maxf(1.0, float(g.BEHEMOTH_HOST[g.stage()]) * 0.6))
	out["sigils"] = int(out.get("sigils", 0)) + 5
	return out


## A ruin's deep vault: its loot times VAULT_LOOT and 25 Ichor.
static func vault_loot(g, ruin_level: int) -> Dictionary:
	var out: Dictionary = g.ruin_loot(ruin_level)
	for r in out:
		out[r] = int(int(out[r]) * VAULT_LOOT)
	out["ichor"] = 25
	return out


## A ruin's deep vault opens once a day.
static func vault_open(g, id: String) -> bool:
	return int(g.saga["vaults"].get(id, 0)) != int(g.day)


static func siege_level(g) -> int:
	return g.lord_level("outer") + (2 if Season.is_phase(g.day, "ascension") else 1)


## Loot for a won event battle (and its bookkeeping).
static func event_loot(g, pb: Dictionary) -> Dictionary:
	var s: Dictionary = g.saga
	var ev: String = pb["event"]
	var lv := int(pb["level"])
	var out := {}
	var age_ev: Dictionary = s.get(ev, {}).duplicate() if ev in ["wander", "caravan"] else {}   # an Age's own event (SagaMore)
	match ev:
		"wander":
			out = wander_loot(g)
			if s["wander"].has("boss"):
				g.unlock_lore("deep_" + String(s["wander"]["boss"]))
			s["wander"] = {}
			_stat(g, "behemoth")
			g.note("behemoth")
		"caravan":
			_cue(g, "caravan_raided" if s["caravan"].get("raid", true) else "caravan_saved")
			if s["caravan"].get("raid", true):
				for r in 3:   # an alliance's caravan raided while you are in truce with it: the truce breaks, a siege comes
					if Season.RIVALS[r]["name"] == s["caravan"].get("who", "") and in_truce(g, r):
						s["rivals"][r]["tlords"] = int(s["rivals"][r]["tlords"]) + 1
						s["war"]["truce"][r] = 0
						s["war"]["stance"][r] = "war"
						s["next"]["siege"] = mini(int(s["next"]["siege"]), _now(g))
				out = g.lord_loot(lv)
				for r in out:
					out[r] = int(out[r]) * 2
				out["relics"] = 10
			else:
				out = {"ichor": 40, "relics": 15, "sigils": 6, "grain": 400 * lv, "timber": 400 * lv, "h1": 1}
			s["caravan"] = {}
			_stat(g, "caravan")
			g.note("caravan")
		"siege":
			var r := int(s["siege"].get("r", 0))
			out = {"sigils": 6, "relics": 12, "faith": 300}
			if Season.is_phase(g.day, "ascension"):
				var dm := siege_prize(g)
				g.dominion["you"] = float(g.dominion["you"]) + dm
				g.dominion["r%d" % r] = maxf(0.0, float(g.dominion["r%d" % r]) - dm / 2.0)
				out["dominion"] = dm
			s["siege"] = {}
			s["rivals"][r]["broke"] = int(s["rivals"][r]["broke"]) + 1
			_cue(g, "siege_broken")
			_stat(g, "siege")
			g.note("siege")
		"vault":
			out = vault_loot(g, lv - VAULT_UP)
			for tb in Lore.TABLETS:
				if not g.codex.has(tb):
					g.unlock_lore(tb)
					break
			g.unlock_lore("vaults")
			_stat(g, "vault")
			g.note("vault")
			_stat(g, "ruin")
			g.note("ruin")
			var st: Dictionary = g.site_state(pb["camp"])
			st["alive"] = false
			st["respawn"] = g.RUIN_RESPAWN * VAULT_SHUT
			s["vaults"][String(pb["camp"])] = int(g.day)
	return SagaMore.loot(g, age_ev, out)


## Is this a Hollow lair, for every goal that asks for them (the event "hunt": Rites, missions, Labours, War Orders,
## sagas, Ember's vow, the Deed)? A lair of the map, and a Behemoth in its own lair or resting at another. Rival lords,
## ruins, Gates, caravans, sieges and vaults are not (they counted until 23 Dec 2026).
static func is_lair(pb: Dictionary) -> bool:
	var kind: String = pb.get("site_kind", "lair")
	return kind == "behemoth" or (kind == "lair" and not pb.has("event"))


## Every won battle: counts for sagas, Labours, oaths and Deeds that the plain events don't tell apart.
static func battle_won(g, pb: Dictionary) -> void:
	var kind: String = pb.get("site_kind", "lair")
	var lv := int(pb.get("level", 1))
	if pb.has("event"):
		pass
	elif kind == "ruin":
		_stat(g, "ruin")
		g.note("ruin")
	elif kind == "behemoth":
		_stat(g, "behemoth")
		g.note("behemoth")
	elif kind in ["gate", "heart"]:
		g.note("gate")
	if is_lair(pb):
		_stat(g, "hunt")
	if kind == "shrine" and not pb.has("event") and not blessing(g, String(pb.get("camp", ""))).is_empty():
		_cue(g, "blessing")
	if kind == "city":
		_stat(g, "lord_win")
		for r in 3:   # the alliances whose story is open count it (their lords; in a truce, a betrayal)
			var rs: Dictionary = g.saga["rivals"][r]
			if int(rs["start"]) > 0 and rs["end"] == "":
				rs["lords"] = int(rs["lords"]) + 1
	var led: String = pb.get("champion", "")
	if led == "" or not g.champs.has(led):
		return
	var c: Dictionary = g.champs[led]
	if c.get("oath", false):
		SagaMore.count_oath2(c, led, kind, lv)
		return
	var ok := false
	match oath_kind(led):
		"lead":
			ok = true
		"high":
			ok = kind == "behemoth" or (kind == "lair" and lv >= 8)
		"ruin":
			ok = kind == "ruin"
		"land":
			ok = kind in ["pass", "shrine", "gate", "heart"]
		"lord":
			ok = kind == "city"
	if ok:
		c["oath_n"] = mini(int(c.get("oath_n", 0)) + 1, int(OATHS[oath_kind(led)]["n"]))


static func oath_kind(id: String) -> String:
	return OATH_ORDER[UnitDefs.CHAMPIONS.keys().find(id) % OATH_ORDER.size()]


# ================================================================================================ the war

static func _tick_war(g) -> void:
	var s: Dictionary = g.saga
	var w: Dictionary = s["war"]
	var d := int(g.day)
	var now := _now(g)
	if d < WAR_DAY:
		return
	if int(w["news"]) < d and WAR_NEWS.has(d):
		w["news"] = d
		var news: Array = [WAR_NEWS[d]["text"]] + SagaText.WAR_ALT.get(d, [])
		var body := Lang.k(SagaText.pick(news, int(g.season) - 1), {"crown": CROWN})
		if d == WAR_DAY:   # the Covenant's own words
			body += "\n" + Lang.k(SagaText.rival_line(0, "war", int(g.season)))
			g.unlock_lore(SagaText.RIVAL_VOICE[0]["page"])
		g.send_mail(Lang.k("War council, day %d", d), body + "\n" + standings_k(g))
	if d > ASC_END:
		return
	if not w["declared"]:
		w["declared"] = true
		w["stance"] = ["war", "wary", "wary"]
		_cue(g, "war_declared")
		s["next"]["siege"] = now + 3 * 3600
	if not w["second"] and d >= SECOND_WAR_DAY:
		w["second"] = true
		if g.gates_held() >= 2:   # strong at the Gates: they would rather not fight you
			_offer_truce(g, 1)
		else:
			w["stance"][1] = "war"
			g.send_mail(Lang.k("War declared"), Lang.k("%s declares war on you. Their hosts will besiege what you hold too.", Season.RIVALS[1]["name"]) +
					"\n" + Lang.k(SagaText.rival_line(1, "war", int(g.season))))
			g.unlock_lore(SagaText.RIVAL_VOICE[1]["page"])
			_cue(g, "war_declared")
	for td in TRUCE_DAYS:
		if d >= td and not w["offers"].has(td) and d <= td + 1:
			w["offers"].append(td)
			var who := -1
			for i in 3:
				if w["stance"][i] == "war" and now >= int(w["truce"][i]):
					who = i
			if w["stance"][1] == "war" and now >= int(w["truce"][1]):
				who = 1   # the Drowned Moon would rather sign than fight
			if who < 0:
				who = 2
			_offer_truce(g, who)
	# sieges
	var sg: Dictionary = s["siege"]
	if not sg.is_empty():
		if not g.held(sg["site"]):
			s["siege"] = {}
		elif now >= int(sg["ends"]):
			g.sites[sg["site"]]["held"] = false
			var r := int(sg["r"])
			if Season.is_phase(g.day, "ascension"):
				g.dominion["r%d" % r] = float(g.dominion["r%d" % r]) + SIEGE_DOMINION
			s["siege"] = {}
			g._lost(sg["site"], Season.RIVALS[r]["name"])
			_cue(g, "siege_fallen")
	if s["siege"].is_empty() and d <= LAST_DAY and (now >= int(s["next"]["siege"]) or d == LAST_DAY and g.held("heart") and not w.get("last", false)):
		var last: bool = d == LAST_DAY and g.held("heart") and not w.get("last", false)
		s["next"]["siege"] = now + SIEGE_EVERY
		var r2 := raider(g, true)
		var target := "heart" if last else _siege_target(g)
		if r2 >= 0 and target != "":
			if last:
				w["last"] = true
			var ends: int = now + SIEGE_SECS
			if last:
				ends = now + maxi(3600, int(g.DAY_LENGTH - g._day_t) - 60)
			s["siege"] = {"site": target, "r": r2, "ends": ends, "last": last}
			g.send_mail(Lang.k("Siege!"), Lang.k("%s besieges a place you hold. Send a march to break the siege within %d [hour|hours], or it falls to them.",
					[Season.RIVALS[r2]["name"], int(ceil((ends - now) / 3600.0))]) + "\n" + Lang.k(SagaText.rival_line(r2, "siege", _stat_n(g, SagaText.RIVAL_VOICE[r2]["page"]))))   # each leader's own turn: two sieges by one of them on a day read alike
			_stat(g, SagaText.RIVAL_VOICE[r2]["page"])
			_stat(g, "sieges_seen")
			_cue(g, "last_night" if last else "siege_start")
			g.unlock_lore(SagaText.RIVAL_VOICE[r2]["page"])
			if g.has_signal("site_lost"):
				g.site_lost.emit(target, Lang.f("Besieged by: %s.", Season.RIVALS[r2]["name"]))


static func _siege_target(g) -> String:
	var pool: Array = []
	var asc := Season.is_phase(g.day, "ascension")
	for id in g.sites:
		if not g.sites[id].get("held", false):
			continue
		var sid := String(id)
		if asc and (sid.begins_with("gate") or sid == "heart") or not asc and (sid.begins_with("pass") or sid.begins_with("shrine")):
			pool.append(sid)
	if pool.is_empty():
		for id in g.sites:
			if g.sites[id].get("held", false):
				pool.append(String(id))
	return "" if pool.is_empty() else pool[randi() % pool.size()]


## The alliance that strikes now (weighted: at war 3, wary 1, in truce never); -1 = none. `war_only`: sieges.
static func raider(g, war_only := false) -> int:
	var w: Dictionary = g.saga["war"]
	var pool: Array = []
	for i in 3:
		if _now(g) < int(w["truce"][i]) or w["stance"][i] == "ally":
			continue
		var st: String = w["stance"][i]
		if war_only:
			if st == "war":
				pool.append(i)
		else:
			for k in ((4 if i == 0 else 3) if st == "war" else 1):   # the Covenant strikes the most
				pool.append(i)
	return -1 if pool.is_empty() else pool[randi() % pool.size()]


static func _offer_truce(g, r: int) -> void:
	var lv: int = maxi(1, g.level("sanctum"))
	# measured (pacing_sim, day 44, Sanctum 24): grain 8-11k (upkeep eats it), Timber 360k, Stone 53k: the price is
	# mostly Timber and Stone, a real cost but one a player can pay
	var cost := {"grain": 200 * lv, "timber": 2000 * lv, "stone": 800 * lv}
	var m: Dictionary = g.send_mail(Lang.k("A truce offered"), Lang.k("%s offers a truce: for %d hours they will not storm, besiege or take anything of yours. Their price: %s. The offer stands until the day ends.",
			[Season.RIVALS[r]["name"], TRUCE_SECS / 3600, _cost_k(cost)]) + "\n" + Lang.k(SagaText.rival_line(r, "truce", int(g.day) / 4)))
	g.unlock_lore(SagaText.RIVAL_VOICE[r]["page"])
	m["kind"] = "truce"
	_cue(g, "truce")
	_rival_start(g, r)
	m["truce"] = {"r": r, "cost": cost, "day": int(g.day), "answer": ""}


static func _cost_k(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in ["grain", "timber", "stone"]:
		if cost.has(k):
			parts.append(Lang.k("%d %s", [int(cost[k]), k]))   # (was English in the letter in every language)
	return ", ".join(parts)


## Answers a truce letter: "" when done, else why not.
static func answer_truce(g, m: Dictionary, accept: bool) -> String:
	var t: Dictionary = m.get("truce", {})
	if t.is_empty() or t["answer"] != "":
		return "Already answered."
	if int(t["day"]) != int(g.day):
		return "The offer has run out."
	if accept:
		if not g.spend(t["cost"], 1, "spent truce"):
			return "Not enough resources"
		var w: Dictionary = g.saga["war"]
		w["truce"][int(t["r"])] = _now(g) + TRUCE_SECS
		g.saga["rivals"][int(t["r"])]["truce"] = true
		if not g.saga["siege"].is_empty() and int(g.saga["siege"]["r"]) == int(t["r"]):
			g.saga["siege"] = {}
	t["answer"] = "yes" if accept else "no"
	m["read"] = true
	g.changed.emit()
	return ""


static func in_truce(g, r: int) -> bool:
	return _now(g) < int(g.saga["war"]["truce"][r])


static func standings_k(g) -> String:
	var rows := PackedStringArray([Lang.k("You: %d", int(g.dominion["you"]))])
	for i in Season.RIVALS.size():
		rows.append(Lang.k("%s: %d", [Season.RIVALS[i]["name"], int(g.dominion["r%d" % i])]))
	return "   ·   ".join(rows)


## The end of Ascension: the Godwell Crown goes to whoever holds the Heart (an alliance at war with you when you don't).
static func crown(g) -> void:
	var s: Dictionary = g.saga
	if s["crown"] != "":
		return
	g.unlock_lore("crown")
	if g.held("heart"):
		s["crown"] = "you"
		g.dominion["you"] = float(g.dominion["you"]) + CROWN
		_stat(g, "crown")
	else:
		var r := 0
		for i in 3:
			if s["war"]["stance"][i] == "war":
				r = i
				break
		s["crown"] = "r%d" % r
		g.dominion["r%d" % r] = float(g.dominion["r%d" % r]) + CROWN


static func crown_text(g) -> String:
	var c: String = g.saga["crown"]
	if c == "":
		return ""
	if c == "you":
		return Lang.f("You held the Heart through the Last Night: the Godwell Crown is yours (+%d Dominion).", CROWN)
	return Lang.f("%s wore the Godwell Crown (+%d Dominion).", [Season.RIVALS[int(c.trim_prefix("r"))]["name"], CROWN])


## The war in the Season panel.
static func season_lines(g) -> Array:
	var out: Array = []
	var w: Dictionary = g.saga["war"]
	if not w["declared"]:
		if int(g.day) >= 30:
			out.append(Lang.f("On day %d the rival alliances choose sides: expect war, sieges and truce offers.", WAR_DAY))
		return out
	var rows := PackedStringArray()
	for i in 3:
		var st: String = "in truce" if in_truce(g, i) else {"war": "at war with you", "wary": "watching you", "ally": "allied with you"}.get(w["stance"][i], "watching you")
		rows.append(Lang.f("%s: %s", [Season.RIVALS[i]["name"], Lang.t(st)]))
	out.append("   ·   ".join(rows))
	var sg: Dictionary = g.saga["siege"]
	if not sg.is_empty():
		out.append(Lang.f("Siege: %s besieges one of your places. %d h left to break it.", [Season.RIVALS[int(sg["r"])]["name"],
				int(ceil((int(sg["ends"]) - _now(g)) / 3600.0))]))
	if int(g.day) <= LAST_DAY:
		out.append(Lang.f("The Godwell Crown: whoever holds the Heart when day %d ends gains %d Dominion.", [LAST_DAY, CROWN]))
	var ct := crown_text(g)
	if ct != "":
		out.append(ct)
	return out


# ================================================================================================ quests: the lists

static func _check(g, d: Dictionary, n: int) -> int:
	if d.has("state"):
		match d["state"]:
			"gates":
				return g.gates_held()
	if d.has("st"):
		match d["st"]:
			"stage":
				return g.stage()
			"sanctum":
				return g.level("sanctum")
			"gates":
				return g.gates_held()
	return n


## Counts an event for the saga, the Labours, War Orders.
static func note(g, event: String, n: int) -> void:
	var s: Dictionary = g.saga
	if s.is_empty():
		return
	SagaMore.note(g, event, n)
	var ch := _chain(g)
	if not ch.is_empty():
		var step: Dictionary = chain_def(g)["steps"][int(ch["step"])]
		if step.get("ev", "") == event:
			ch["n"] = mini(int(step["n"]), int(ch["n"]) + n)
	for q in s["weekly"]:
		if q["id"] == event and not q["claimed"]:
			q["n"] = mini(int(q["goal"]), int(q["n"]) + n)
	for q in s["orders"]:
		if ORDERS[q["id"]].get("ev", "") == event and not q["claimed"]:
			var was := int(q["n"])
			q["n"] = mini(int(q["goal"]), int(q["n"]) + n)
			if was < int(q["goal"]) and int(q["n"]) >= int(q["goal"]):
				_cue(g, "order_done")


static func _chain(g) -> Dictionary:
	if not CHAINS.has(g.domain):
		return {}
	var c: Dictionary = g.saga["chain"]
	var key := chain_key(g)
	if not c.has(key):
		c[key] = {"step": 0, "n": 0}
	var ch: Dictionary = c[key]
	return {} if int(ch["step"]) >= 8 else ch


## The saga the god tells now: its first ("ember"), or once that is finished its second ("ember_2").
static func chain_key(g) -> String:
	var dm := String(g.domain)
	if int(g.saga["chain"].get(dm, {}).get("step", 0)) >= 8 and SagaTwo.CHAINS.has(dm):
		return dm + "_2"
	return dm


static func chain_of(key: String) -> Dictionary:
	if key.ends_with("_2"):
		return SagaTwo.CHAINS.get(key.trim_suffix("_2"), {})
	return CHAINS.get(key, {})


static func chain_def(g) -> Dictionary:
	return chain_of(chain_key(g))


## A banner you may fly: the Deeds' and the second sagas'.
static func banner_won(g, id: String) -> bool:
	if id.begins_with("vow_"):
		return SagaMore.banner_won(g, id)
	if Missions.BANNER_COL.has(id):
		return Missions.banner_won(g, id)
	for dm in SagaTwo.CHAINS:
		if SagaTwo.CHAINS[dm]["banner"] == id:
			return int(g.saga["chain"].get(dm + "_2", {}).get("step", 0)) >= 8
	for d in DEEDS:
		if DEEDS[d].get("banner", "") == id:
			return g.saga["deeds"].has(d)
	return false


static func _roll_weekly(g) -> void:
	var s: Dictionary = g.saga
	var wk := (int(g.day) - 1) / 7
	if int(s["weekly_week"]) == wk:
		return
	s["weekly_week"] = wk
	s["weekly_bonus"] = false
	var ids: Array = []
	for id in WEEKLY:
		var d: Dictionary = WEEKLY[id]
		if int(d.get("stage", 0)) > g.stage() or int(d.get("day", 0)) > int(g.day):
			continue
		ids.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("labours%d:%d" % [g.season, wk])
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	s["weekly"] = []
	for id in ids.slice(0, WEEKLY_N):
		s["weekly"].append({"id": id, "n": 0, "goal": weekly_goal(g, id), "claimed": false})


static func weekly_goal(g, id: String) -> int:
	return int(round(int(WEEKLY[id]["goal"]) * (1.0 + 0.5 * g.stage())))


## A save from before 23 Dec 2026, when lords and Gates counted as Hollow lairs: the Rite, Orders and Labour drawn then
## ask for no more lairs than one drawn now (what was counted stays).
static func ease_hunts(g) -> void:
	for q in g.rites:
		if q["id"] == "hunt":
			q["goal"] = mini(int(q["goal"]), Rites.goal("hunt", g.stage()))
	for q in g.saga["orders"]:
		if q["id"] == "hunt":
			q["goal"] = mini(int(q["goal"]), int(ORDERS["hunt"]["goal"]))
	for q in g.saga["weekly"]:
		if q["id"] == "hunt":
			q["goal"] = mini(int(q["goal"]), weekly_goal(g, "hunt"))


static func _roll_orders(g) -> void:
	var s: Dictionary = g.saga
	var d := int(g.day)
	if d < WAR_DAY or d > LAST_DAY or int(s["orders_day"]) == d:
		if d > LAST_DAY:
			s["orders"] = []
		return
	s["orders_day"] = d
	s["orders_bonus"] = false
	var asc := Season.is_phase(d, "ascension")
	var ids: Array = []
	for id in ORDERS:
		if ORDERS[id].get("asc", false) and not asc:
			continue
		ids.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("orders%d:%d" % [g.season, d])
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	s["orders"] = []
	for id in ids.slice(0, ORDERS_PER_DAY):
		s["orders"].append({"id": id, "n": 0, "goal": int(ORDERS[id]["goal"]), "claimed": false})


## Dominion as a prize: at least `least`, or this share of the leading rival's (a Keeper far behind can still close in).
static func dominion_prize(g, least: int, share: float) -> int:
	var top := 0.0
	for i in 3:
		top = maxf(top, float(g.dominion["r%d" % i]))
	return maxi(least, int(top * share))


## Dominion for breaking a siege in Ascension (Tide's Wavecaller adds a share, 22 Dec 2026).
static func siege_prize(g) -> int:
	return int(dominion_prize(g, SIEGE_DOMINION, SIEGE_SHARE) * (1.0 + g.av("wavecaller", 2)))


static func order_reward(g) -> Dictionary:
	if Season.is_phase(g.day, "ascension"):
		return {"dominion": dominion_prize(g, ORDER_DOMINION, ORDER_SHARE), "sigils": 3}
	return {"faith": 500, "sigils": 4, "relics": 6}


static func chain_reward(step: int) -> Dictionary:
	var r := {"sigils": 4 + 2 * step, "relics": 6 + 3 * step, "ichor": 10 + 5 * step}
	if step % 3 == 0:
		r["h1"] = 1
	if step == 8:
		r = {"sigils": 40, "relics": 40, "ichor": 150, "h8": 1}
	return r


## The rows of a tab of the Rites panel: [{key, text, n, goal, claimed, reward, note}].
static func rows(g, tab: String) -> Array:
	var out: Array = []
	match tab:
		"orders":
			_roll_orders(g)
			for i in g.saga["orders"].size():
				var q: Dictionary = g.saga["orders"][i]
				var d: Dictionary = ORDERS[q["id"]]
				out.append({"key": "order:%d" % i, "text": Lang.f(d["text"], int(q["goal"])), "n": _check(g, d, int(q["n"])),
						"goal": int(q["goal"]), "claimed": q["claimed"], "reward": order_reward(g)})
			if not out.is_empty():
				out.append({"key": "orders_all", "text": Lang.t("All three War Orders"), "n": out.filter(func(r): return r["claimed"]).size(),
						"goal": out.size(), "claimed": g.saga["orders_bonus"], "reward": {"ichor": 30, "h1": 1}})
		"weekly":
			_roll_weekly(g)
			for i in g.saga["weekly"].size():
				var q: Dictionary = g.saga["weekly"][i]
				out.append({"key": "week:%d" % i, "text": Lang.f(WEEKLY[q["id"]]["text"], int(q["goal"])), "n": int(q["n"]),
						"goal": int(q["goal"]), "claimed": q["claimed"], "reward": WEEKLY_REWARD})
			out.append({"key": "week_all", "text": Lang.t("All four Labours of the week"), "n": out.filter(func(r): return r["claimed"]).size(),
					"goal": out.size(), "claimed": g.saga["weekly_bonus"], "reward": WEEKLY_ALL})
		"saga":
			if not CHAINS.has(g.domain):
				return out
			var c: Dictionary = chain_def(g)
			var ch: Dictionary = g.saga["chain"].get(chain_key(g), {"step": 0, "n": 0})
			for i in 8:
				var stp: Dictionary = c["steps"][i]
				var done: bool = i < int(ch["step"])
				if i > int(ch["step"]):
					out.append({"key": "", "text": Lang.f("Step %d: still hidden", i + 1), "n": 0, "goal": 1, "claimed": false,
							"reward": {}, "locked": true})
					continue
				var wait := ""
				if not done and stp.get("ev", "") == "behemoth" and int(ch["n"]) < int(stp["n"]) and g.behemoth_down():
					wait = " " + Lang.f("(Today's Behemoth is slain. The next one rises tomorrow, in %s.)", Season.clock(g.to_tomorrow()))
				out.append({"key": "saga:%d" % i, "text": Lang.f("Step %d: %s", [i + 1, Lang.t(stp["text"])]) + wait,
						"n": int(stp["n"]) if done else _check(g, stp, int(ch["n"])), "goal": int(stp["n"]), "claimed": done,
						"reward": chain_reward(i + 1)})
		"oaths":
			for id in g.champs:
				var cc: Dictionary = g.champs[id]
				var o: Dictionary = OATHS[oath_kind(id)]
				out.append({"key": "oath:" + id, "text": Lang.f(o["text"], [UnitDefs.CHAMPIONS[id]["name"], int(o["n"])]) + " " +
						Lang.t("Kept: +5% health and damage for good."), "n": int(cc.get("oath_n", 0)), "goal": int(o["n"]),
						"claimed": cc.get("oath", false), "reward": OATH_REWARD})
			out.append_array(SagaMore.oath_rows(g))
		"deeds":
			for id in DEEDS:
				var dd: Dictionary = DEEDS[id]
				var rw := DEED_REWARD.duplicate()
				out.append({"key": "deed:" + id, "text": Lang.f("%s  -  title: %s", [Lang.f(dd["text"], int(dd["n"])), Lang.t(dd["title"])]) +
						(("  ·  " + Lang.f("banner: %s", Lang.t(_banner_name(dd["banner"])))) if dd.has("banner") else ""),
						"n": mini(int(dd["n"]), deed_count(g, id)), "goal": int(dd["n"]), "claimed": g.saga["deeds"].has(id), "reward": rw})
	return out


static func _banner_name(id: String) -> String:
	for b in BANNERS + SagaTwo.BANNERS + SagaMore.BANNERS:
		if b[0] == id:
			return b[1]
	return id


static func deed_count(g, id: String) -> int:
	var dd: Dictionary = DEEDS[id]
	var st: Dictionary = g.saga["stats"]
	match dd["stat"]:
		"stars":
			var n := 0
			for c in g.champs:
				if int(g.champs[c]["stars"]) >= 5:
					n += 1
			return maxi(n, int(st.get("stars", 0)))
		"sets":
			var n2 := 0
			for c in g.champs:
				if Champions.set_tier(g.champs[c]) >= 3:
					n2 += 1
			return maxi(n2, int(st.get("sets", 0)))
		"oaths":
			var n3 := 0
			for c in g.champs:
				if g.champs[c].get("oath", false):
					n3 += 1
			return n3
	return int(st.get(dd["stat"], 0))


## How many rows wait to be claimed (the Daily Rites button counts them; no text is made here, it runs every frame).
static func ready(g) -> int:
	if not open(g):
		return 0
	var s: Dictionary = g.saga
	var k := 0
	_roll_orders(g)
	_roll_weekly(g)
	for q in s["orders"]:
		if not q["claimed"] and _check(g, ORDERS[q["id"]], int(q["n"])) >= int(q["goal"]):
			k += 1
	if not s["orders"].is_empty() and not s["orders_bonus"] and s["orders"].all(func(q): return q["claimed"]):
		k += 1
	for q in s["weekly"]:
		if not q["claimed"] and int(q["n"]) >= int(q["goal"]):
			k += 1
	if not s["weekly"].is_empty() and not s["weekly_bonus"] and s["weekly"].all(func(q): return q["claimed"]):
		k += 1
	var ch := _chain(g)
	if not ch.is_empty():
		var stp: Dictionary = chain_def(g)["steps"][int(ch["step"])]
		if _check(g, stp, int(ch["n"])) >= int(stp["n"]):
			k += 1
	for id in g.champs:
		if not g.champs[id].get("oath", false) and int(g.champs[id].get("oath_n", 0)) >= int(OATHS[oath_kind(id)]["n"]):
			k += 1
	for id in DEEDS:
		if not s["deeds"].has(id) and deed_count(g, id) >= int(DEEDS[id]["n"]):
			k += 1
	return k + SagaMore.oaths_ready(g)


static func tabs(g) -> Array:
	if not open(g):
		return []
	var t: Array = []
	if int(g.day) >= WAR_DAY and int(g.day) <= LAST_DAY:
		t.append("orders")
	t += ["weekly", "saga", "oaths", "deeds"]
	return t


## Claims a row: the loot ({} when it can't be claimed yet).
static func claim(g, key: String) -> Dictionary:
	if key == "":
		return {}
	var s: Dictionary = g.saga
	var tab := key.get_slice(":", 0)
	var arg := key.get_slice(":", 1) if key.contains(":") else ""
	var got := {}
	match tab:
		"order":
			var q: Dictionary = s["orders"][int(arg)]
			if q["claimed"] or _check(g, ORDERS[q["id"]], int(q["n"])) < int(q["goal"]):
				return {}
			q["claimed"] = true
			got = order_reward(g)
		"orders_all":
			if s["orders_bonus"] or s["orders"].is_empty() or not s["orders"].all(func(q): return q["claimed"]):
				return {}
			s["orders_bonus"] = true
			got = {"ichor": 30, "h1": 1}
		"week":
			var q2: Dictionary = s["weekly"][int(arg)]
			if q2["claimed"] or int(q2["n"]) < int(q2["goal"]):
				return {}
			q2["claimed"] = true
			got = WEEKLY_REWARD.duplicate()
		"week_all":
			if s["weekly_bonus"] or not s["weekly"].all(func(q): return q["claimed"]):
				return {}
			s["weekly_bonus"] = true
			got = WEEKLY_ALL.duplicate()
		"saga":
			var ch := _chain(g)
			if ch.is_empty() or int(arg) != int(ch["step"]):
				return {}
			var ckey := chain_key(g)
			var c: Dictionary = chain_of(ckey)
			var stp: Dictionary = c["steps"][int(ch["step"])]
			if _check(g, stp, int(ch["n"])) < int(stp["n"]):
				return {}
			ch["step"] = int(ch["step"]) + 1
			ch["n"] = 0
			got = chain_reward(int(ch["step"]))
			if int(ch["step"]) < 8:
				_cue(g, "saga_step")
			if int(ch["step"]) >= 8 and ckey.ends_with("_2"):   # the second saga's end: a gift, a title, a banner
				if not g.titles.has(c["title"]):
					g.titles.append(c["title"])
				for k2 in SagaTwo.END_REWARD:
					got[k2] = int(got.get(k2, 0)) + int(SagaTwo.END_REWARD[k2])
				_stat(g, "sagas")
				_cue(g, "saga2_end")
				g.send_mail(Lang.k("%s is told", c["name"]), Lang.k(c["end"]) + "\n" + Lang.k("Your god's second saga is finished. %s. A new title, a banner of your own (%s), and a gift for every Age to come: %s.",
						[c["title"], _banner_name(c["banner"]), c["gift_text"]]))
			elif int(ch["step"]) >= 8:   # the saga's end: a gift for every Age, a title, a Codex page
				if not g.titles.has(c["title"]):
					g.titles.append(c["title"])
				g.unlock_lore(c["page"])
				_stat(g, "sagas")
				_cue(g, "saga_end")
				g.send_mail(Lang.k("%s is told", c["name"]), Lang.k(c["end"]) + "\n" + Lang.k("Your god's saga is finished. %s. A new title, a Codex page, and a gift for every Age to come: %s.",
						[c["title"], c["gift_text"]]))
				if SagaTwo.CHAINS.has(String(g.domain)):
					g.send_mail(Lang.k("A second saga"), Lang.k("%s has another story to tell: %s. It waits in the Saga tab of the Daily Rites.",
							[g.god_name(), SagaTwo.CHAINS[g.domain]["name"]]))
		"oath":
			var c2: Dictionary = g.champs.get(arg, {})
			if c2.is_empty() or c2.get("oath", false) or int(c2.get("oath_n", 0)) < int(OATHS[oath_kind(arg)]["n"]):
				return {}
			c2["oath"] = true
			_cue(g, "oath_kept")
			got = OATH_REWARD.duplicate()
			if SagaText.OATH_LETTERS.has(arg):
				g.send_mail(Lang.k("An oath kept: %s", UnitDefs.CHAMPIONS[arg]["name"]), Lang.k(SagaText.OATH_LETTERS[arg]["kept"]))
			SagaMore.swear_oath2(g, arg)
		"oath2":
			got = SagaMore.claim_oath2(g, arg)
		"deed":
			if s["deeds"].has(arg) or deed_count(g, arg) < int(DEEDS[arg]["n"]):
				return {}
			s["deeds"].append(arg)
			_cue(g, "deed")
			if not g.titles.has(DEEDS[arg]["title"]):
				g.titles.append(DEEDS[arg]["title"])
			got = DEED_REWARD.duplicate()
	give(g, got)
	return got


## Adds loot that may hold Dominion.
static func give(g, loot: Dictionary) -> void:
	var l := loot.duplicate()
	if l.has("dominion"):
		g.dominion["you"] = float(g.dominion["you"]) + float(l["dominion"])
		l.erase("dominion")
	if not l.is_empty():
		g.add(l, "saga")
	else:
		g.changed.emit()


## Claims everything ready (the computer player of the probes does).
static func claim_all(g) -> int:
	var k := 0
	for tab in tabs(g):
		var again := true
		while again:
			again = false
			for r in rows(g, tab):
				if r["key"] != "" and not r["claimed"] and int(r["n"]) >= int(r["goal"]) and not claim(g, r["key"]).is_empty():
					k += 1
					again = tab == "saga"
	return k


# ================================================================================================ carry-over

static func _tick_keeper(g) -> void:
	var s: Dictionary = g.saga
	var lv: int = g.keeper_level()
	if lv <= int(s["keeper_paid"]):
		return
	var got := {}
	for l in range(int(s["keeper_paid"]) + 1, lv + 1):
		got["ichor"] = int(got.get("ichor", 0)) + 5 + l
		if l % KEEPER_SIGIL_EVERY == 0:
			got["sigils"] = int(got.get("sigils", 0)) + 10
			got["h1"] = int(got.get("h1", 0)) + 1
	s["keeper_paid"] = lv
	g.send_mail(Lang.k("Keeper level %d", lv), Lang.k("The island knows your name a little better. A gift for every Keeper level reached."), got)
	_cue(g, "keeper")


static func _tick_deeds(g) -> void:
	var st: Dictionary = g.saga["stats"]
	for c in g.champs:   # an oath letter as each champion swears (one a minute, so an old save is not flooded)
		var told: Array = g.saga["oaths_told"]
		if not told.has(c) and SagaText.OATH_LETTERS.has(c):
			told.append(c)
			if not g.champs[c].get("oath", false):
				g.send_mail(Lang.k("An oath sworn: %s", UnitDefs.CHAMPIONS[c]["name"]), Lang.k(SagaText.OATH_LETTERS[c]["start"], int(OATHS[oath_kind(c)]["n"])))
				_cue(g, "oath")
			break
	var stars := 0
	var sets := 0
	for c in g.champs:
		if int(g.champs[c]["stars"]) >= 5:
			stars += 1
		if Champions.set_tier(g.champs[c]) >= 3:
			sets += 1
	st["stars"] = maxi(int(st.get("stars", 0)), stars)
	st["sets"] = maxi(int(st.get("sets", 0)), sets)


## The Age has ended (Game._end_season).
static func age_end(g, _rank: int) -> void:
	_stat(g, "ages")


# ================================================================================================ the alliances' stories

## An alliance's story begins when it goes to war with you or bargains with you (a truce offer).
static func _rival_start(g, r: int) -> void:
	var rs: Dictionary = g.saga["rivals"][r]
	if int(rs["start"]) > 0 or int(g.day) >= SagaTwo.RIVAL_END:   # on the last day there is no story left to tell
		return
	rs["start"] = int(g.day)
	_rival_letter(g, r, 0)


static func _rival_letter(g, r: int, ch: int) -> void:
	var rs: Dictionary = g.saga["rivals"][r]
	var st: Dictionary = SagaTwo.RIVAL_SAGA[r]
	rs["ch"] = ch + 1
	g.send_mail(Lang.k("%s, part %d", [st["name"], ch + 1]), Lang.k(st["ch"][ch]))
	g.unlock_lore(SagaText.RIVAL_VOICE[r]["page"])


## Each alliance's story: a letter every RIVAL_DAYS days, then its ending by what you did.
static func _tick_rivals(g) -> void:
	var s: Dictionary = g.saga
	var d := int(g.day)
	for r in 3:
		var rs: Dictionary = s["rivals"][r]
		if int(rs["start"]) == 0 and s["war"]["stance"][r] == "war":
			_rival_start(g, r)
		if int(rs["start"]) == 0 or rs["end"] != "":
			continue
		var ch := int(rs["ch"])
		if d >= SagaTwo.RIVAL_END:   # the story ends with the war (an earlier end let an alliance stop the war: Sanctum 25 two days early)
			_rival_end(g, r)
		elif ch < rival_parts(int(rs["start"])) and d >= int(rs["start"]) + ch * rival_gap(int(rs["start"])):
			_rival_letter(g, r, ch)


## A story that starts late is told faster (22 Dec 2026; one that began on day 52 got one letter, then its end on day
## 55): the letters every RIVAL_DAYS days, closer together when fewer days are left (2 or 1), and with only one or two
## days left the last letters are left out; the end letter always comes on day RIVAL_END.
static func rival_gap(start: int) -> int:
	return clampi((SagaTwo.RIVAL_END - start) / RIVAL_STEPS, 1, SagaTwo.RIVAL_DAYS)


static func rival_parts(start: int) -> int:
	return clampi(SagaTwo.RIVAL_END - start, 0, RIVAL_STEPS)


const RIVAL_STEPS := 3


static func rival_ending(g, r: int) -> String:
	var rs: Dictionary = g.saga["rivals"][r]
	if rs["truce"] and int(rs["tlords"]) >= 1:   # raided its caravan during its truce
		return "betray"
	if rs["truce"]:
		return "ally"
	if int(rs["broke"]) >= 2:
		return "defeat"
	return "triumph"


static func _rival_end(g, r: int) -> void:
	var s: Dictionary = g.saga
	var rs: Dictionary = s["rivals"][r]
	var how := rival_ending(g, r)
	rs["end"] = how
	var st: Dictionary = SagaTwo.RIVAL_SAGA[r]
	var loot: Dictionary = SagaTwo.RIVAL_REWARD[how].duplicate()
	match how:
		"defeat":
			var k := "r%d" % r
			var dm := float(g.dominion.get(k, 0.0)) * 0.05   # a twentieth of their Dominion is yours
			g.dominion[k] = float(g.dominion[k]) - dm
			loot["dominion"] = int(dm)
	var note := String(SagaTwo.RIVAL_NOTE[how])
	var body := Lang.k(st[how]) + ("\n" + Lang.k(note) if note != "" else "")
	var m: Dictionary = g.send_mail(Lang.k("%s: the end", st["name"]), body)
	if not loot.is_empty():
		var dom := int(loot.get("dominion", 0))
		loot.erase("dominion")
		if dom > 0:
			g.dominion["you"] = float(g.dominion["you"]) + dom
		m["loot"] = loot
		m["claimed"] = loot.is_empty()
	_stat(g, "rival_" + how)
	_cue(g, "saga_end" if how in ["ally", "defeat"] else "war_declared")
