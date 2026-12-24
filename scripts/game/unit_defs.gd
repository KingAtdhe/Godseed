class_name UnitDefs
extends RefCounted
## Every unit in the game: the 20 troops (4 classes x 5 tiers), the domain elites, the 25 champions and the god
## bodies. Stats follow the GDD Balance tab (class base stats x tier multipliers); `make(id)` builds a ready Unit.
##
## Battle numbers from GDD numbers: health x7.5, damage per second = attack x0.7 (x0.6 for ranged, who fight from
## safety), defence as in the GDD formula (damage x 100 / (100 + defence)), counters 1.2 / 0.8
## (infantry > cavalry > archers > infantry), siege x0.5 against troops and x2 against structures.

const CLASSES := ["infantry", "cavalry", "archers", "siege"]
const BASE := {   # GDD "Base stats at T1"
	"infantry": {"atk": 10.0, "def": 14.0, "hp": 16.0, "speed": 1.0, "load": 10,
			"cost": {"grain": 40, "timber": 30}, "time": 12.0},
	"cavalry": {"atk": 14.0, "def": 9.0, "hp": 12.0, "speed": 1.9, "load": 8,
			"cost": {"grain": 50, "stone": 30}, "time": 14.0},
	"archers": {"atk": 15.0, "def": 8.0, "hp": 10.0, "speed": 1.05, "load": 6,
			"cost": {"grain": 40, "timber": 40}, "time": 12.0},
	"siege": {"atk": 6.0, "def": 6.0, "hp": 12.0, "speed": 0.7, "load": 4,
			"cost": {"grain": 30, "timber": 60, "stone": 30}, "time": 20.0},
}
const TIER_STAT := [1.0, 1.6, 2.6, 4.2, 6.5]
## Defence grows slower than health and attack, or high-tier infantry would shrug off the archers meant to beat it.
const TIER_DEF := [1.0, 1.5, 2.2, 3.1, 4.2]
## What a troop counts for next to infantry of its tier when armies are weighed (measured: truth_probe.gd).
const CLASS_WORTH := {"infantry": 0.95, "cavalry": 1.0, "archers": 1.1, "siege": 0.6}
const TIER_COST := [1.0, 1.8, 3.2, 5.5, 9.0]
const TIER_TIME := [1.0, 1.5, 2.2, 3.3, 5.0]
const STAGES := ["Seed", "Sapling", "Awakened", "Exalted", "Ascendant"]
## Faith earned (lifetime) to reach each stage: the GDD's (real time since 15 Dec 2026).
const STAGE_FAITH := [0, 2000, 20000, 120000, 450000]
## A god grows with its stage: health and damage x this (Seed .. Ascendant).
const GOD_GROWTH := [1.0, 1.0, 1.05, 2.2, 3.7]
## Every god body is x this: since the motion pass a blow finds its target more often (17 Dec 2026).
const GOD_BASE := 0.87
## A rarer champion costs more Sigils and is stronger: health, damage and skill x this.
const RARITY := {"Rare": 1.0, "Epic": 1.2, "Legendary": 1.4}
## Two armies share a field of at most 2 x LINE troops (and their leaders). Each one shown carries the others of its
## type: health and damage x sent / shown, so an army of any size fights with its whole strength. Leaders (your god
## and champions, the boss of a host) grow with the army around them: x troops / LINE (never less than 1).
const LINE := 21
## Grain an hour a troop eats, by tier.
const UPKEEP := [2, 3, 5, 7, 10]
const BEATS := {"infantry": "cavalry", "cavalry": "archers", "archers": "infantry"}

const HP_SCALE := 7.5
const DPS_SCALE := 0.7
const RANGED_DPS := 0.6

## Weapon kinds: blade = grip just below the guard; short = one-handed haft held at the butt (axe, hammer, mace);
## pole = held a third of the way up (spear, staff, halberd); lance = held near the butt, couched;
## bow = left hand, middle; shield = left forearm; held = carried in the hand by its middle (lantern, tome, horn);
## quiver = on the back.
const T := "res://art/troops/"
const C := "res://art/champions/"
const G := "res://art/gods/"

## Troops. Units with a hand-made scene (T1) keep it; the rest are built from their rigged model.
const TROOPS := {
	"Militia": {"name": "Militia", "cls": "infantry", "tier": 1, "scene": "Militia"},
	"Spearmen": {"name": "Spearmen", "cls": "infantry", "tier": 2, "sk": T + "troop_spearmen/SK_Spearmen.glb",
			"weapons": [[T + "troop_spearmen_spear/SM_SpearmenSpear.glb", "pole"],
					[T + "troop_spearmen_shield/SM_SpearmenShield.glb", "shield"]]},
	"Shieldwardens": {"name": "Shieldwardens", "cls": "infantry", "tier": 3,
			"sk": T + "troop_shieldwardens/SK_Shieldwardens.glb",
			"weapons": [[T + "troop_shieldwardens_axe/SM_ShieldwardensAxe.glb", "short"],
					[T + "troop_shieldwardens_shield/SM_ShieldwardensShield.glb", "shield"]]},
	"Templars": {"name": "Templars", "cls": "infantry", "tier": 4, "sk": T + "troop_templars/SK_Templars.glb",
			"weapons": [[T + "troop_templars_sword/SM_TemplarsSword.glb", "blade"],
					[T + "troop_templars_shield/SM_TemplarsShield.glb", "shield"]]},
	"Godguard": {"name": "Godguard", "cls": "infantry", "tier": 5, "sk": T + "troop_godguard/SK_Godguard.glb",
			"weapons": [[T + "troop_godguard_halberd/SM_GodguardHalberd.glb", "pole"]]},
	"Outrider": {"name": "Outrider", "cls": "cavalry", "tier": 1, "scene": "Outrider"},
	"Lancers": {"name": "Lancers", "cls": "cavalry", "tier": 2, "sk": T + "troop_lancers_rider/SK_LancersRider.glb",
			"mount": T + "troop_lancers_horse/SK_LancersHorse.glb",
			"weapons": [[T + "troop_lancers_lance/SM_LancersLance.glb", "lance"]]},
	"Knights": {"name": "Knights", "cls": "cavalry", "tier": 3, "sk": T + "troop_knights_rider/SK_KnightsRider.glb",
			"mount": T + "troop_knights_horse/SK_KnightsHorse.glb",
			"weapons": [[T + "troop_knights_lance/SM_KnightsLance.glb", "lance"],
					[T + "troop_knights_shield/SM_KnightsShield.glb", "shield"]]},
	"DreadRiders": {"name": "Dread Riders", "cls": "cavalry", "tier": 4,
			"sk": T + "troop_dreadriders_rider/SK_DreadridersRider.glb",
			"mount": T + "troop_dreadriders_horse/SK_DreadridersHorse.glb",
			"weapons": [[T + "troop_dreadriders_flail/SM_DreadridersFlail.glb", "short"]]},
	"Paragons": {"name": "Paragons", "cls": "cavalry", "tier": 5,
			"sk": T + "troop_paragons_rider/SK_ParagonsRider.glb",
			"mount": T + "troop_paragons_horse/SK_ParagonsHorse.glb",
			"weapons": [[T + "troop_paragons_lance/SM_ParagonsLance.glb", "pole"]]},
	"Slinger": {"name": "Slinger", "cls": "archers", "tier": 1, "scene": "Slinger"},
	"Bowmen": {"name": "Bowmen", "cls": "archers", "tier": 2, "sk": T + "troop_bowmen/SK_Bowmen.glb", "shoot": "arrow",
			"weapons": [[T + "troop_bowmen_bow/SM_BowmenBow.glb", "bow"],
					[T + "troop_bowmen_quiver/SM_BowmenQuiver.glb", "quiver"]]},
	"Longbows": {"name": "Longbows", "cls": "archers", "tier": 3, "sk": T + "troop_longbows/SK_Longbows.glb",
			"shoot": "arrow", "weapons": [[T + "troop_longbows_longbow/SM_LongbowsLongbow.glb", "bow"]]},
	"Arbalests": {"name": "Arbalests", "cls": "archers", "tier": 4, "sk": T + "troop_arbalests/SK_Arbalests.glb",
			"shoot": "bolt", "weapons": [[T + "troop_arbalests_crossbow/SM_ArbalestsCrossbow.glb", "crossbow"]]},
	"Starshot": {"name": "Starshot Archers", "cls": "archers", "tier": 5, "sk": T + "troop_starshot/SK_Starshot.glb",
			"shoot": "arrow", "weapons": [[T + "troop_starshot_bow/SM_StarshotBow.glb", "bow"]]},
	"Ram": {"name": "Ram", "cls": "siege", "tier": 1, "scene": "Ram"},
	"Catapult": {"name": "Catapults", "cls": "siege", "tier": 2, "sm": T + "troop_catapult/SM_Catapult.glb", "arm": "catapult",
			"scale": 0.75, "shoot": "boulder", "range": 12.0},
	"Trebuchet": {"name": "Trebuchets", "cls": "siege", "tier": 3, "sm": T + "troop_trebuchet/SM_Trebuchet.glb", "arm": "trebuchet", "turn": PI,
			"scale": 0.7, "shoot": "boulder", "range": 15.0},
	"SiegeTower": {"name": "Siege Towers", "cls": "siege", "tier": 4, "sm": T + "troop_siegetower/SM_Siegetower.glb", "turn": -PI * 0.5,
			"scale": 0.6, "melee": true},
	"TitanEngine": {"name": "Titan Engines", "cls": "siege", "tier": 5,
			"sm": T + "troop_titanengine/SM_Titanengine.glb", "turn": -PI * 0.5, "scale": 0.6, "shoot": "boulder", "range": 13.0},
	"EmberSapling": {"name": "Ember Sapling", "cls": "infantry", "tier": 1, "scene": "EmberSapling", "special": true},
	# domain elites: T5 numbers plus a trait
	"Ashborn": {"name": "Ashborn Berserkers", "cls": "infantry", "tier": 5, "elite": "ember",
			"sk": T + "elite_ashborn/SK_EliteAshborn.glb", "trait": "berserk",
			"weapons": [[T + "elite_ashborn_axes/SM_EliteAshbornAxes.glb", "short"]]},
	"Stormriders": {"name": "Stormriders", "cls": "cavalry", "tier": 5, "elite": "tide",
			"sk": T + "elite_stormriders_rider/SK_EliteStormridersRider.glb",
			"mount": T + "elite_stormriders_mount/SK_EliteStormridersMount.glb", "trait": "swift",
			"weapons": [[T + "elite_stormriders_trident/SM_EliteStormridersTrident.glb", "pole"]]},
	"Rootbreaker": {"name": "Rootbreaker Treants", "cls": "siege", "tier": 5, "elite": "verdant",
			"sk": T + "elite_rootbreaker/SK_EliteRootbreaker.glb", "trait": "regrow", "full": true, "mul": {"atk": 1.7, "def": 2.2, "hp": 1.6}, "scale": 0.8},
	"Veil": {"name": "Veil Archers", "cls": "archers", "tier": 5, "elite": "umbra", "sk": T + "elite_veil/SK_EliteVeil.glb",
			"shoot": "arrow", "trait": "veiled", "weapons": [[T + "elite_veil_bow/SM_EliteVeilBow.glb", "bow"]]},
	"Sunguard": {"name": "Sunguard Phalanx", "cls": "infantry", "tier": 5, "elite": "aurum",
			"sk": T + "elite_sunguard/SK_EliteSunguard.glb", "trait": "phalanx",
			"weapons": [[T + "elite_sunguard_spear/SM_EliteSunguardSpear.glb", "pole"],
					[T + "elite_sunguard_shield/SM_EliteSunguardShield.glb", "shield"]]},
}
## The order troops appear in panels: class by class, tier by tier, then the elites.
const TROOP_ORDER := ["Militia", "Spearmen", "Shieldwardens", "Templars", "Godguard",
		"Outrider", "Lancers", "Knights", "DreadRiders", "Paragons",
		"Slinger", "Bowmen", "Longbows", "Arbalests", "Starshot",
		"Ram", "Catapult", "Trebuchet", "SiegeTower", "TitanEngine",
		"EmberSapling", "Ashborn", "Stormriders", "Rootbreaker", "Veil", "Sunguard"]

## Champions (GDD Content): domain, rarity, class they lead best, and the kind of active skill.
## skill: strike = heavy hit on the target and those around it; volley = hits up to 3 enemies; heal = heals the
## march; guard = allies take less damage; rally = allies deal more damage.
const CHAMPIONS := {
	"Kael": {"name": "Kael Ashbrand", "domain": "ember", "rarity": "Legendary", "skill": "strike",
			"skill_name": "Burning Charge", "weapons": [[C + "champ_kael_sword/SM_KaelSword.glb", "blade"]]},
	"Dorran": {"name": "Dorran Slagfist", "domain": "ember", "rarity": "Epic", "skill": "guard",
			"skill_name": "Molten Bulwark", "weapons": [[C + "champ_dorran_hammer/SM_DorranHammer.glb", "short"],
					[C + "champ_dorran_shield/SM_DorranShield.glb", "shield"]]},
	"Mira": {"name": "Mira Cinderhook", "domain": "ember", "rarity": "Epic", "skill": "strike",
			"skill_name": "Wallbreaker", "weapons": [[C + "champ_mira_hook/SM_MiraHook.glb", "short"]]},
	"Ysra": {"name": "Ysra Embertongue", "domain": "ember", "rarity": "Rare", "skill": "volley", "shoot": "arrow",
			"skill_name": "Flame Volley", "weapons": [[C + "champ_ysra_bow/SM_YsraBow.glb", "bow"]]},
	"Toma": {"name": "Toma Hearthkeeper", "domain": "ember", "rarity": "Rare", "skill": "heal", "cast": true,
			"skill_name": "Hearth Song", "weapons": [[C + "champ_toma_staff/SM_TomaStaff.glb", "pole"]]},
	"Odrin": {"name": "Odrin Saltblade", "domain": "tide", "rarity": "Legendary", "skill": "strike",
			"skill_name": "Riptide Charge", "weapons": [[C + "champ_odrin_cutlass/SM_OdrinCutlass.glb", "blade"]]},
	"Nerys": {"name": "Nerys Stormcall", "domain": "tide", "rarity": "Epic", "skill": "volley", "cast": true,
			"skill_name": "Chain Lightning", "weapons": [[C + "champ_nerys_staff/SM_NerysStaff.glb", "pole"]]},
	"Bram": {"name": "Bram Tidewarden", "domain": "tide", "rarity": "Epic", "skill": "guard",
			"skill_name": "Breakwater", "weapons": [[C + "champ_bram_anchor/SM_BramAnchor.glb", "short"]]},
	"Kaya": {"name": "Kaya Driftwind", "domain": "tide", "rarity": "Rare", "skill": "rally",
			"skill_name": "Tailwind", "weapons": [[C + "champ_kaya_horn/SM_KayaHorn.glb", "held"]]},
	"Lio": {"name": "Lio Wavecutter", "domain": "tide", "rarity": "Rare", "skill": "guard",
			"skill_name": "Undertow", "weapons": [[C + "champ_lio_spear/SM_LioSpear.glb", "pole"]]},
	"Oona": {"name": "Oona Briarheart", "domain": "verdant", "rarity": "Legendary", "skill": "heal", "cast": true,
			"skill_name": "Bloom", "weapons": [[C + "champ_oona_staff/SM_OonaStaff.glb", "pole"]]},
	"Fenn": {"name": "Fenn Wildhorn", "domain": "verdant", "rarity": "Epic", "skill": "volley",
			"skill_name": "Stampede", "weapons": [[C + "champ_fenn_axe/SM_FennAxe.glb", "short"]]},
	"Sela": {"name": "Sela Thornweave", "domain": "verdant", "rarity": "Epic", "skill": "volley", "shoot": "arrow",
			"skill_name": "Thorn Rain", "weapons": [[C + "champ_sela_bow/SM_SelaBow.glb", "bow"]]},
	"Hale": {"name": "Hale Barkhide", "domain": "verdant", "rarity": "Rare", "skill": "guard",
			"skill_name": "Barkskin", "weapons": [[C + "champ_hale_club/SM_HaleClub.glb", "short"]]},
	"Pip": {"name": "Pip Mossfoot", "domain": "verdant", "rarity": "Rare", "skill": "guard", "shoot": "stone",
			"skill_name": "Burrow", "weapons": [[C + "champ_pip_sling/SM_PipSling.glb", "held"]]},
	"Morvane": {"name": "Morvane the Pale", "domain": "umbra", "rarity": "Legendary", "skill": "strike",
			"shoot": "arrow", "skill_name": "Night Arrows", "weapons": [[C + "champ_morvane_bow/SM_MorvaneBow.glb", "bow"]]},
	"Vesper": {"name": "Vesper Shade", "domain": "umbra", "rarity": "Epic", "skill": "strike",
			"skill_name": "Shadowstep", "weapons": [[C + "champ_vesper_daggers/SM_VesperDaggers.glb", "blade"]]},
	"Silas": {"name": "Silas Gravewhisper", "domain": "umbra", "rarity": "Epic", "skill": "heal", "cast": true,
			"skill_name": "Soul Tithe", "weapons": [[C + "champ_silas_staff/SM_SilasStaff.glb", "pole"]]},
	"Edda": {"name": "Edda Nightwick", "domain": "umbra", "rarity": "Rare", "skill": "rally", "cast": true,
			"skill_name": "Dread", "weapons": [[C + "champ_edda_lantern/SM_EddaLantern.glb", "held"]]},
	"Corin": {"name": "Corin Bonelantern", "domain": "umbra", "rarity": "Rare", "skill": "strike",
			"skill_name": "Lantern Light", "weapons": [[C + "champ_corin_axe/SM_CorinAxe.glb", "short"],
					[C + "champ_corin_lantern/SM_CorinLantern.glb", "held"]]},
	"Seraphine": {"name": "Seraphine Dawnspear", "domain": "aurum", "rarity": "Legendary", "skill": "guard",
			"skill_name": "Sunspear", "weapons": [[C + "champ_seraphine_spear/SM_SeraphineSpear.glb", "pole"],
					[C + "champ_seraphine_shield/SM_SeraphineShield.glb", "shield"]]},
	"Tavian": {"name": "Tavian Goldhelm", "domain": "aurum", "rarity": "Epic", "skill": "guard",
			"skill_name": "Aegis", "weapons": [[C + "champ_tavian_mace/SM_TavianMace.glb", "short"],
					[C + "champ_tavian_shield/SM_TavianShield.glb", "shield"]]},
	"Iria": {"name": "Iria Sunquill", "domain": "aurum", "rarity": "Epic", "skill": "rally", "cast": true,
			"skill_name": "Decree", "weapons": [[C + "champ_iria_tome/SM_IriaTome.glb", "held"]]},
	"Aldric": {"name": "Aldric Brightshield", "domain": "aurum", "rarity": "Rare", "skill": "guard",
			"skill_name": "Rally Cry", "weapons": [[C + "champ_aldric_sword/SM_AldricSword.glb", "blade"],
					[C + "champ_aldric_shield/SM_AldricShield.glb", "shield"]]},
	"Benedikt": {"name": "Benedikt Lawbringer", "domain": "aurum", "rarity": "Rare", "skill": "rally", "cast": true,
			"skill_name": "Order", "weapons": [[C + "champ_benedikt_staff/SM_BenediktStaff.glb", "pole"]]},
}
const CHAMPION_ORDER := ["Kael", "Dorran", "Mira", "Ysra", "Toma", "Odrin", "Nerys", "Bram", "Kaya", "Lio",
		"Oona", "Fenn", "Sela", "Hale", "Pip", "Morvane", "Vesper", "Silas", "Edda", "Corin",
		"Seraphine", "Tavian", "Iria", "Aldric", "Benedikt"]

## Domains: the god's name, the Seed, the Sapling-stage body and the two Awakened bodies (Aspect A / B).
const DOMAINS := {
	"ember": {"name": "Ember", "god": "Kharzul, the Burning Hand", "col": Color(1.0, 0.45, 0.12),
			"seed": "EmberSeed", "sapling": "EmberSapling", "bodies": ["Flameborn", "Kilnwalker"], "elite": "Ashborn"},
	"tide": {"name": "Tide", "god": "Merrowen, the Drowned Crown", "col": Color(0.25, 0.7, 1.0),
			"seed": G + "god_tide_seed/SM_TideSeed.glb", "sapling": "TideSapling", "bodies": ["Leviathan", "Tempest"],
			"elite": "Stormriders"},
	"verdant": {"name": "Verdant", "god": "Sylvara, Mother of Roots", "col": Color(0.4, 0.85, 0.3),
			"seed": G + "god_verdant_seed/SM_VerdantSeed.glb", "sapling": "VerdantSapling",
			"bodies": ["Elderwood", "Huntmother"], "elite": "Rootbreaker"},
	"umbra": {"name": "Umbra", "god": "Nocthis, the Last Whisper", "col": Color(0.6, 0.45, 1.0),
			"seed": G + "god_umbra_seed/SM_UmbraSeed.glb", "sapling": "UmbraSapling", "bodies": ["Reaper", "Wraithlord"],
			"elite": "Veil"},
	"aurum": {"name": "Aurum", "god": "Solenne, the Lawgiver", "col": Color(1.0, 0.82, 0.3),
			"seed": G + "god_aurum_seed/SM_AurumSeed.glb", "sapling": "AurumSapling", "bodies": ["Sunknight", "Radiant"],
			"elite": "Sunguard"},
}
const DOMAIN_ORDER := ["ember", "tide", "verdant", "umbra", "aurum"]
## hp / dmg: a body's own share of the common numbers (casters fight from safety, so they hit softer).
## God bodies (the god marches as a hero; scaled down from their 5 m showcase size for the battlefield).
const GODS := {
	"Flameborn": {"name": "Flameborn", "scene": "Flameborn", "hp": 1.15, "dmg": 1.4},
	"Kilnwalker": {"name": "Kilnwalker", "hp": 1.3, "dmg": 1.1, "sk": G + "god_ember_kilnwalker/SK_EmberKilnwalker.glb",
			"weapons": [[G + "god_ember_kilnwalker_hammer/SM_EmberKilnwalkerHammer.glb", "short"]]},
	"Leviathan": {"name": "Leviathan", "hp": 1.25, "sm": G + "god_tide_leviathan/SM_TideLeviathan.glb", "float": "serpent"},
	"Tempest": {"name": "Tempest", "dmg": 0.55, "sm": G + "god_tide_tempest/SM_TideTempest.glb", "float": "storm", "cast": true,
			"weapons_static": [G + "god_tide_tempest_trident/SM_TideTempestTrident.glb"]},
	"Elderwood": {"name": "Elderwood", "sk": G + "god_verdant_elderwood/SK_VerdantElderwood.glb"},
	"Huntmother": {"name": "Huntmother", "dmg": 0.95, "sk": G + "god_verdant_huntmother/SK_VerdantHuntmother.glb", "beast": true, "turn": PI, "bar": 3.3},
	"Reaper": {"name": "Reaper", "dmg": 1.1, "sk": G + "god_umbra_reaper/SK_UmbraReaper.glb",
			"weapons": [[G + "god_umbra_reaper_scythe/SM_UmbraReaperScythe.glb", "pole"]]},
	"Wraithlord": {"name": "Wraithlord", "dmg": 1.1, "sk": G + "god_umbra_wraithlord/SK_UmbraWraithlord.glb",
			"weapons": [[G + "god_umbra_wraithlord_sword/SM_UmbraWraithlordSword.glb", "blade"]]},
	"Sunknight": {"name": "Sunknight", "dmg": 1.1, "sk": G + "god_aurum_sunknight/SK_AurumSunknight.glb",
			"weapons": [[G + "god_aurum_sunknight_spear/SM_AurumSunknightSpear.glb", "pole"],
					[G + "god_aurum_sunknight_shield/SM_AurumSunknightShield.glb", "shield"]]},
	"Radiant": {"name": "Radiant", "dmg": 0.45, "sk": G + "god_aurum_radiant/SK_AurumRadiant.glb", "cast": true},
}
## Sapling-stage god bodies of the other domains (the Ember Sapling has its own hand-made scene).
const SAPLINGS := {
	"TideSapling": {"name": "Tide Sapling", "sk": G + "god_tide_sapling/SK_TideSapling.glb"},
	"VerdantSapling": {"name": "Verdant Sapling", "sk": G + "god_verdant_sapling/SK_VerdantSapling.glb"},
	"UmbraSapling": {"name": "Umbra Sapling", "sk": G + "god_umbra_sapling/SK_UmbraSapling.glb"},
	"AurumSapling": {"name": "Aurum Sapling", "sk": G + "god_aurum_sapling/SK_AurumSapling.glb"},
}


## The Hollow (GDD Content): the monsters of lairs, Passes, shrines and the Behemoth raid. weight = strength in
## troop tiers (a Hollow Knight stands for a little less than a tier 3 troop). Rigged models (SK) use
## their Tripo clips; the others float or fly with procedural animation. Stats are battle numbers.
const H := "res://art/hollow/"
const HOLLOW := {
	"Husk": {"name": "Husks", "weight": 0.7, "cls": "infantry", "sk": H + "hollow_husk/SK_HollowHusk.glb",
			"hp": 110.0, "dmg": 13.0, "def": 8.0, "speed": 1.1},
	"Stonegrub": {"name": "Stonegrubs", "weight": 1.5, "cls": "infantry", "sk": H + "hollow_stonegrub/SK_HollowStonegrub.glb",
			"beast": true, "scale": 0.8, "hp": 330.0, "dmg": 18.0, "def": 32.0, "speed": 0.55, "radius": 0.9},
	"Rotwing": {"bar": 3.7, "name": "Rotwings", "weight": 1.25, "cls": "cavalry", "sm": H + "hollow_rotwing/SM_HollowRotwing.glb", "float": "wing",
			"scale": 0.75, "hp": 160.0, "dmg": 28.0, "def": 10.0, "speed": 2.2, "radius": 0.9},
	"HollowKnight": {"name": "Hollow Knights", "weight": 3.6, "cls": "infantry", "sk": H + "hollow_knight/SK_HollowKnight.glb",
			"weapons": [[H + "hollow_knight_greatsword/SM_HollowKnightGreatsword.glb", "blade"]],
			"hp": 480.0, "dmg": 40.0, "def": 70.0, "speed": 0.9, "radius": 0.6},
	"Dreamweaver": {"bar": 3.0, "name": "Dreamweavers", "weight": 2.3, "cls": "archers", "sm": H + "hollow_dreamweaver/SM_HollowDreamweaver.glb",
			"float": "ghost", "cast": true, "aura": true, "hp": 260.0, "dmg": 30.0, "def": 25.0, "speed": 0.9},
	"PassGuardian": {"bar": 4.2, "name": "Pass Guardian", "weight": 11.0, "cls": "hero", "sk": H + "hollow_passguardian/SK_HollowPassGuardian.glb",
			"boss": true, "scale": 0.55, "hp": 1400.0, "dmg": 70.0, "def": 60.0, "speed": 0.6, "radius": 1.8},
	"Tidelord": {"bar": 4.3, "name": "Tidelord", "weight": 11.0, "cls": "hero", "sm": H + "hollow_tidelord/SM_HollowTidelord.glb", "float": "ghost",
			"boss": true, "scale": 0.55, "hp": 1300.0, "dmg": 60.0, "def": 50.0, "speed": 0.7, "radius": 1.6},
	"Ashmaw": {"bar": 3.5, "name": "Ashmaw", "weight": 65.0, "cls": "hero", "sk": H + "behemoth_ashmaw/SK_BehemothAshmaw.glb", "beast": true,
			"boss": true, "scale": 0.45, "hp": 14500.0, "dmg": 160.0, "def": 90.0, "speed": 0.8, "radius": 2.6},
	"DrownedChoir": {"bar": 3.9, "name": "the Drowned Choir", "weight": 65.0, "cls": "hero", "sk": H + "behemoth_drownedchoir/SK_BehemothDrownedChoir.glb",
			"beast": true, "boss": true, "scale": 0.4, "hp": 14500.0, "dmg": 160.0, "def": 90.0, "speed": 0.8, "radius": 2.6},
	"Rotroot": {"bar": 4.8, "name": "Rotroot", "weight": 65.0, "cls": "hero", "sm": H + "behemoth_rotroot/SM_BehemothRotroot.glb", "float": "sway",
			"boss": true, "scale": 0.5, "hp": 14500.0, "dmg": 160.0, "def": 90.0, "speed": 0.6, "radius": 2.6},
	"BoneBell": {"bar": 4.1, "name": "the Bone Bell", "weight": 65.0, "cls": "hero", "sk": H + "behemoth_bonebell/SK_BehemothBoneBell.glb", "beast": true,
			"boss": true, "scale": 0.45, "hp": 14500.0, "dmg": 160.0, "def": 90.0, "speed": 0.8, "radius": 2.6},
	"GildedTyrant": {"bar": 5.4, "name": "the Gilded Tyrant", "weight": 65.0, "cls": "hero", "sk": H + "behemoth_gildedtyrant/SK_BehemothGildedTyrant.glb",
			"boss": true, "scale": 0.5, "hp": 14500.0, "dmg": 160.0, "def": 90.0, "speed": 0.7, "radius": 2.2},
}
const BEHEMOTHS := ["Ashmaw", "DrownedChoir", "Rotroot", "BoneBell", "GildedTyrant"]


## Today's Behemoth (the GDD rotates them weekly; the prototype changes it every day).
static func behemoth_today() -> String:
	return BEHEMOTHS[(int(Time.get_datetime_dict_from_system()["weekday"]) + behemoth_shift) % BEHEMOTHS.size()]


## Each Age turns the Behemoth order by one (Saga.tick sets it from the Age).
static var behemoth_shift := 0


## The domain a champion or a god belongs to ("" for everybody else).
static func domain_of(id: String) -> String:
	if CHAMPIONS.has(id):
		return CHAMPIONS[id]["domain"]
	for dm in DOMAINS:
		if id in DOMAINS[dm]["bodies"]:
			return dm
	return ""


static func display_name(id: String) -> String:
	for table in [TROOPS, HOLLOW, CHAMPIONS, GODS, SAPLINGS]:
		if table.has(id):
			return table[id]["name"]
	return id


# ------------------------------------------------------------------------------------------------------ numbers

static func troop(id: String) -> Dictionary:
	return TROOPS.get(id, {})


static func troop_stats(id: String) -> Dictionary:
	var d: Dictionary = TROOPS[id]
	var b: Dictionary = BASE[d["cls"]]
	var k: int = d["tier"] - 1
	var m: float = TIER_STAT[k]
	var own: Dictionary = d.get("mul", {})   # an elite's own share of its class numbers
	return {"atk": b["atk"] * m * float(own.get("atk", 1.0)), "def": b["def"] * TIER_DEF[k] * float(own.get("def", 1.0)),
			"hp": b["hp"] * m * float(own.get("hp", 1.0)),
			"speed": b["speed"] * (1.0 + 0.03 * k) * (1.3 if d.get("trait", "") == "swift" else 1.0)}


## Training cost (resources + "time"), from the class cost x the tier multiplier; from T3 a fifth is paid in Ore.
static func cost(id: String) -> Dictionary:
	var d: Dictionary = TROOPS[id]
	if d.get("special", false):
		return {"grain": 40, "faith": 30, "time": 9.0}
	var b: Dictionary = BASE[d["cls"]]
	var k: int = d["tier"] - 1
	var out := {}
	var total := 0.0
	for r in b["cost"]:
		var v: float = b["cost"][r] * TIER_COST[k]
		out[r] = v
		total += v
	if d["tier"] >= 3:
		for r in out:
			out[r] *= 0.8
		out["ore"] = total * 0.2
	if d.has("elite"):
		out["faith"] = total * 0.15
	for r in out:
		out[r] = int(round(out[r] / 5.0) * 5)
	out["time"] = b["time"] * TIER_TIME[k]
	return out


static func is_boss(id: String) -> bool:
	return HOLLOW.get(id, {}).get("boss", false)


## Troops of an army, its boss apart.
static func head_count(units: Dictionary) -> int:
	var n := 0
	for t in units:
		if not is_boss(t):
			n += int(units[t])
	return n


## What the leaders of an army of this size are multiplied by.
static func lead_carry(units: Dictionary) -> float:
	return maxf(1.0, float(head_count(units)) / LINE)


## Who of an army stands on the field when there is room for `room`: every type in its share, at least one of each.
static func lineup(units: Dictionary, room: int) -> Dictionary:
	var out := {}
	var n := head_count(units)
	var rest: Array = []
	var used := 0
	for t in units:
		var c := int(units[t])
		if c <= 0:
			continue
		if n <= room or is_boss(t):
			out[t] = c
			continue
		var want := float(c) * room / n
		out[t] = maxi(1, int(want))
		used += out[t]
		rest.append([want - out[t], t])
	if n <= room:
		return out
	rest.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var i := 0
	while used < room and i < rest.size():   # the largest remainders first
		out[rest[i][1]] += 1
		used += 1
		i += 1
	return out


## Room on the field for an army against another: half of it, and what the other leaves free.
static func room_for(units: Dictionary, against: Dictionary) -> int:
	return 2 * LINE - mini(LINE, head_count(against))


## What a unit counts for when armies are weighed (raid odds, defences fought without you).
static func weight(id: String) -> float:
	if TROOPS.has(id):
		return TIER_STAT[int(TROOPS[id]["tier"]) - 1] * float(CLASS_WORTH[TROOPS[id]["cls"]])
	return float(HOLLOW[id]["weight"]) if HOLLOW.has(id) else 0.0


## What the Hollow's level makes of their weight (the same curve as scale_hollow; level 9 = 1).
static func level_worth(level: int) -> float:
	return 0.55 + 0.05 * level


static func upkeep(id: String) -> int:
	return UPKEEP[int(TROOPS[id]["tier"]) - 1]


## Share of the damage that walls keep off the defenders of a place (Passes, Gates, rival lords' cities). Siege in
## the attacking march breaks them down (breach).
static func walls(kind: String, level: int) -> float:
	return minf(0.35, 0.03 + 0.02 * level) if kind in ["pass", "gate", "heart", "city"] else 0.0


## How much of the walls a march breaks (0..1): all of them when a tenth of it (weighed by tier) is siege.
static func breach(units: Dictionary, siege_mult: float = 1.0) -> float:
	var all := 0.0
	var siege := 0.0
	for t in units:
		if not TROOPS.has(t):
			continue
		var w := float(units[t]) * int(TROOPS[t]["tier"])
		all += w
		if TROOPS[t]["cls"] == "siege":
			siege += w
	return clampf(siege * siege_mult / maxf(1.0, all * 0.1), 0.0, 1.0)


static func carry(id: String) -> int:
	var d: Dictionary = TROOPS[id]
	return int(BASE[d["cls"]]["load"] * 12 * (1.0 + 0.25 * (d["tier"] - 1)))


static func stage_of(faith_total: int) -> int:
	var s := 0
	for i in STAGE_FAITH.size():
		if faith_total >= STAGE_FAITH[i]:
			s = i
	return s


## Damage multiplier for a blow from class `a` on class `t` (counter loop, siege rules).
static func counter(a: String, t: String, target_is_structure: bool) -> float:
	if target_is_structure:
		return 2.0 if a == "siege" else 1.0
	var k := 1.0
	if BEATS.get(a, "") == t:
		k = 1.2
	elif BEATS.get(t, "") == a:
		k = 0.8
	if a == "siege":
		k *= 0.5
	return k


# ------------------------------------------------------------------------------------------------------ building units

## Builds the unit `id` (troop, champion, god body or sapling), with its stats applied. Not yet in the tree.
static func make(id: String) -> Unit:
	var u: Unit
	if TROOPS.has(id):
		u = _make_troop(id)
	elif CHAMPIONS.has(id):
		u = _make_champion(id)
	elif GODS.has(id):
		u = _make_god(id)
	elif HOLLOW.has(id):
		u = _make_hollow(id)
	elif SAPLINGS.has(id):
		u = _build(SAPLINGS[id])
		u.display_name = SAPLINGS[id]["name"]
		_apply_sapling(u)
	elif id == "EmberSeed" or id == "Flameborn":
		u = (load("res://scenes/units/%s.tscn" % id) as PackedScene).instantiate()
	else:
		push_error("unknown unit " + id)
		return null
	u.set_meta("type", id)
	var si := stand_in(id)
	if si != "":
		u.set_meta("stand_in", si)
	return u


# ------------------------------------------------------------------------------------------------------ stand-ins

## What decides a unit's looks; a stand-in brings all of these and nothing else (stats stay the unit's own).
const MODEL_KEYS := ["sk", "sm", "scene", "weapons", "mount", "beast", "turn", "float", "scale", "weapons_static",
		"arm", "bar"]


## The rigged or static model a unit is built from ("" for one with its own scene).
static func model_path(id: String) -> String:
	if CHAMPIONS.has(id):
		return C + "champ_%s/SK_%s.glb" % [id.to_lower(), id]
	for table in [TROOPS, GODS, HOLLOW, SAPLINGS]:
		if table.has(id):
			var d: Dictionary = table[id]
			return "" if d.has("scene") else str(d.get("sk", d.get("sm", "")))
	return ""


static func _model_there(id: String) -> bool:
	var p := model_path(id)
	return p == "" or Packs.has(p)


## While the extra pack is not loaded (Packs), a unit whose model is in it looks like another: a troop like the
## best one of its class below it, a champion like Kael (or Bowmen, for archers), a god's second body like its
## first, a Behemoth like the Pass Guardian. "" when the unit shows its own model.
static func stand_in(id: String) -> String:
	if _model_there(id):
		return ""
	if TROOPS.has(id):
		var d: Dictionary = TROOPS[id]
		for t in range(int(d["tier"]) - (0 if d.has("elite") else 1), 0, -1):
			for k in TROOP_ORDER:
				var e: Dictionary = TROOPS[k]
				if e["cls"] == d["cls"] and int(e["tier"]) == t and not e.has("elite") and not e.get("special", false) \
						and _model_there(k):
					return k
	elif CHAMPIONS.has(id):
		return "Bowmen" if str(CHAMPIONS[id].get("shoot", "")) in ["arrow", "bolt"] else "Kael"
	elif GODS.has(id):
		for dm in DOMAINS:
			if id in DOMAINS[dm]["bodies"]:
				return DOMAINS[dm]["bodies"][0]
	elif HOLLOW.has(id):
		return "PassGuardian"
	return ""


## The spec a unit is built from, with a stand-in's looks when its own model is not there yet.
static func look(id: String) -> Dictionary:
	var d: Dictionary
	for table in [TROOPS, CHAMPIONS, GODS, HOLLOW, SAPLINGS]:
		if table.has(id):
			d = (table[id] as Dictionary).duplicate()
	if CHAMPIONS.has(id):
		d["sk"] = model_path(id)
	var si := stand_in(id)
	if si == "":
		return d
	var src := look(si)
	for k in MODEL_KEYS:
		d.erase(k)
		if src.has(k):
			d[k] = src[k]
	if TROOPS.has(si) and not TROOPS.has(id):   # a champion on a troop's body: a little bigger than the troop
		d["scale"] = float(src.get("scale", 1.0)) * 1.1
	return d


## The Seed of a domain on its altar (a structure: lose it and the battle is lost).
static func make_seed(dm: String) -> Unit:
	var path: String = DOMAINS[dm]["seed"]
	if not path.begins_with("res://"):
		var e := _scene(path)
		e.set_meta("type", path)
		return e
	var su := SiegeUnit.new()
	su.model_scene = load(path)
	su.model_offset = Vector3(0, 0.528, 0)
	su.model_scale = 0.9
	su.display_name = DOMAINS[dm]["name"] + " Seed"
	su.max_hp = 900.0
	su.damage = 0.0
	su.move_speed = 0.0
	su.radius = 0.8
	su.bar_height = 1.9
	su.is_structure = true
	su.aggro_range = 0.0
	su.unit_class = "structure"
	var altar: Node3D = (load("res://art/ember_seed/SM_Ember_Altar.glb") as PackedScene).instantiate()
	su.add_child(altar)
	su.set_meta("type", "Seed")
	return su


static func _scene(name: String) -> Unit:
	return (load("res://scenes/units/%s.tscn" % name) as PackedScene).instantiate()


static func _make_troop(id: String) -> Unit:
	var d: Dictionary = TROOPS[id]
	var spec := look(id)
	var u: Unit = _scene(spec["scene"]) if spec.has("scene") else _build(spec)
	u.display_name = d["name"]
	if d.get("special", false):
		_apply_sapling(u)
		return u
	var st := troop_stats(id)
	u.unit_class = d["cls"]
	u.max_hp = st["hp"] * HP_SCALE
	u.defence = st["def"]
	var dps: float = st["atk"] * DPS_SCALE * (RANGED_DPS if u.ranged else 1.0)
	u.damage = dps * u.attack_cooldown
	if not spec.has("scene"):
		u.move_speed = st["speed"]
	u.elite_trait = d.get("trait", "")
	if d["cls"] == "siege":
		u.structure_multiplier = 4.0  # x2 more from counter(): siege breaks Seeds and walls
		if d.get("full", false):   # the Treants fight troops at full strength
			u.siege_vs_troops = 1.0
	return u


static func _apply_sapling(u: Unit) -> void:
	u.unit_class = "infantry"
	u.max_hp = 170.0
	u.damage = 18.0
	u.defence = 20.0


static func _make_champion(id: String) -> Unit:
	var d: Dictionary = CHAMPIONS[id]
	var u := _build(look(id))
	u.display_name = d["name"]
	u.unit_class = "hero"
	var rare: float = RARITY[d["rarity"]]
	u.max_hp = 400.0 * rare
	u.defence = 40.0
	u.damage = (23.0 if not u.ranged else 17.0) * rare
	u.skill_power = rare
	u.aggro_range = 9.0
	u.radius = 0.5
	u.skill = d["skill"]
	u.skill_name = d["skill_name"]
	return u


## The Hollow grow with their lair's level: x0.85 at Lv 6, x1.05 at Lv 10, x1.15 at Lv 12 (health and damage).
static func scale_hollow(u: Unit, level: int) -> void:
	var k := 0.55 + 0.05 * level
	u.max_hp *= k
	u.damage *= k


static func _make_hollow(id: String) -> Unit:
	var d: Dictionary = look(id)
	var u := _build(d)
	u.display_name = d["name"]
	u.unit_class = d["cls"]
	u.max_hp = d["hp"]
	u.defence = d["def"]
	u.move_speed = d["speed"]
	u.radius = d.get("radius", 0.5)
	u.aggro_range = 9.0 if d.get("boss", false) else 7.5
	u.weaken_aura = d.get("aura", false)
	u.damage = d["dmg"] * maxf(u.attack_cooldown, 2.0) / 2.0
	if d.get("boss", false):
		u.skill = "strike"
		u.skill_name = "Crushing Blow" if id == "PassGuardian" else ("Undertow" if id == "Tidelord" else "Cataclysm")
	if d.has("bar"):
		u.bar_height = d["bar"]
	return u


static func _make_god(id: String) -> Unit:
	var d: Dictionary = look(id)
	if d.has("scene"):
		var s := _scene(d["scene"])
		s.display_name = d["name"]
		s.max_hp *= GOD_BASE * float(d.get("hp", 1.0))
		s.damage *= GOD_BASE * float(d.get("dmg", 1.0))
		if s.get("cast_damage") != null:   # the Fire Burst too
			s.set("cast_damage", float(s.get("cast_damage")) * GOD_BASE * float(d.get("dmg", 1.0)))
		return s
	var spec := d.duplicate()
	spec["scale"] = d.get("scale", 0.55)
	var u := _build(spec)
	u.display_name = d["name"]
	u.unit_class = "hero"
	u.max_hp = 650.0 * GOD_BASE * float(d.get("hp", 1.0))
	if d.has("bar"):
		u.bar_height = d["bar"]
	u.defence = 50.0
	u.damage = 48.0 * GOD_BASE * float(d.get("dmg", 1.0))
	u.radius = 0.9
	u.aggro_range = 9.0
	u.skill = "strike"
	u.skill_name = "Divine Blow"
	return u


## A rigged (SK) or static (SM) model as a Unit, with weapons, mount and attack style from the spec.
static func _build(d: Dictionary) -> Unit:
	var u: Unit
	if d.has("sm"):
		var su := SiegeUnit.new()
		su.model_scene = load(d["sm"])
		su.float_style = d.get("float", "")
		su.static_weapons = d.get("weapons_static", [])
		su.arm = d.get("arm", "")
		su.model_turn = d.get("turn", 0.0)
		u = su
	else:
		var ru := RiggedUnit.new()
		ru.model_scene = load(d["sk"])
		ru.weapons = d.get("weapons", [])
		if d.has("mount"):
			ru.mount_scene = load(d["mount"])
		ru.beast = d.get("beast", false)
		ru.turn = d.get("turn", 0.0)
		u = ru
	u.model_scale = d.get("scale", 1.0)
	u.looping_states = PackedStringArray(["Idle", "Ready", "Walk", "Run"])
	var shoot: String = d.get("shoot", "")
	if shoot != "" or d.get("cast", false):
		u.ranged = true
		u.projectile_kind = shoot if shoot != "" else "spark"
		u.attack_range = d.get("range", 8.5 if shoot != "boulder" else 12.0)
		u.aggro_range = u.attack_range + 1.5
		u.attack_style = "shoot" if shoot in ["arrow", "bolt"] else ("cast" if d.get("cast", false) else "slash")
	if d.get("melee", false):
		u.ranged = false
		u.attack_range = 1.2
	if d.has("mount"):
		u.attack_range = 1.6
	return u
