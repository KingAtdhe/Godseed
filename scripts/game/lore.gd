class_name Lore
## The Codex (GDD "World and lore"): lore pages that unlock in the Pantheon as you play. The myth and your own god
## from the start; the other gods when a champion of theirs serves you or you choose them in a later Age; each
## kind of Hollow the first time you beat it; the ruin tablets one by one as you clear ruins; the Godwell when you
## first break through a Pass. Game.codex holds the unlocked ids (it carries over between Ages).

const GROUPS := ["The myth", "The gods", "The Hollow", "Ruin tablets"]
const PAGES := {
	"maker": {"group": "The myth", "title": "Vael the Maker",
			"text": "Before the gods we know, there was one. The world of Vael was his body: the mountains his bones, " +
			"the rivers his veins, the island his open hand. He made the five younger gods to tend it."},
	"sundering": {"group": "The myth", "title": "The Sundering",
			"text": "The five grew hungry for the Maker's power and killed him together. Then they turned on each " +
			"other. Their war burned for a hundred years, and when it ended, none of them was left alive."},
	"seeds": {"group": "The myth", "title": "The seeds",
			"text": "As each god died, its power hardened into seeds that scattered over the land and slept. " +
			"A thousand years later they are waking, and each one chooses a ruler to carry it."},
	"keepers": {"group": "The myth", "title": "The Age of Keepers",
			"text": "Those the seeds choose are called Keepers. A Keeper whose god drinks from the Godwell becomes the " +
			"new Maker for one Age. Then the Godwell sleeps, and the race begins again."},
	"godwell": {"group": "The myth", "title": "The Godwell",
			"text": "The Maker's heart sank into the earth at the centre of the island and became the Godwell. Six " +
			"Gates ring it. Whoever holds the Heart when Ascension ends shapes the next Age."},
	"god_ember": {"group": "The gods", "title": "Kharzul, the Burning Hand",
			"text": "The smith of the five, who forged the others' weapons and then turned them on their makers. " +
			"His seed is warm to the touch and hums like a bellows. He rewards those who strike first."},
	"god_tide": {"group": "The gods", "title": "Merrowen, the Drowned Crown",
			"text": "Queen of every shore, she drowned in her own flood on the last day of the war. Her seed is cold " +
			"and salt-bright. Her Keepers travel fast and fight from far away."},
	"god_verdant": {"group": "The gods", "title": "Sylvara, Mother of Roots",
			"text": "She grew the forests over the Maker's bones and wept when they burned. Her seed sprouts wherever " +
			"it rests. Her Keepers heal, harvest and outlast."},
	"god_umbra": {"group": "The gods", "title": "Nocthis, the Last Whisper",
			"text": "The keeper of secrets, who knew the Maker could die before anyone else. His seed casts no " +
			"shadow. His Keepers ambush, scout and call back the fallen."},
	"god_aurum": {"group": "The gods", "title": "Solenne, the Lawgiver",
			"text": "She wrote the laws the others broke, and she was the last to fall. Her seed shines like noon. " +
			"Her Keepers hold the line and lift everyone around them."},
	"hollow": {"group": "The Hollow", "title": "The Hollow",
			"text": "When the Maker died, his dreams rotted into the Hollow: husks of stone and shadow that hunger " +
			"for divine power. Growing gods draw them, and once an Age they rise as the Hollow Tide."},
	"Husk": {"group": "The Hollow", "title": "Husks",
			"text": "The commonest Hollow: a shell of stone with nothing inside but hunger. Alone they are weak; they " +
			"are never alone."},
	"Stonegrub": {"group": "The Hollow", "title": "Stonegrubs",
			"text": "Slow burrowers that eat through rock and carry the stone in their bellies. Beat one and its " +
			"hoard is yours."},
	"Rotwing": {"group": "The Hollow", "title": "Rotwings",
			"text": "Fliers of the Heartlands that dive on archers first. Some say they were the Maker's dreams of " +
			"birds."},
	"HollowKnight": {"group": "The Hollow", "title": "Hollow Knights",
			"text": "Armour with no one inside, still keeping the oaths of a war a thousand years old."},
	"Dreamweaver": {"group": "The Hollow", "title": "Dreamweavers",
			"text": "They hang back and spin the other Hollow back together. Kill them first."},
	"PassGuardian": {"group": "The Hollow", "title": "The Pass Guardians",
			"text": "Giants grown into the mountain walls, set to hold the Passes. Nobody set them there; the " +
			"Maker dreamed that the inner lands should stay closed."},
	"Tidelord": {"group": "The Hollow", "title": "The Tidelord",
			"text": "The shrine-keeper of the inner ring, wearing the drowned crowns of every Keeper it has beaten."},
	"Ashmaw": {"group": "The Hollow", "title": "Ashmaw, Behemoth",
			"text": "A furnace that walks. It ate a forge-city of Kharzul's and has burned ever since."},
	"DrownedChoir": {"group": "The Hollow", "title": "The Drowned Choir, Behemoth",
			"text": "A hundred voices singing under one shell of coral. The song makes soldiers drop their weapons."},
	"Rotroot": {"group": "The Hollow", "title": "Rotroot, Behemoth",
			"text": "A forest of Sylvara's that died standing and got up again."},
	"BoneBell": {"group": "The Hollow", "title": "The Bone Bell, Behemoth",
			"text": "Each time it tolls, something that was dead remembers how to move."},
	"GildedTyrant": {"group": "The Hollow", "title": "The Gilded Tyrant, Behemoth",
			"text": "A statue of Solenne that the Hollow filled. It still hands down judgements; none of them fair."},
	"tablet1": {"group": "Ruin tablets", "title": "First tablet: the oath",
			"text": "“We five swore to tend the Maker's body as he tended us. Kharzul swore first. Kharzul broke it " +
			"first.”"},
	"tablet2": {"group": "Ruin tablets", "title": "Second tablet: the knife",
			"text": "“The knife was forged in the Burning Hand, cooled in the Drowned Crown's sea, hidden in the Mother's " +
			"roots, carried in the Last Whisper's shadow and blessed by the Lawgiver's light.”"},
	"tablet3": {"group": "Ruin tablets", "title": "Third tablet: the heart",
			"text": "“His heart did not die. It fell, and where it fell the ground opened, and the ground has not " +
			"closed since.”"},
	"tablet4": {"group": "Ruin tablets", "title": "Fourth tablet: the dreams",
			"text": "“The Maker dreamed while he died, and his dreams did not stop when he did. They walk now. They " +
			"want back what was taken.”"},
	"tablet5": {"group": "Ruin tablets", "title": "Fifth tablet: the last god",
			"text": "“Solenne fell last. With her last breath she wrote a law the world still keeps: no god shall " +
			"rule Vael for longer than one Age.”"},
	"tablet6": {"group": "Ruin tablets", "title": "Sixth tablet: the Keepers",
			"text": "“The seeds will choose mortals, because a mortal cannot keep a god forever. That is the mercy, " +
			"and that is the war.”"},
}
const START := ["maker", "sundering", "seeds", "keepers", "hollow"]
const TABLETS := ["tablet1", "tablet2", "tablet3", "tablet4", "tablet5", "tablet6"]

## What the god says at each new stage (GDD: "A god-voice scene marks every new stage"; at Seed it whispers, by
## Ascendant it talks in full). Index 1-4 = Sapling, Awakened, Exalted, Ascendant.
const STAGE_LINES := {
	"ember": ["", "...warm... I am warm again. Feed me.", "I stand. Give me a hammer and a road, Keeper.",
			"The forges of the island remember my name. Make them say it louder.",
			"Kharzul burns again. Take me to the Godwell, and I will melt its Gates."],
	"tide": ["", "...the tide... is turning...", "I rise from the deep. Every shore is ours to reach.",
			"The storms answer me now. Point, and they will break your enemies.",
			"Merrowen wears her crown again. The Godwell is only one more shore."],
	"verdant": ["", "...roots... I feel the soil...", "I walk. The beasts walk with me.",
			"The forests lean toward us as we pass. Let them grow over the wars of the old gods.",
			"Sylvara blooms. Carry me to the Godwell, and the island will be green from shore to Heart."],
	"umbra": ["", "...I hear you, Keeper...", "I have a shape again. Shadows bend around it.",
			"Every secret on this island has started whispering to me.",
			"Nocthis is the last voice you will ever need. The Godwell is listening."],
	"aurum": ["", "...light... order...", "I stand, and the law stands with me.",
			"The cities kneel when I pass. Not from fear: from order.",
			"Solenne rules again. The Godwell will keep my law for an Age."],
}

## God voice set, first batch (GDD: "a whisper at Seed that grows into full speech at Ascendant", "30-60 lines per god
## body"). One voice per domain; files audio/voice/<domain>_<key>.ogg (ElevenLabs v4, audio tags in brackets are
## performed, not shown). Keys: greet_soft (Seed / Sapling), greet (Awakened on), win, loss, power, aspect, march,
## and stage1-4 (the STAGE_LINES). Played through SfxBus.god(domain, key).
const GOD_VOICE := {
	"ember": {
		"greet_soft": "[whispers] ...Keeper... the fire... feed the fire...",
		"greet": "[proud] Keeper. My forges are hungry, and so am I.",
		"win": "[laughs] Ash and ember! Who else wants to burn?",
		"loss": "[growls] We fall back. Remember their faces, Keeper. We come back hotter.",
		"power": "[shouting] Feel the Burning Hand!",
		"aspect": "Yes... I feel it in my coals. I am changing.",
		"march": "Open the gates. Kharzul marches!"},
	"tide": {
		"greet_soft": "[whispers] ...little Keeper... can you hear the waves...?",
		"greet": "[mischievously] Still on dry land, Keeper? How dull. Let's go somewhere.",
		"win": "[laughs] Swept away! Did you see them run from the water?",
		"loss": "[sighs] The tide goes out. It always comes back, darling.",
		"power": "[excited] Rise, waters! Take them!",
		"aspect": "[curious] Ooh, a new shape. I do love a change of current.",
		"march": "Every road is a river if you walk it with me."},
	"verdant": {
		"greet_soft": "[whispers] ...rest, Keeper... the roots are listening...",
		"greet": "[warmly] Be still a moment, Keeper. Everything that grows, grows slowly.",
		"win": "The field is ours. Tend the wounded first.",
		"loss": "[softly] Fall back. A seed that waits is not a seed that loses.",
		"power": "Roots, rise and hold!",
		"aspect": "[warmly] New branches... I can shelter more of you now.",
		"march": "Walk with me. The forest will keep us safe."},
	"umbra": {
		"greet_soft": "[whispers] ...I see you, Keeper... I see everything...",
		"greet": "[softly] You came back. Good. I have secrets to share.",
		"win": "[chuckles] They never saw us. They never do.",
		"loss": "Let them think they won. Shadows are patient.",
		"power": "[whispers] Darkness... take them.",
		"aspect": "Another face beneath the hood. They will never know which one is mine.",
		"march": "[softly] We move at dusk. Quietly, Keeper."},
	"aurum": {
		"greet_soft": "[whispers] ...order... light... rise, Keeper...",
		"greet": "Keeper. The law does not rest, and neither shall we.",
		"win": "Justice is done. Let the record show it.",
		"loss": "We yield the field, not the law. We will return.",
		"power": "[dramatically] By the light of Solenne: judgment!",
		"aspect": "A new mantle of the law. I accept it.",
		"march": "Forward, in good order. The sun goes with us."},
}
## How each stage line is spoken (index 1-4): a whisper at Sapling, full voice by Ascendant.
const STAGE_TAGS := ["", "[whispers] ", "", "", "[dramatically] "]


## The line as subtitle (audio tags removed).
static func subtitle(t: String) -> String:
	var r := RegEx.create_from_string("\\[[^\\]]*\\]\\s*")
	return r.sub(t, "", true).strip_edges()
