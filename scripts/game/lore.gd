class_name Lore
## The Codex (GDD "World and lore"): lore pages that unlock in the Pantheon as you play. The myth and your own god
## from the start; the other gods when a champion of theirs serves you or you choose them in a later Age; each
## kind of Hollow the first time you beat it; the ruin tablets one by one as you clear ruins; the Godwell when you
## first break through a Pass. Game.codex holds the unlocked ids (it carries over between Ages).

const GROUPS := ["The myth", "The gods", "The Hollow", "Ruin tablets", "Sagas", "The Ages", "The alliances"]
const PAGES := {
	"maker": {"group": "The myth", "title": "Vael the Maker",
			"text": "Before the gods we know, there was one. The world of Vael was his body: the mountains his bones, " +
			"the rivers his veins, the island his open hand. Five younger gods served him, and he gave them the world to tend."},
	"sundering": {"group": "The myth", "title": "The Sundering",
			"text": "The five grew hungry for the Maker's power and killed him together. Then they turned on each " +
			"other. Their war burned for a hundred years, and when it ended, none of them was left alive."},
	"seeds": {"group": "The myth", "title": "The seeds",
			"text": "As each god died, its power hardened into seeds that scattered over the land and slept. " +
			"A thousand years later they are waking, and each one chooses a ruler to carry it."},
	"keepers": {"group": "The myth", "title": "The Age of Keepers",
			"text": "Those the seeds choose are called Keepers. When a Keeper's god drinks from the Godwell, that Keeper is " +
			"the Maker for one Age. Then the Godwell sleeps, the gods are seeds again, and the race starts over."},
	"godwell": {"group": "The myth", "title": "The Godwell",
			"text": "The Maker's heart sank into the earth at the centre of the island and became the Godwell. Six " +
			"Gates ring it. It answers the one who holds Gates and Heart the longest, not the one who grabs them last."},
	"god_ember": {"group": "The gods", "title": "Kharzul, the Burning Hand",
			"text": "The smith of the five. He made the others' weapons, and the knife that killed the Maker. " +
			"His seed is warm to the touch and hums like a bellows. He rewards those who strike first."},
	"god_tide": {"group": "The gods", "title": "Merrowen, the Drowned Crown",
			"text": "Queen of every shore, she drowned in her own flood on the last day of the war. Her seed is cold " +
			"and tastes of salt. Her Keepers arrive early and strike from far away."},
	"god_verdant": {"group": "The gods", "title": "Sylvara, Mother of Roots",
			"text": "She grew the forests over the Maker's bones and wept when they burned. Her seed sprouts wherever " +
			"it rests. Her Keepers heal, harvest and outlast."},
	"god_umbra": {"group": "The gods", "title": "Nocthis, the Last Whisper",
			"text": "The keeper of secrets, who knew the Maker could die before anyone else. His seed casts no " +
			"shadow. His Keepers strike from the dark and call back the fallen."},
	"god_aurum": {"group": "The gods", "title": "Solenne, the Lawgiver",
			"text": "She wrote the laws the others broke, and she was the last to fall. Her seed shines like noon. " +
			"Her Keepers hold the line and lift everyone around them."},
	"hollow": {"group": "The Hollow", "title": "The Hollow",
			"text": "When the Maker died, his dreams rotted into the Hollow: husks of stone and shadow that hunger " +
			"for divine power. Growing gods draw them, and once an Age they rise all together: the Hollow Tide."},
	"Husk": {"group": "The Hollow", "title": "Husks",
			"text": "A shell of stone with nothing inside but hunger. One Husk is weak. There is never one Husk."},
	"Stonegrub": {"group": "The Hollow", "title": "Stonegrubs",
			"text": "Slow burrowers that eat through rock and carry the stone in their bellies. Beat one and " +
			"the stone is yours."},
	"Rotwing": {"group": "The Hollow", "title": "Rotwings",
			"text": "Fliers of the Heartlands that dive on archers first. Some say they were the Maker's dreams of " +
			"birds."},
	"HollowKnight": {"group": "The Hollow", "title": "Hollow Knights",
			"text": "Armour with no one inside, still keeping the oaths of a war a thousand years old."},
	"Dreamweaver": {"group": "The Hollow", "title": "Dreamweavers",
			"text": "They hang back and hum, and the soldiers who hear it swing as if half asleep. Kill them first."},
	"PassGuardian": {"group": "The Hollow", "title": "The Pass Guardians",
			"text": "Giants grown into the mountain walls. Nobody posted them at the Passes. The Maker once dreamed " +
			"that the inner lands stayed closed, and they are still dreaming it for him."},
	"Tidelord": {"group": "The Hollow", "title": "The Tidelords",
			"text": "They squat in the old shrines and wear the crowns of the Keepers they have beaten. There are a lot of " +
			"crowns."},
	"Ashmaw": {"group": "The Hollow", "title": "Ashmaw, Behemoth",
			"text": "A furnace that walks. It ate a forge-city of Kharzul's and has burned ever since."},
	"DrownedChoir": {"group": "The Hollow", "title": "The Drowned Choir, Behemoth",
			"text": "A hundred voices singing under one shell of coral. The song makes soldiers drop their weapons."},
	"Rotroot": {"group": "The Hollow", "title": "Rotroot, Behemoth",
			"text": "A forest of Sylvara's that died standing and got up again."},
	"BoneBell": {"group": "The Hollow", "title": "The Bone Bell, Behemoth",
			"text": "Each time it tolls, something that was dead remembers how to move."},
	"GildedTyrant": {"group": "The Hollow", "title": "The Gilded Tyrant, Behemoth",
			"text": "A statue of Solenne that the Hollow filled. It still hands down judgements. It has never found anyone innocent."},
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
	"saga_ember": {"group": "Sagas", "title": "The Burning Hand",
			"text": "Kharzul was the smith of the five. He made the first hammer from his own finger bone, and the first fire " +
			"from his anger. The Keeper who carried his seed to the end heard him laugh, once, like a furnace door opening."},
	"saga_tide": {"group": "Sagas", "title": "The Drowned Crown",
			"text": "Merrowen wore a crown of salt that the sea took back every night. She never minded: every morning she " +
			"made a new one. The Keeper who raised her learned why. A tide that keeps nothing can lose nothing."},
	"saga_verdant": {"group": "Sagas", "title": "The Mother of Roots",
			"text": "Sylvara planted the island's first forest with seeds she carried in her mouth. When the gods went to war " +
			"she wept into the soil, and the grain that grew there feeds the island still."},
	"saga_umbra": {"group": "Sagas", "title": "The Last Whisper",
			"text": "Nocthis spoke last at every council of the gods, and quietest. They say every word he whispered is still " +
			"somewhere in the dark of the island, waiting for someone to listen."},
	"saga_aurum": {"group": "Sagas", "title": "The Lawgiver",
			"text": "Solenne wrote the first law on a sheet of gold, and the second on the back of the first. When she ran out " +
			"of gold she wrote on her own hands. The Keeper who finished her saga found the writing still warm."},
	# the Saga's pages (18 Dec 2026, writer): each Age as you play it, each alliance when it first writes to you, the
	# Hollow's surges, wandering Behemoths and deep vaults the first time you meet them, each Behemoth's secret when
	# you beat it on the road, the Crown at the end of Ascension
	"age_plenty": {"group": "The Ages", "title": "The Age of Plenty",
			"text": "Every turn of the Ages begins with Plenty, the chroniclers say, because the Maker's body has rested while the " +
			"Godwell slept. The ruins count more harvests than anyone can read, in tally marks scratched along their walls."},
	"age_ash": {"group": "The Ages", "title": "The Age of Ash",
			"text": "Ash is what is left of the last Age's fires. It falls warm on the old battlefields, and people pray harder " +
			"under it. Some Keepers think it is the Maker's own ash, still settling a thousand years after the Sundering."},
	"age_storms": {"group": "The Ages", "title": "The Age of Storms",
			"text": "In an Age of Storms the sky remembers the gods' war. Lightning walks where they fought, and the seeds drink it: " +
			"divine powers come back sooner in the charged air."},
	"age_iron": {"group": "The Ages", "title": "The Age of Iron",
			"text": "The mountains open their veins in an Age of Iron. Every lord becomes a smith and every smith a lord. " +
			"The soldiers of this Age are hard to kill, and harder to forget."},
	"age_hunt": {"group": "The Ages", "title": "The Age of the Hunt",
			"text": "In the Age of the Hunt the Hollow breed fastest, as if the Maker were dreaming harder. The great hunters of " +
			"the island all come from Ages like this one. So do most of its graves."},
	"crown": {"group": "The Ages", "title": "The Godwell Crown",
			"text": "Nobody forged it. On the Last Night of every Age a ring of light gathers over the Heart and settles on " +
			"whoever holds it when the day ends. Those who wore it say it weighs nothing, and is hard to forget."},
	"rival_covenant": {"group": "The alliances", "title": "The Iron Covenant",
			"text": "Miners and soldiers of the mountain roads, led by Marshal Varga Ironvow. Their motto: What we take, we keep. " +
			"They are always the first to declare war, and they write as if every letter were an order."},
	"rival_moon": {"group": "The alliances", "title": "House of the Drowned Moon",
			"text": "An old house of the southern shore, ruled by Lady Ondine Moonmere. Their motto: The moon forgets no debt. " +
			"They would rather sign a truce than win a battle, and they write down every price they are ever paid."},
	"rival_thorn": {"group": "The alliances", "title": "The Thornbound",
			"text": "Caravan masters who became robbers, or robbers who became caravan masters; nobody remembers which. Grell " +
			"Thornhand leads them. Their motto: Every road pays the thorn. Their wagons are on every road, and so are their ambushes."},
	"surge": {"group": "The Hollow", "title": "The Hollow surge",
			"text": "The surges keep no season. The tablets say the Maker turns in his sleep under the island, and wherever he " +
			"turns, his dreams spill over."},
	"wander": {"group": "The Hollow", "title": "Why Behemoths walk",
			"text": "A Behemoth leaves its lair when it smells a seed growing. It is not hunting you. It is looking for the god " +
			"it remembers, and it does not like what it finds."},
	"vaults": {"group": "The Hollow", "title": "The deep vaults",
			"text": "Under every ruin lies the house's oldest room, where the gods kept what they could not bear to look at. " +
			"The Hollow nest there, close to the warmth of old secrets."},
	"deep_Ashmaw": {"group": "The Hollow", "title": "Ashmaw: the forge-city",
			"text": "The city Ashmaw ate was Anvilhold, where Kharzul forged the knife that killed the Maker. Its fires never " +
			"went out. They went into Ashmaw, and smiths who fought it say it hums like a bellows."},
	"deep_DrownedChoir": {"group": "The Hollow", "title": "The Drowned Choir: the court",
			"text": "The hundred voices are Merrowen's court, drowned in her own flood on the last day of the war. They still " +
			"sing the songs she liked best. They do not know she is listening."},
	"deep_Rotroot": {"group": "The Hollow", "title": "Rotroot: the hidden knife",
			"text": "Rotroot grew where Sylvara hid the knife. The roots drank the Maker's blood from the blade, and the forest " +
			"that grew there dreamed his dreams until it stood up."},
	"deep_BoneBell": {"group": "The Hollow", "title": "The Bone Bell: the secret",
			"text": "It was cast from the bones of the first to die in the Sundering. Every toll is a secret, and Nocthis says " +
			"that every one of them was his."},
	"deep_GildedTyrant": {"group": "The Hollow", "title": "The Gilded Tyrant: the law",
			"text": "Its judgements are Solenne's own laws, read without mercy. Her scholars have written down all it says. " +
			"Every word is a law she wrote; none is one she would have kept that way."},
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
## performed, not shown). Every line here and in STAGE_LINES is recorded: change a word and the subtitle no longer
## matches the voice; note lines to re-record in docs/GODOT.md instead. Keys: greet_soft (Seed / Sapling), greet (Awakened on), win, loss, power, aspect, march,
## and stage1-4 (the STAGE_LINES). Second batch: aspect_<aspect id> for each Aspect, and greet_ / win_ / march_<body>
## for each Awakened body. chapter1-10 open the chapters of the Missions (whispered while the god is a Seed or a Sapling;
## they name nothing that depends on the body, the Aspect or the exact day). Played through SfxBus.god(domain, key, variant).
const GOD_VOICE := {
	"ember": {
		"greet_soft": "[whispers] ...Keeper... the fire... feed the fire...",
		"greet": "[proud] Keeper. My forges are hungry, and so am I.",
		"win": "[laughs] Ash and ember! Who else wants to burn?",
		"loss": "[growls] We fall back. Remember their faces, Keeper. We come back hotter.",
		"power": "[shouting] Feel the Burning Hand!",
		"aspect": "Yes... I feel it in my coals. I am changing.",
		"march": "Open the gates. Kharzul marches!",
		"aspect_warbrand": "[proud] A brand for every hand. Let them fear our fire!",
		"aspect_forgeheart": "My heart is a forge now. It wastes nothing.",
		"aspect_pyrelord": "[growls] I will leave my brand on them, and the brand will not go out.",
		"aspect_ashcaller": "Every ash is a prayer, Keeper. I hear them all.",
		"aspect_suneater": "[dramatically] I have swallowed a sun. Watch the sky fall!",
		"aspect_worldsmith": "I broke the world once. Now I will hammer it whole.",
		"greet_flameborn": "My blade is hot, Keeper. Point it at someone.",
		"win_flameborn": "[laughs] My sword still glows! Who is next?",
		"march_flameborn": "Follow the burning sword!",
		"greet_kilnwalker": "[slowly] The kiln is lit. My fists are ready, Keeper.",
		"win_kilnwalker": "[chuckles] They built it of stone. I have eaten harder stone.",
		"march_kilnwalker": "[slowly] One step. One wall. Then the next.",
		"built": "[proud] A new wall, a new roof. My coals like the sound of hammers.",
		"raid": "[growls] Do you smell that? Something is coming that does not know us yet.",
		"held": "[laughs] They came for our fire, and they got it!",
		"sacked": "[growls] They robbed my hearth. I have counted every coin they owe us.",
		"idle1": "You are quiet, Keeper. Quiet fires burn the longest.",
		"idle2": "I dreamed of the Maker again. His bones made excellent charcoal.",
		"idle3": "[chuckles] Your smiths hit like children. Good. Children learn.",
		"idle4": "[sighs] A god should not be bored, Keeper. Find me a war.",
		"age_shrinewars": "[proud] The shrines are open. Let us go and light every one of them.",
		"age_tide": "[growls] The Hollow is rising. Cold things, hungry things. Stoke the fires.",
		"age_ascension": "[shouting] The Godwell is in sight! Burn a road to it!",
		"age_interregnum": "[calm] The Age is ending. Even embers must rest before the next fire.",
		"age_lost": "[growls] Another god takes the Age. Remember the name, Keeper. Next Age, we burn it.",
		"chapter1": "[whispers] ...one coal, Keeper... one coal is enough. Build close around me... and keep the wind off.",
		"chapter2": "[whispers] ...I smell sap and smoke, Keeper. Stack the timber, stack the stone... I am done being small.",
		"chapter3": "[whispers] The Hollow think a small fire is a safe one... Go further out, Keeper. Teach them to fear sparks.",
		"chapter4": "[growls] No god ever won a war as a hot little tree. Build high, Keeper. I want fists.",
		"chapter5": "[proud] Thicker walls, sharper iron. Then knock on every lord's door, Keeper. Knock with a hammer.",
		"chapter6": "[growls] Something old squats in the shrines and lets the altars go cold. Break the Pass, Keeper. I will warm its seat.",
		"chapter7": "[slowly] Down there lie my old forges, and things I should not have made. Bring a light, Keeper. And a bigger hammer.",
		"chapter8": "[proud] When the Hollow come, they come all together. Good! Stack the walls high, and save me a place at the front.",
		"chapter9": "[dramatically] Sieges, Gates, rival gods: so much cold iron on one anvil. Strike, Keeper! Strike until it rings!",
		"chapter10": "[slowly] A blade is made or ruined in its last heat. This is ours, Keeper. Strike clean, and do not look away."},
	"tide": {
		"greet_soft": "[whispers] ...little Keeper... can you hear the waves...?",
		"greet": "[mischievously] Still on dry land, Keeper? How dull. Let's go somewhere.",
		"win": "[laughs] Swept away! Did you see them run from the water?",
		"loss": "[sighs] The tide goes out. It always comes back, darling.",
		"power": "[excited] Rise, waters! Take them!",
		"aspect": "[curious] Ooh, a new shape. I do love a change of current.",
		"march": "Every road is a river if you walk it with me.",
		"aspect_wavecaller": "[excited] The waves know your soldiers' names now. Run with them!",
		"aspect_pearlkeeper": "[mischievously] Pearls, darling. The sea keeps the best things for us.",
		"aspect_undertow": "[softly] Let them walk. I will pull at their ankles.",
		"aspect_maelstrom": "Round and round in the fog. They will never find the way out.",
		"aspect_deepcrown": "[dramatically] The deep has crowned me. Let the whole shore drown!",
		"aspect_skyrender": "[laughs] Why stop at the sea? I have torn open the sky!",
		"greet_leviathan": "[playfully] Mind my tail, Keeper. It goes all the way round your harbor.",
		"win_leviathan": "[laughs] One coil, and they all went quiet.",
		"march_leviathan": "Keep up, little ones. I swim fast, even on grass.",
		"greet_tempest": "Can you smell the rain, Keeper? That is me, being patient.",
		"win_tempest": "[excited] Did you hear that thunder? I was laughing!",
		"march_tempest": "[excited] Storm's coming. Oh wait, it's us!",
		"built": "[curious] Ooh, you built something! Is there a pool in it?",
		"raid": "[excited] Visitors, Keeper! The rude kind. They did not even knock.",
		"held": "[laughs] They broke on our walls like little waves.",
		"sacked": "[sighs] They took our pretty things. Never mind. I know where they sleep.",
		"idle1": "[mischievously] I put a fish in your fountain. You're welcome.",
		"idle2": "Listen. Even this far from shore, the well water hums my name.",
		"idle3": "[playfully] Must you always stare at maps? Come and stare at the rain.",
		"idle4": "[softly] I was an ocean once, you know. Being small is strange.",
		"age_shrinewars": "[excited] The shrines are waking! First one there gets wet!",
		"age_tide": "[whispers] Something hollow is swimming underneath us. I don't like it, darling.",
		"age_ascension": "[dramatically] The Godwell is the deepest water there is. I want it.",
		"age_interregnum": "[softly] The Age runs out with the tide. Say goodbye nicely, Keeper.",
		"age_lost": "[sighs] Someone else drank from the Godwell this time. The tide will turn, darling.",
		"chapter1": "[whispers] ...drip... drip... that is me, darling. Build a little, fight a little... and watch me fill the cup...",
		"chapter2": "[whispers] ...ooh, something is sprouting... Leaves and saltwater, who knew? Raise the Sanctum, darling. I need room to splash.",
		"chapter3": "[whispers] I can hear Hollow out past the fields, darling... dry, scratchy things. Go and rinse them off the map.",
		"chapter4": "[softly] A queen should not have to wave with leaves, darling. Build higher. I want to arrive properly.",
		"chapter5": "[playfully] Thick walls at home, wet footprints in every lord's hall. That is how a queen visits, darling.",
		"chapter6": "[mischievously] The shrines have squatters, darling, and they are wearing crowns. Crowns! Go through the Pass and fetch me one.",
		"chapter7": "[softly] Old things sink, darling, and the ruins are full of them. Hold your breath and dive. Bring me something shiny.",
		"chapter8": "[mischievously] They call it a Tide, darling, and nobody asked me. Stand on your walls. We will show them the real one.",
		"chapter9": "[excited] Such big, serious Gates, darling, and all that lovely deep water behind them. Push, everyone! Push!",
		"chapter10": "[softly] It is nearly high water, darling, and even I can't see whose shore it will cover. Stay close. Don't let go of me."},
	"verdant": {
		"greet_soft": "[whispers] ...rest, Keeper... the roots are listening...",
		"greet": "[warmly] Be still a moment, Keeper. Everything that grows, grows slowly.",
		"win": "The field is ours. Tend the wounded first.",
		"loss": "[softly] Fall back. A seed that waits is not a seed that loses.",
		"power": "Roots, rise and hold!",
		"aspect": "[warmly] New branches... I can shelter more of you now.",
		"march": "Walk with me. The forest will keep us safe.",
		"aspect_harvestheart": "[warmly] Every field will give a little more. Take only what you need.",
		"aspect_beastfriend": "The horses trust you now, Keeper. Be worthy of it.",
		"aspect_bloomward": "My thorns have learned to heal, as well as hurt.",
		"aspect_wildbloom": "[softly] Let it grow wild. The wild is generous.",
		"aspect_worldroot": "[dramatically] My roots have found the bones of the world. I will not be moved.",
		"aspect_greencrown": "A crown of leaves. It is lighter than gold, and it lives.",
		"greet_elderwood": "[slowly] A bird has nested on my shoulder. Speak softly, Keeper.",
		"win_elderwood": "[slowly] The storm has passed. The old tree still stands.",
		"march_elderwood": "[slowly] Make way. The forest is walking.",
		"greet_huntmother": "The herd is restless, Keeper. There is Hollow on the wind.",
		"win_huntmother": "The hunt is over. Thank the ones we took.",
		"march_huntmother": "[whispers] Quiet now. We have their scent.",
		"built": "[warmly] Well built. Leave a little earth around it, for the flowers.",
		"raid": "The birds have gone silent, Keeper. An army is near.",
		"held": "[warmly] We bent, and we did not break. Well done, all of you.",
		"sacked": "[softly] They took the harvest, but not the field. We will sow again.",
		"idle1": "[softly] There is moss on your northern wall. Please let it stay.",
		"idle2": "Your people sing while they work. It helps the barley, did you know?",
		"idle3": "[warmly] Have you eaten today, Keeper? Even roots must drink.",
		"idle4": "I remember when this city was one seed and a worried face.",
		"age_shrinewars": "The old shrines are open. Let us bring them back to life.",
		"age_tide": "[whispers] The soil is afraid. The Hollow is coming up from below.",
		"age_ascension": "[dramatically] The Godwell waits. It has been thirsty for a gentle hand.",
		"age_interregnum": "[softly] Autumn comes for every Age. Let it fall. I will keep the seeds.",
		"age_lost": "[softly] The Age was not ours. Bury the seeds deep, Keeper. Spring remembers.",
		"chapter1": "[whispers] ...you have warm hands, Keeper... Clear a little ground for me... and I will do the growing.",
		"chapter2": "[whispers] ...rain, and then light... A sapling asks for little. Good soil, patience, and a bed for anyone who is hurt.",
		"chapter3": "[whispers] The Hollow are weeds, little one... Pull one, and then look further. Weeds never stop at the fence.",
		"chapter4": "[softly] Every tree dreams of walking, once. Build a little higher, Keeper, and I will step out of the soil.",
		"chapter5": "[calm] Fill the stores, mend the walls, keep the roads clear. A forest is patient, little one, but it is never careless.",
		"chapter6": "[softly] It is so long since anyone swept those shrines, or sang in them. Open the Pass, little one. We will bring flowers.",
		"chapter7": "[slowly] The deepest roots drink from the darkest places. Go down gently, little one. Not all that is buried is dead.",
		"chapter8": "[calm] When the Hollow rise, the grass bends and the oak stands. Be both, little one, and bring your wounded home to me.",
		"chapter9": "[dramatically] Go through the Gates the way a root goes through stone, Keeper: slowly, and all the way. Nothing keeps a root out.",
		"chapter10": "[softly] The fruit is almost ripe, little one, and every hungry thing knows it. Guard the branch with me a while longer."},
	"umbra": {
		"greet_soft": "[whispers] ...I see you, Keeper... I see everything...",
		"greet": "[softly] You came back. Good. I have secrets to share.",
		"win": "[chuckles] They never saw us. They never do.",
		"loss": "Let them think they won. Shadows are patient.",
		"power": "[whispers] Darkness... take them.",
		"aspect": "Another face beneath the hood. They will never know which one is mine.",
		"march": "[softly] We move at dusk. Quietly, Keeper.",
		"aspect_gravekeeper": "[softly] Not all of your dead wish to stay dead. I left the door open.",
		"aspect_whisperer": "[whispers] I told their watchmen a bedtime story. They are sleeping.",
		"aspect_soulbinder": "[softly] I have tied their souls with a better knot.",
		"aspect_nightveil": "Two armies beneath one veil. How crowded the dark has become.",
		"aspect_endlessnight": "[dramatically] The sun asked to come back. I said no.",
		"aspect_deathless": "Death came for your soldiers, Keeper. I sent her home.",
		"greet_reaper": "My scythe is clean, Keeper. I dislike it clean.",
		"win_reaper": "[chuckles] A fine harvest. And so early in the season.",
		"march_reaper": "[softly] I only need to visit them once.",
		"greet_wraithlord": "[softly] I sat on a throne once. This city is a better one.",
		"win_wraithlord": "They bowed at the end. Everyone bows at the end.",
		"march_wraithlord": "[whispers] They will see the king when it is too late.",
		"built": "[softly] A new building. And such lovely dark corners in it.",
		"raid": "[whispers] They are marching on us, Keeper. They think we don't know.",
		"held": "[chuckles] They left in such a hurry. They forgot their shadows.",
		"sacked": "Let them carry our gold. It will be easier to follow them home.",
		"idle1": "[whispers] Your cook is in love with the gatekeeper. I tell you everything.",
		"idle2": "[softly] Don't light that lamp on my account. I prefer you as a silhouette.",
		"idle3": "I have played chess with the dead all morning. They are very patient.",
		"idle4": "[chuckles] Somebody out there dreams of killing you. I gave him a worse dream.",
		"age_shrinewars": "[softly] The shrines have opened their eyes. Let us close everyone else's.",
		"age_tide": "The Hollow is not darkness, Keeper. It is what is left when darkness leaves.",
		"age_ascension": "[dramatically] The Godwell casts no shadow. I intend to give it mine.",
		"age_interregnum": "[whispers] The Age is closing its eyes. Sleep well. I will be under the bed.",
		"age_lost": "[whispers] They wear the crown now. Let them. Crowns shine so nicely in the dark.",
		"chapter1": "[whispers] ...shh... nobody knows I am here yet. Build, Keeper... quietly... Let them think it is only a city.",
		"chapter2": "[whispers] ...a seed casts no shadow, Keeper... Rather embarrassing, for me. Raise the Sanctum. I would like one of my own.",
		"chapter3": "[whispers] I know where the Hollow sleep, Keeper... Not the near ones. The others. Shall we go and wake them?",
		"chapter4": "[softly] A voice in the branches is easy to ignore, Keeper. A hand on the shoulder is not. Build higher.",
		"chapter5": "[chuckles] Every lord on this island has a back door, Keeper. Guard ours first. Then we will try their handles.",
		"chapter6": "[softly] The shrines talk in their sleep. I would rather they talked only to us. Go through the Pass, Keeper.",
		"chapter7": "[whispers] There is a room below the ruins that is darker than I am. I am curious, Keeper. And a little jealous. Go down.",
		"chapter8": "[softly] The Hollow never knock, and they never whisper. No manners at all. Meet them at the walls, Keeper. I will be right behind them.",
		"chapter9": "[dramatically] Everyone will be watching the Gates, Keeper. Let them. Nobody ever thinks to watch their own shadow.",
		"chapter10": "[whispers] The Godwell is making up its mind, and for once I do not know the secret. Stay close, Keeper. Listen with me."},
	"aurum": {
		"greet_soft": "[whispers] ...order... light... rise, Keeper...",
		"greet": "Keeper. The law does not rest, and neither shall we.",
		"win": "Justice is done. Let the record show it.",
		"loss": "We yield the field, not the law. We will return.",
		"power": "[dramatically] By the light of Solenne: judgment!",
		"aspect": "A new mantle of the law. I accept it.",
		"march": "Forward, in good order. The sun goes with us.",
		"aspect_magistrate": "Your soldiers will learn faster under a fair judge.",
		"aspect_shieldbearer": "I have laid my hand upon every shield. They will hold.",
		"aspect_arbiter": "The scales are mine now. Nothing will be weighed falsely.",
		"aspect_bulwark": "[calm] Let them strike the sun. See how long their arms last.",
		"aspect_dawnbringer": "[warmly] Judgment need not only burn. It can mend.",
		"aspect_highsun": "[dramatically] It is noon, and noon casts no shadow to hide in!",
		"greet_sunknight": "My armour is polished and my oath is kept. What are your orders, Keeper?",
		"win_sunknight": "[proud] Well fought, all of you. Sheathe your swords with honour.",
		"march_sunknight": "Shields up. I will walk in front.",
		"greet_radiant": "[warmly] I saw your city from above, Keeper. It shines.",
		"win_radiant": "[warmly] Look up, all of you. This light is yours.",
		"march_radiant": "Follow my wings. Where they shine, the way is safe.",
		"built": "[proud] Straight walls and true corners. I approve.",
		"raid": "An army approaches without right or cause. Close the gates.",
		"held": "[proud] The law held, because you held it.",
		"sacked": "They have stolen from us. I have written down every name.",
		"idle1": "[calm] The sundial in your square is two minutes slow. I have corrected the sun.",
		"idle2": "Two farmers asked me to judge a goat today. The goat was innocent.",
		"idle3": "[warmly] You work late, Keeper. I have kept the light on for you.",
		"idle4": "A good ruler is like noon. Plain to see, and hard to argue with.",
		"age_shrinewars": "The shrines stand open. Let them see what order looks like.",
		"age_tide": "[dramatically] The Hollow answers to no law. Then it will answer to me.",
		"age_ascension": "[dramatically] The Godwell belongs to whoever can be trusted with it. Forward!",
		"age_interregnum": "[softly] The sun sets on this Age. We have kept our oath, Keeper.",
		"age_lost": "The Age is judged, and not in our favour. We accept the verdict. We will appeal.",
		"chapter1": "[whispers] ...let it be written... one seed, one Keeper, one city. Lay the stones straight...",
		"chapter2": "[whispers] ...I can almost read by my own light... Raise the Sanctum, Keeper, and shelter the wounded. That comes first.",
		"chapter3": "[whispers] The Hollow hold land they have no right to... Serve them notice, Keeper. Start near, then go further.",
		"chapter4": "[softly] A law without a body is only advice. Build higher, Keeper, and I will enforce it in person.",
		"chapter5": "[calm] Strong walls, full stores, a vow we mean to keep. Then visit the neighbouring lords, Keeper, and read them the law.",
		"chapter6": "[proud] Whoever holds a shrine without right will be asked to leave. Go through the Pass, Keeper, and ask firmly.",
		"chapter7": "[slowly] Under the ruins lies everything we gods would rather forget. The record must be complete, Keeper. Bring it up.",
		"chapter8": "[dramatically] When the Hollow come, every law comes down to one word, Keeper. The word is: stand. I will say it with you.",
		"chapter9": "[dramatically] The Gates of the Godwell are a court, and we will be heard. Bring your champions, Keeper. Bring witnesses.",
		"chapter10": "[calm] Our case is nearly made, and soon the Godwell will weigh it. Hold the line, Keeper, and let the scales settle."},
}
## How each stage line is spoken (index 1-4): a whisper at Sapling, full voice by Ascendant.
const STAGE_TAGS := ["", "[whispers] ", "", "", "[dramatically] "]


## Which voice line to play: the one for this body or Aspect (`variant`) when there is one. An Aspect always has its
## own line; a body shares the moment with the god's general line, about half the time each.
static func voice_key(domain: String, key: String, variant: String = "") -> String:
	var own := "%s_%s" % [key, variant.to_lower()]
	if variant == "" or not GOD_VOICE[domain].has(own):
		return key
	return own if key == "aspect" or randf() < 0.5 else key


## The line as subtitle (audio tags removed).
static func subtitle(t: String) -> String:
	var r := RegEx.create_from_string("\\[[^\\]]*\\]\\s*")
	return r.sub(t, "", true).strip_edges()


## The god's line for a chapter of the Missions (1-10) as it is shown: English, no audio tags; "" when there is none.
static func chapter_line(domain: String, chapter: int) -> String:
	return subtitle(String(GOD_VOICE.get(domain, {}).get("chapter%d" % chapter, "")))
