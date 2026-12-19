class_name SagaTwo
## The second saga of each god and the rival alliances' own short sagas (19 Dec 2026, design). Words and goals here,
## the rules that use them in saga.gd (Saga.chain_key, _tick_rivals).
## A god's second saga opens once its first is finished (in any Age you play that god again, or straight on). Its goal
## is of another kind than the first: Kharzul and Nocthis humble a rival, Merrowen looks for a lost relic, Sylvara and
## Solenne make a pact with another god. Its end gives a gift for every Age, a banner of its own, Sigils, Ichor and an
## 8-hour speed-up. Its steps count events (`ev`, Game.note) or read the realm (`st`), like the first.

const CHAINS := {
	"ember": {"name": "The Saga of the Cold Forge", "gift": {"loot": 1.1}, "gift_text": "+10% loot from the Hollow in every Age",
		"title": "Hammer of Kharzul", "banner": "forge",
		"end": "“The Marshal has my iron, Keeper, and now she knows whose it was. Let her keep it. I have better: I have you.”", "steps": [
		{"ev": "lord_win", "n": 3, "text": "Someone on this island is using my old iron, Keeper. I can smell it on the wind. Beat three rival lords and bring me a blade of theirs."},
		{"ev": "caravan", "n": 2, "text": "Covenant blades, every one, and stamped with my brand. Their carts carry my forge-iron to the front. Stop two caravans on the roads."},
		{"ev": "hunt", "n": 15, "text": "Varga Ironvow found my cold forge under the mountain and lit it again. The Hollow came to the light like moths. Burn fifteen lairs before they reach your walls."},
		{"ev": "siege", "n": 1, "text": "She builds siege engines out of my old hammers. Break one of her sieges, and let her hear what my iron sounds like against her."},
		{"ev": "behemoth", "n": 2, "text": "The fire under her forge woke two Behemoths. They are mine to answer for. Kill two, Keeper, and I will feel lighter."},
		{"ev": "capture", "n": 3, "text": "Take three Passes or shrines. Every road you hold is a road her iron cannot travel."},
		{"ev": "gate", "n": 2, "text": "Now the Gates. Take two of them, or the Heart, and stand where the Marshal can see you."},
		{"st": "gates", "n": 2, "text": "Hold two Gates at the same time, Keeper. Let her look at them, and at you, and put her hammer down."}]},
	"tide": {"name": "The Saga of the Pearl Below", "gift": {"train_speed": 1.08}, "gift_text": "+8% training speed in every Age",
		"title": "Pearl-finder of Merrowen", "banner": "pearl",
		"end": "“My pearl, darling. Wet and cold and mine again. I will not wear it. I will keep it on the windowsill, where the light can find it.”", "steps": [
		{"ev": "ruin", "n": 3, "text": "When my court drowned, darling, my crown went down with it. The pearl at its heart was the first thing I ever made. Search three ruins: the tide washes things into odd places."},
		{"ev": "tiding", "n": 2, "text": "People talk, and some of them have seen a pearl that glows at night. Answer two of the day's tidings and listen to what the island says."},
		{"ev": "caravan", "n": 2, "text": "A merchant sold a glowing pearl to a caravan, and the caravan sold it on. Find two caravans and ask them, politely or not."},
		{"ev": "gather", "n": 40000, "text": "The pearl is heavy with the sea. It pulls at the land around it. Bring forty thousand in from the fields and see where they come up short."},
		{"ev": "vault", "n": 1, "text": "There. Under a ruin, in a deep vault, where the Hollow keep what they steal. Break into one deep vault, darling. Mind the water."},
		{"ev": "behemoth", "n": 1, "text": "Not that vault. The Drowned Choir swallowed my pearl a long time ago, and it still sings with my voice. Kill one Behemoth, and I will hear whether it was the right one."},
		{"ev": "power", "n": 6, "text": "It was. The pearl is loose and rolling toward the deep. Call on me six times and I will pull the tide the other way."},
		{"st": "sanctum", "n": 22, "text": "Raise your Sanctum to level 22, darling. A pearl should have a high place to rest, above the water."}]},
	"verdant": {"name": "The Saga of the Grafted Bough", "gift": {"production": 1.06}, "gift_text": "+6% production in every Age",
		"title": "Grafter of Sylvara", "banner": "bough",
		"end": "“Look, little one: iron leaves on a green branch. Kharzul cried when he saw it. Do not tell him I told you.”", "steps": [
		{"ev": "collect", "n": 12, "text": "Little one, I want to grow something new: a branch of mine grafted onto a branch of Kharzul's forge-tree. Gather your city's harvest twelve times; we will need the strength."},
		{"ev": "tiding", "n": 3, "text": "A graft needs a promise from both sides. Kharzul will not speak to me. Answer three of the day's tidings, and let the island carry my message to him."},
		{"ev": "hunt", "n": 15, "text": "He answered! He wants proof that my roots can stand his fire. Burn fifteen Hollow lairs without burning a single field."},
		{"ev": "capture", "n": 3, "text": "Now a place for the graft: high, open, near his mountains. Take three Passes or shrines and I will choose among them."},
		{"ev": "champion_win", "n": 12, "text": "Your champions will carry the cutting there. Let them lead twelve victories on the way."},
		{"ev": "defend", "n": 2, "text": "The Hollow smell something new growing and come to eat it. Hold your walls twice, little one."},
		{"ev": "heal", "n": 80, "text": "The graft took, and it hurts, as new growth does. Heal eighty of your wounded while the bark closes."},
		{"st": "sanctum", "n": 22, "text": "Raise your Sanctum to level 22, so the grafted bough can lean on it while it grows."}]},
	"umbra": {"name": "The Saga of the Unlit Lamp", "gift": {"faith": 1.06}, "gift_text": "+6% Faith in every Age",
		"title": "Lamp-bearer of Nocthis", "banner": "lamp",
		"end": "“The Lady has no more secrets of mine to sell. I almost miss her. Almost.”", "steps": [
		{"ev": "tiding", "n": 2, "text": "Lady Ondine Moonmere keeps a lamp that never burns, Keeper. Inside it she keeps a secret of mine. Answer two of the day's tidings; her spies are in every one of them."},
		{"ev": "lord_win", "n": 4, "text": "Her letters go through the rival lords. Beat four of them, and read what they carried."},
		{"ev": "power", "n": 6, "text": "Say my name in the dark six times. I want her to feel me reading over her shoulder."},
		{"ev": "siege", "n": 1, "text": "She knows. Her soldiers are already at your places. Break one siege and send her captain home with an empty lamp-case."},
		{"ev": "caravan", "n": 2, "text": "The lamp travels in a caravan, never the same one twice. Stop two caravans, and look under the silk."},
		{"ev": "vault", "n": 1, "text": "Not in the caravans. She hid it where I hid my own secrets once: in a deep vault. Break into one."},
		{"ev": "behemoth", "n": 1, "text": "The Bone Bell guards it. Of course it does. Kill one Behemoth, Keeper, and bring me the lamp."},
		{"ev": "gate", "n": 2, "text": "I will light it at the Godwell, where everyone can see. Take two Gates, or the Heart. Let the secret burn where it started."}]},
	"aurum": {"name": "The Saga of the Second Law", "gift": {"attack": 1.06}, "gift_text": "+6% attack in every Age",
		"title": "Witness of Solenne", "banner": "law",
		"end": "“Two signatures, Keeper: mine, and a shaky one in soot. Kharzul writes like a bear. The law is good.”", "steps": [
		{"ev": "research", "n": 5, "text": "My one-Age law stands, Keeper. But a law needs a second law to keep it honest. I want Kharzul to sign it with me. Start five research projects; we must write it well."},
		{"ev": "build", "n": 10, "text": "A law needs a hall. Start ten builds, square and true."},
		{"ev": "tiding", "n": 3, "text": "Kharzul does not read letters. He reads deeds. Answer three of the day's tidings, fairly, and the island will tell him."},
		{"ev": "capture", "n": 4, "text": "He wants to see the law hold on the roads. Take four Passes or shrines under my seal."},
		{"ev": "siege", "n": 1, "text": "An alliance laughs at our law and besieges what you hold. Break one siege. Laughter is not a defence."},
		{"ev": "caravan", "n": 2, "text": "Kharzul asks for iron as his price. Find two caravans and take it for him, lawfully if you can."},
		{"ev": "champion_win", "n": 12, "text": "Your champions will witness the signing. Let them lead twelve victories, so their names mean something on the page."},
		{"st": "gates", "n": 2, "text": "We sign at the Godwell. Hold two Gates at the same time, Keeper, and let both gods walk in under your banner."}]},
}
const END_REWARD := {"sigils": 30, "ichor": 100, "h8": 1}
const BANNERS := [["forge", "Cold-forge red"], ["pearl", "Pearl white"], ["bough", "Grafted green"], ["lamp", "Unlit violet"], ["law", "Second-law gold"]]
const BANNER_COL := {"forge": Color(0.75, 0.22, 0.12), "pearl": Color(0.92, 0.94, 0.97), "bough": Color(0.38, 0.62, 0.3),
		"lamp": Color(0.45, 0.3, 0.62), "law": Color(0.95, 0.78, 0.35)}

## Each rival alliance's own story while you are at war with them (or they bargain with you): three letters from
## their leader, then an ending by what you did. Accepted their truce and kept it: alliance. Accepted it and then raided
## one of their caravans during it (the caravan letter warns): betrayal. Broke two of their sieges: defeat. Else they boast.
const RIVAL_SAGA := [
	{"name": "The Marshal's Last Campaign", "ch": [
		"“Keeper. You will have heard of me. Twenty years I have marched for the Covenant, and never lost a field. I do not intend to start with you. Varga Ironvow.”",
		"“My father was a smith in Anvilhold. Ashmaw ate the city, and him in it. I was nine. I learned that iron is the only thing that stays. That is why we keep what we take. Varga.”",
		"“My captains say you fight well. My captains are paid to say what is true. I find that I would rather not have heard it. Varga.”"],
		"ally": "“A truce kept is a contract, and the Covenant honours contracts. From today our banners stand beside yours. Do not make me regret the ink. Varga Ironvow, your ally.”",
		"betray": "“You took our Timber's worth of peace and broke it on our caravans. The Covenant does not forget a broken contract. Neither do I. Varga.”",
		"defeat": "“Two sieges broken. My engineers are dead or ashamed. I am going home to Anvilhold's ashes to think. Keep the field, Keeper; you earned it. Varga.”",
		"triumph": "“The campaign is over and the Covenant still stands where it stood. Twenty years, and never lost a field. Varga Ironvow.”"},
	{"name": "The Lady's Wager", "ch": [
		"“Dear Keeper, a confession: I wagered my sister a pearl that you would not last the Age. Do prove me wrong; I dislike that sister. Ondine.”",
		"“The House of the Drowned Moon was a court once, under the sea, before Merrowen drowned it. We are what floated up. We are very good at floating. Ondine.”",
		"“My sister says you are winning. My sister is a liar, but she is rarely wrong. How tiresome. Ondine.”"],
		"ally": "“Dear Keeper, you signed and you kept your word to the letter. I shall have to buy my sister a new pearl. From now on the House counts you a friend. Lady Ondine Moonmere.”",
		"betray": "“Dear Keeper, you signed our peace and then raided our caravans under it. The moon forgets no debt. Neither, I am afraid, do I. Ondine.”",
		"defeat": "“Our sieges broke on your walls, Keeper, twice. I have lost the wager and my sister is unbearable. Well played. Ondine.”",
		"triumph": "“The war is over and the House is still afloat. My sister owes me a pearl. Do write. Ondine.”"},
	{"name": "The Thorn's Bargain", "ch": [
		"“Friend! Grell here. Everyone else is busy killing you; I thought I would see if there is money in it. There is always money in it. Grell.”",
		"“I was a bandit, friend, on the timber road. Then I noticed the lords were the bigger bandits, and better paid. So I founded an alliance. Grell.”",
		"“Business is slow. Your caravan guards are too good. I may have to start being honest. Grell.”"],
		"ally": "“A deal kept, friend! You have no idea how rare that is. The Thornbound will look the other way for you, for good. Grell Thornhand.”",
		"betray": "“You paid the toll and robbed the toll-house. Friend, that is my move. Nobody steals my moves. Grell.”",
		"defeat": "“Two of my sieges broken, and my best thieves in your cells. I am retiring, friend. For a week. Grell.”",
		"triumph": "“Another Age, another profit. No hard feelings, friend. Grell Thornhand.”"},
]
const RIVAL_DAYS := 3            # a letter every so many days from the start of the story
const RIVAL_END := 55            # the war's last day: every story still open ends here
const RIVAL_REWARD := {"ally": {"ichor": 40, "h1": 1}, "defeat": {"sigils": 15, "relics": 20}, "betray": {"sigils": 8}, "triumph": {}}
const RIVAL_NOTE := {
	"ally": "Their alliance is with you now: they will not raid, besiege or storm your places for the rest of the Age.",
	"defeat": "They are beaten, and their Dominion pays for it.",
	"betray": "They will not forgive it: their next siege comes at once.",
	"triumph": "",
}
