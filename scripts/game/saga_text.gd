class_name SagaText
## The Saga's words (18 Dec 2026, writer): the rival alliances' own voices, letters that change from Age to Age, the
## champions' oath letters and who they are. Rules stay in saga.gd; every number in a text here is a placeholder filled
## from the rules there. Must not name the autoload.

## Pick the n-th of several versions (wraps around).
static func pick(arr: Array, n: int) -> String:
	return arr[posmod(n, arr.size())]


# ------------------------------------------------------------------------------------------------ the rival alliances
## Index as Season.RIVALS. Each has a leader, a motto and a way of writing; the rules lean on it a little (saga.gd):
## the Covenant besieges more often, the Drowned Moon is the one who offers truces, the Thornbound run the caravans.
const RIVAL_VOICE := [
	{"leader": "Marshal Varga Ironvow", "motto": "What we take, we keep.", "page": "rival_covenant",
		"war": ["“By order of the Marshal: your lands are forfeit. Resistance will be noted. Varga Ironvow, Iron Covenant.”"],
		"siege": ["“Open the gates, or we open them. Varga.”",
				"“The siege lines are dug. We are patient, and we have more shovels than you. Varga Ironvow.”",
				"“What we take, we keep. Varga.”"],
		"truce": ["“The Covenant does not want peace. The Covenant wants your Timber. Pay, and we rest our feet. Varga.”",
				"“Terms below. They are not open to discussion. Varga Ironvow, Marshal.”"],
		"caravan": ["“Covenant iron, bound for the front. Touch it and we will know. The Quartermaster.”"]},
	{"leader": "Lady Ondine Moonmere", "motto": "The moon forgets no debt.", "page": "rival_moon",
		"war": ["“Dear Keeper, it grieves the House to tell you that we are at war. Please do not take it personally. With every courtesy, Lady Ondine Moonmere.”"],
		"siege": ["“Dear Keeper, our soldiers are outside your walls. We would be so grateful if you did not keep them waiting. Ondine.”",
				"“The moon forgets no debt, Keeper, and you owe us a place. We have come to collect it. Lady Ondine Moonmere.”"],
		"truce": ["“Dear Keeper, war is so tiring for everyone. Let us sign something lovely and rest. The price is modest, by our standards. Ondine.”",
				"“The House offers peace, written out in full and witnessed. We keep our word to the letter; do read the letter. Lady Ondine Moonmere.”"],
		"caravan": ["“Silk and salt of the House of the Drowned Moon. Every bale is counted, Keeper, and so is every thief.”"]},
	{"leader": "Grell Thornhand", "motto": "Every road pays the thorn.", "page": "rival_thorn",
		"war": ["“Nothing personal, friend. War is just trade with fewer receipts. Grell.”"],
		"siege": ["“Nice place, friend. Be a shame if it changed hands. Grell.”",
				"“Every road pays the thorn, friend, and your road is overdue. Grell Thornhand.”"],
		"truce": ["“Friend! Peace is good for trade, and trade is good for us. Pay the toll and we look the other way for a while. Grell.”",
				"“Here is the deal, friend: you pay, we stay home. Fair as a thorn. Grell Thornhand.”"],
		"caravan": ["“Thornbound goods, honestly stolen. Touch them and we steal them back. Grell.”",
				"“A Thornbound caravan, friend. Lightly guarded, because nobody would dare. Would they?”"]},
]
const THORN_CARAVANS := 0.5       # of the rivals' caravans on the roads, the Thornbound's share (the rest by chance)


static func rival_line(r: int, what: String, n: int) -> String:
	var v: Dictionary = RIVAL_VOICE[clampi(r, 0, RIVAL_VOICE.size() - 1)]
	return pick(v.get(what, [""]), n)


# ------------------------------------------------------------------------------------------------ the war council
## Two more versions of each day's war council letter: the first Age reads Saga.WAR_NEWS, the second and third these.
const WAR_ALT := {
	40: ["Marshal Varga Ironvow has nailed the Covenant's banner to the road stones. The Iron Covenant is at war with you: they will besiege what you hold. Break their sieges, and fill the day's War Orders.",
		"The Iron Covenant marches. Their herald read the declaration twice, in case you missed it. Every place you hold is a target now. Break the sieges, and fill the day's War Orders."],
	41: ["Covenant smoke rises in the foothills. Count your Passes and shrines tonight: they will try each one.",
		"A Covenant patrol was caught measuring your walls. They are not done measuring."],
	42: ["The last horde of the Tide gathers. Tomorrow the Godwell's Gates open, whether you are ready or not.",
		"The Hollow are thinning on the roads. Scouts at the Godwell hear stone grinding on stone: the Gates open tomorrow."],
	43: ["The Gates stand open and the alliances run for them. Each Gate you hold pays Dominion, and so does each War Order.",
		"Six Gates, one Heart. Every hour you hold a Gate is Dominion, and every War Order you fill is Dominion too."],
	44: ["A boat with a white sail has come up the river. Someone wants peace, for a price. Read the letter.",
		"The first white flag of the war. One of the alliances offers a truce; the letter is in your box."],
	45: ["The Covenant has called in its reserves. Their marshal has promised them your walls before the Age ends.",
		"Covenant drums all night. Nobody in your city slept, and nobody in theirs did either."],
	46: ["Lady Ondine Moonmere has sent her answer. The House of the Drowned Moon's letter is waiting.",
		"The House of the Drowned Moon has weighed you, Keeper. Their decision came sealed in grey wax."],
	47: ["Ascension is half spent. Look at the standings below and decide where to strike.",
		"Pilgrims say the Godwell has begun to glow at night. Ascension is half over."],
	48: ["Another white flag. A truce costs Timber and Stone; a siege costs troops. Choose.",
		"A second rider under a white flag. Their terms are in the letter. Peace is never free on this island."],
	49: ["The Thornbound have left the caravan roads and taken to the hills. They hunt whoever is weakest at the Gates.",
		"Grell Thornhand's riders were seen near the Gates. The Thornbound strike where the guard is thin."],
	50: ["The roads to the Godwell are full of pilgrims. They will sing for whoever holds the Heart at the end.",
		"Bards have started the songs about this Age. They have left the last verse blank."],
	51: ["Four days left. A siege broken now takes Dominion out of a rival's hands.",
		"Four days. The alliances are tired, and tired armies make mistakes. Break their sieges."],
	52: ["The last white flag of the Age. Whatever you answer, nobody will ask again.",
		"A final offer of peace has come. After today, every alliance fights to the end."],
	53: ["Tomorrow is the Last Night. Whoever holds the Heart when day 54 ends wears the Godwell Crown: {crown} Dominion.",
		"One day before the Last Night. The Godwell Crown, {crown} Dominion, goes to whoever holds the Heart when day 54 ends."],
	54: ["The Last Night has come. If the Heart is yours, an alliance at war with you will besiege it. Hold it until the day ends.",
		"The Last Night. The torches around the Heart can be seen from every shore. Whoever holds it when the day ends wears the Crown."],
	55: ["The war is done. The Godwell has made its choice, and the alliances count their dead.",
		"Silence over the Gates. The Age is decided; only the songs are left to write."],
}


# ------------------------------------------------------------------------------------------------ events on the map
## A Hollow wave: %s the sector, %d hours, %d levels (the first is Saga's own letter).
const WAVE := [
	"The Hollow surge over %s. For %d hours its lairs fight %d levels stronger and pay half as much loot again.",
	"The ground splits open over %s, and the Hollow pour out. For %d hours its lairs fight %d levels stronger and pay half as much loot again.",
	"Scouts in %s report the Hollow moving in their thousands. For %d hours the lairs there fight %d levels stronger and pay half as much loot again.",
	"No birds sing over %s today: the Hollow have risen there. For %d hours its lairs fight %d levels stronger and pay half as much loot again.",
]
## A wandering Behemoth, each in its own way: %s its name, %d hours.
const WANDER := {
	"Ashmaw": "A Behemoth has left its lair: %s. Where it walks, the grass smokes. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.",
	"DrownedChoir": "Singing drifts in from the fields at night. A Behemoth wanders: %s. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.",
	"Rotroot": "The trees along the road died overnight. A Behemoth is walking: %s. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.",
	"BoneBell": "A bell tolls where no bell hangs. A Behemoth has left its lair: %s. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.",
	"GildedTyrant": "A Behemoth has come down from its plinth to judge the land: %s. It rests at a Hollow lair for %d hours: beat it there for a Behemoth's loot.",
}
## Merchants the Hollow trapped: %d hours (the first is Saga's own letter).
const CARAVAN_SAVE := [
	"The Hollow have trapped a merchants' caravan at a field. Save it within %d hours, and the merchants will pay you well.",
	"Merchants under Hollow attack have barricaded themselves at a field. Reach them within %d hours, and they will pay in Ichor and Relics.",
	"A caravan's last rider reached your gate, bleeding: the Hollow have the wagons surrounded at a field. You have %d hours to save them.",
]
## What a ruin looks like, by ruin (the choice below it is the same).
const RUIN := [
	"What is left of the gods' old houses. A march led by your champion can search them, or break into the deep vault below: harder Hollow, far richer.",
	"Broken walls and a stair going down. A march led by your champion can search the ruins, or break into the deep vault below: harder Hollow, far richer.",
	"A god's house stood here once. A march led by your champion can search what is left, or break into the deep vault below: harder Hollow, far richer.",
	"Something still breathes under these stones. A march led by your champion can search the ruins, or break into the deep vault below: harder Hollow, far richer.",
]


static func ruin_text(id: String) -> String:
	return pick(RUIN, int(String(id).hash() % 997))


## A line before each Age event's rule (index as Saga.BOONS).
const BOON_LORE := {
	"plenty": ["The moon rises low and orange, and the reapers work all night by its light.",
			"Merchants from every ring set up their stalls outside your granaries.",
			"The herds have never been so fat, and your recruits eat like lords."],
	"ash": ["Warm grey ash falls like snow, and the people pray louder under it.",
			"Pilgrims in cinder-grey robes follow your hunters and bless what they bring home.",
			"Sparks fall from the clouds and catch on every blade."],
	"storms": ["Lightning runs along the roads ahead of your marches, and they follow it.",
			"The air hums. Every hammer seems to ring twice.",
			"The storm stands still over your city, and the arrows bend around it."],
	"iron": ["Your miners have struck a vein that runs under the whole city.",
			"Every smith in the city swears the same oath on the same anvil.",
			"The smiths have sent armour to every soldier, whether they asked for it or not."],
	"hunt": ["The moon rises red, and the Hollow spill their hoards when they fall.",
			"The hunters feast in the square and thank your god loudly.",
			"The trails run long and straight, and your marches run with them."],
}
## From the sixth Age on the five come round again (Season.age_for); the island says so.
const RETURN := "The wheel of the Ages has turned once more: %s comes round again, as Age %d of the Keepers."
const RETURN_MAP := "The island is whole again, as it was first made: every lair, ruin and Pass is back where it began."


# ------------------------------------------------------------------------------------------------ the champions
## Who they are: a line on the champion's card.
const BIO := {
	"Kael": "A smith's son who quenched his first sword in his own blood. He charges first and asks afterwards.",
	"Dorran": "A foundry guard who held a burning gate alone for a whole night. He has not let go of his shield since.",
	"Mira": "A wall-breaker from the forge quarries. She pulls down what others build, and whistles while she does it.",
	"Ysra": "An archer who lights her arrows with her own breath, or so she tells the recruits.",
	"Toma": "An old cook turned healer. His songs keep a camp warm and a wounded soldier breathing.",
	"Odrin": "A pirate captain who swore to Merrowen as his ship went down. He still walks as if the deck were moving.",
	"Nerys": "A lighthouse keeper's daughter who learned to call the lightning down instead of warning ships about it.",
	"Bram": "A harbour warden who drags his anchor into battle. Nothing gets past a breakwater.",
	"Kaya": "A messenger who has never once been late. Her horn puts the wind at everyone's back.",
	"Lio": "A young spear-fisher who fights like the undertow: patient, then all at once.",
	"Oona": "The oldest of Sylvara's healers. Flowers open where she sets down her staff.",
	"Fenn": "A herdsman who runs with his herd. When they stampede, he is in front.",
	"Sela": "A hunter who weaves her arrows from thorn. She has rarely needed a second one.",
	"Hale": "A woodcutter who took a fallen tree's place in the forest. His skin has grown bark to match.",
	"Pip": "A small slinger who digs in where nobody can find him. Nobody has found him yet.",
	"Morvane": "A prince who died, and came back without his colour. His arrows fly best at night.",
	"Vesper": "A thief from the darkest streets of the island. She is behind you before you hear her step.",
	"Silas": "A gravedigger who listens to the dead. They pay him in strength for listening.",
	"Edda": "A lantern-bearer whose light shows every enemy their own worst night.",
	"Corin": "A boy who found a lantern in a crypt and never put it down. Its light burns the Hollow.",
	"Seraphine": "The first knight of Solenne's order. Her spear catches the dawn and does not let go.",
	"Tavian": "A shield-captain who has never lost a soldier standing behind him.",
	"Iria": "A scribe of the old courts. Her decrees are written in light, and soldiers read them gladly.",
	"Aldric": "A veteran sergeant. His rally cry has turned three routs into victories.",
	"Benedikt": "A travelling judge who settles quarrels in villages and on battlefields alike.",
}
## The oath letters: "start" when the oath is sworn (%d: how many, Saga.OATHS), "kept" when it is kept. Each matches
## the champion's oath kind (Saga.oath_kind: the order of UnitDefs.CHAMPIONS, lead / high / ruin / land / lord).
const OATH_LETTERS := {
	"Kael": {"start": "“Give me %d victories to lead, Keeper. My father beat out one sword in his life, and it was for me. I mean to deserve it.”",
		"kept": "“It is done: I led every victory I swore to lead. The sword feels lighter now. Or I am stronger.”"},
	"Dorran": {"start": "“The big ones, Keeper: %d lairs of level 8 or more, or Behemoths. Small fights do not need a man who never lets go.”",
		"kept": "“Every one of them broke on my shield. Find me bigger ones.”"},
	"Mira": {"start": "“There are old forges under the ruins. I swear to search %d ruins and bring back what Kharzul left there.”",
		"kept": "“I found his hammers, his tongs, and a mould I broke without telling anyone. The oath is kept.”"},
	"Ysra": {"start": "“%d Passes, shrines or Gates, Keeper. I want a beacon lit on each one, so the island learns whose fire it is.”",
		"kept": "“The beacons are lit. From the highest one you can see the Godwell shining.”"},
	"Toma": {"start": "“I am a cook, not a soldier. But the lords who burned my village are still out there. I swear to beat %d rival lords.”",
		"kept": "“The oath is kept. I thought I would feel glad. I feel hungry. Let us eat.”"},
	"Odrin": {"start": "“A captain is only as good as his last voyage. I swear to lead %d victories, and bring every crew home.”",
		"kept": "“The voyages are done and the crews are home. Pour the salt, Keeper: Odrin keeps his word.”"},
	"Nerys": {"start": "“Lightning likes a tall target. I swear to strike down %d lairs of level 8 or more, or Behemoths.”",
		"kept": "“The storm has had its fill of giants. The oath is kept, and my hair is still standing up.”"},
	"Bram": {"start": "“The old harbours are ruins now, and something is moored in them. I swear to search %d ruins.”",
		"kept": "“Searched, every one. I brought back three anchors and a bell. The oath is kept.”"},
	"Kaya": {"start": "“A messenger needs roads. I swear to take %d Passes, shrines or Gates, and keep the roads through them open.”",
		"kept": "“The roads are open, and the wind runs along them. Oath kept, Keeper, and on time as always.”"},
	"Lio": {"start": "“My father fished for a lord who took half of every catch. I swear to beat %d rival lords.”",
		"kept": "“The oath is kept. The fishermen keep their catch now, and I keep my spear.”"},
	"Oona": {"start": "“I have healed for longer than you have lived, Keeper. Now I will lead: %d victories, and I will tend the field after each one.”",
		"kept": "“The victories are won and the wounded are mended. An old woman keeps her word.”"},
	"Fenn": {"start": "“The herd smells the big Hollow and wants to run at them. I swear we will: %d lairs of level 8 or more, or Behemoths.”",
		"kept": "“The herd ran, and the giants fell under it. Oath kept. Now they want grass.”"},
	"Sela": {"start": "“Sylvara's oldest groves are ruins now. I swear to search %d ruins and find what is still alive in them.”",
		"kept": "“I found a seedling in every one. Small, but alive. The oath is kept.”"},
	"Hale": {"start": "“A tree does not move, but its roots do. I swear to take %d Passes, shrines or Gates, and put down roots in each.”",
		"kept": "“My roots are in every one of them now. Let anybody try to pull them up.”"},
	"Pip": {"start": "“The rival lords think I am too small to notice. I swear to beat %d of them. They will notice.”",
		"kept": "“They noticed. Oath kept, Keeper. Can I go back in my hole now?”"},
	"Morvane": {"start": "“I led armies when I was alive. I swear to lead %d victories now that I am not, and see which life does it better.”",
		"kept": "“The dead one is better. Do not tell my living brother. The oath is kept.”"},
	"Vesper": {"start": "“Small things are easy to rob. I swear to bring down %d lairs of level 8 or more, or Behemoths. Bigger pockets.”",
		"kept": "“Every big pocket is empty. The oath is kept. You did not see me do it, which is the point.”"},
	"Silas": {"start": "“The dead in the ruins are restless, and I can hear them. I swear to search %d ruins and let them say what they need to say.”",
		"kept": "“They have said it. Most of it was about you, Keeper. All of it kind. The oath is kept.”"},
	"Edda": {"start": "“Every Pass and shrine needs a lantern after dark. I swear to take %d Passes, shrines or Gates, and hang one in each.”",
		"kept": "“The lanterns are hung. Anything that comes up those roads at night will see its own worst night first.”"},
	"Corin": {"start": "“Lords are afraid of the dark, did you know? I swear to beat %d rival lords, and I will bring my lantern.”",
		"kept": "“They were afraid of the lantern too. The oath is kept. Can I keep the lantern?”"},
	"Seraphine": {"start": "“The first knight of the order leads, or she is not first. I swear to lead %d victories, Keeper.”",
		"kept": "“The victories are written down and sealed. The oath stands kept, by the law and by the spear.”"},
	"Tavian": {"start": "“I swear to stand in front of %d of the worst: lairs of level 8 or more, or Behemoths. My soldiers stand behind me, and they come home.”",
		"kept": "“The giants are down, and nobody behind my shield fell. The oath is kept.”"},
	"Iria": {"start": "“The old courts are ruins, and their records rot in them. I swear to search %d ruins and copy out what is left.”",
		"kept": "“I have copied it all. Some of the laws were good. Most were about goats. The oath is kept.”"},
	"Aldric": {"start": "“I swear to take %d Passes, shrines or Gates. An old sergeant knows what a good wall is worth.”",
		"kept": "“Every one is taken. My knees hurt and my oath is kept.”"},
	"Benedikt": {"start": "“The rival lords have broken the old laws of the road. I swear to judge %d of them on the field.”",
		"kept": "“Judgment is done. The record shows every verdict, and the oath is kept.”"},
}
## The deeper-oath letters, each in the champion's voice: "start" when the deeper oath is sworn (%d: how many,
## SagaMore.oath2_goal), "kept" when it is kept. Each matches the champion's deeper kind (SagaMore.oath2_kind: two along
## Saga.OATH_ORDER from the first). A champion missing here reads the shared SagaMore.OATH2_SWORN / OATH2_KEPT.
const OATH2_LETTERS := {
	"Kael": {"start": "“My father's sword is dull from use, Keeper. They say Kharzul's own anvils lie in the ruins. I swear to search %d of them and find one worth the edge.”",
		"kept": "“I found one of Kharzul's anvils in the last ruin and gave my father's sword a new edge. Two oaths kept, and I still charge first.”"},
	"Dorran": {"start": "“The giants broke on my shield. Now give me a gate to hold, like the one that burned. %d Passes, shrines or Gates, Keeper, and I stand in each.”",
		"kept": "“Every one is taken and held. No gate burns while I stand in it. And no, I have not let go of the shield.”"},
	"Mira": {"start": "“The rival lords have built themselves fine halls. I pull down what others build. %d lords, Keeper, and I will whistle the whole way.”",
		"kept": "“Their halls are rubble and their banners are kindling. Two oaths kept. I whistled, I promise you.”"},
	"Ysra": {"start": "“The beacons are lit, but a fire must be fed. Let me lead %d victories, Keeper, and open every one with a burning arrow.”",
		"kept": "“Every victory had its burning arrow. The recruits say I breathe fire now. I have stopped telling them otherwise.”"},
	"Toma": {"start": "“After the lords, the big Hollow. One Behemoth would feed a camp for a year. %d lairs of level 8 or more, or Behemoths, and I bring the pot.”",
		"kept": "“The giants are down, and I sang over every one. Nobody would let me cook a Behemoth. I did ask. Second oath kept.”"},
	"Odrin": {"start": "“The sea left ships on dry land once, and the ruins kept them. I swear to search %d ruins and give every lost crew a proper farewell.”",
		"kept": "“Every wreck searched, every crew sent off with salt and a song. Merrowen will know them. Odrin keeps his word twice.”"},
	"Nerys": {"start": "“High places want lightning rods. I swear to take %d Passes, shrines or Gates, and plant a rod on each, so the storm knows where to strike.”",
		"kept": "“Every height is ours and every rod has been struck. The ships are safe, the enemy is not. Oath kept, hair still up.”"},
	"Bram": {"start": "“The rival lords sail as if the sea were theirs. Nothing gets past a breakwater, Keeper. I swear to beat %d of those lords.”",
		"kept": "“They came at me like waves and went back like foam. My anchor has a few new dents. Second oath kept.”"},
	"Kaya": {"start": "“The roads are open, so let us use them. I swear to lead %d victories, Keeper, and reach every field before the enemy does.”",
		"kept": "“Every victory led, and I was never late for one. The wind is tired. I am not. Two oaths kept, on time.”"},
	"Lio": {"start": "“Big fish need patience. I swear to bring down %d lairs of level 8 or more, or Behemoths. I wait, Keeper, and then I do not.”",
		"kept": "“I waited, and then I did not. The giants are down. My father would have called it a good season.”"},
	"Oona": {"start": "“Sylvara's first healers left their herbs in the ruins. I swear to search %d ruins before I forget what the herbs were for.”",
		"kept": "“Every ruin searched. I found the herbs, and I remembered. Flowers grow in the rubble now. Two oaths kept.”"},
	"Fenn": {"start": "“The herd needs pasture, and pasture needs holding. I swear to take %d Passes, shrines or Gates, and let the herd graze on each.”",
		"kept": "“The herd grazes on every one of them. Anybody who wants them back can ask the bulls. Oath kept.”"},
	"Sela": {"start": "“The rival lords burn Sylvara's groves for their hearths. I swear to beat %d of those lords, Keeper. One thorn each should do.”",
		"kept": "“It was one thorn each. Mostly. The groves will grow back, and the lords will not. Second oath kept.”"},
	"Hale": {"start": "“My roots are down. Now let me lead, slow and sure: %d victories, Keeper, and the forest walking behind me.”",
		"kept": "“Every victory led. Trees are slow, but they do not stop. My bark is thicker for it. Oath kept.”"},
	"Pip": {"start": "“Big things never look down. I swear to bring down %d lairs of level 8 or more, or Behemoths, from a hole nobody finds.”",
		"kept": "“None of them looked down. All of them fell over. Can I go back in my hole now? For real this time?”"},
	"Morvane": {"start": "“My family's tomb lies in one of the ruins, and I am not in it. I swear to search %d ruins and find out who is.”",
		"kept": "“I found the tomb. It was empty, which explains a great deal. The oath is kept. My brother need not know.”"},
	"Vesper": {"start": "“Passes and shrines have the best locks on the island. I swear to take %d Passes, shrines or Gates. You will not see me open them.”",
		"kept": "“Every lock picked, every gate yours, and nobody saw a thing. Oath kept, Keeper. You are welcome.”"},
	"Silas": {"start": "“The dead in the ruins gave me names: the lords who put them there. I swear to beat %d rival lords and tell the dead it is done.”",
		"kept": "“I told them. They were quiet for the first time in years. Two oaths kept, and the graves are resting.”"},
	"Edda": {"start": "“The roads are lit. Now let me walk ahead of the army: %d victories, Keeper, and every enemy sees its worst night before it sees us.”",
		"kept": "“Every victory led, every enemy shown its worst night. Mine is behind me now. Oath kept.”"},
	"Corin": {"start": "“The lantern burns the Hollow. The biggest Hollow too, I bet. I swear to beat %d lairs of level 8 or more, or Behemoths!”",
		"kept": "“The giants were scared of the lantern too! Two oaths kept. Now can I keep the lantern?”"},
	"Seraphine": {"start": "“The order's first chapter-houses are ruins now. I swear to search %d ruins and bring back our first rule, word for word.”",
		"kept": "“The first rule is found and sealed. The order stands on it again. The oath is kept, by the law and by the spear.”"},
	"Tavian": {"start": "“A shield needs a wall behind it. I swear to take %d Passes, shrines or Gates, so my soldiers have somewhere safe to stand.”",
		"kept": "“Every one taken, and nobody behind me fell. Two oaths, and not one grave. Kept.”"},
	"Iria": {"start": "“I have the old laws copied, and the rival lords have broken most of them. I swear to beat %d lords and read them the charges.”",
		"kept": "“The charges were read and the lords beaten. Not one charge was about goats. Second oath kept, in writing.”"},
	"Aldric": {"start": "“Three routs turned, and I am not finished. I swear to lead %d victories, Keeper. My knees will complain. Ignore them.”",
		"kept": "“Every victory led and not one rout. My knees did complain. I ignored them. Two oaths kept.”"},
	"Benedikt": {"start": "“The worst Hollow answer to no law. I swear to bring down %d lairs of level 8 or more, or Behemoths. Some cases need a heavy sentence.”",
		"kept": "“Sentence carried out on every one. The court rises. Two oaths kept, and the record is closed.”"},
}
