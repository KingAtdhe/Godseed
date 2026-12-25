# GODSEED in Godot 4.7.2

Open the repository root in Godot 4.7.2 (Project Manager → Import → `project.godot`). Press F5 to run the
**World map** (`res://scenes/world/WorldMap.tscn`, the main scene). From there, its **Battle test** button opens the
**Battle sandbox** (`res://scenes/game/Battlefield.tscn`, whose **World map** button goes back) and **Showcase** opens
the **Unit Showcase** (`res://scenes/test/UnitShowcase.tscn`).

## Layout
| Path | What |
|---|---|
| `art/<unit>/*_anim.glb` | game assets: mesh + skeleton + all `AN_` clips (Godot imports them on first open) |
| `scenes/units/*.tscn` | one scene per unit: Militia, Slinger, Outrider, Ram, EmberSapling, EmberSeed (with its altar), Flameborn |
| `scripts/units/unit.gd` | `Unit`: instances the GLB, finds the AnimationPlayer, `play("Walk")` etc.; class, defence, counters, buffs, champion skills |
| `scripts/game/unit_defs.gd` | `UnitDefs`: every unit (20 troops T1-T5, Ember Sapling, 5 elites, 25 champions, 10 god bodies, Saplings, Seeds), GDD stats and costs, `make(id)` builds a ready Unit |
| `scripts/units/rigged_unit.gd` | `RiggedUnit`: Tripo Mixamo-rig characters (SK_*.glb): clip aliases, in-place walk, weapons in the hands, riders on horses |
| `scripts/units/weapon_fit.gd` | `WeaponFit`: measures a weapon GLB (long axis, head end, guard) and fits it to the hand / forearm / back |
| `scripts/units/seat_pose.gd` | `SeatPose`: SkeletonModifier3D that bends a rider's legs into the saddle |
| `scripts/units/siege_unit.gd` | `SiegeUnit`: static models with procedural clips (siege engines, Leviathan, Tempest, other domains' Seeds) |
| `scripts/game/champion_skill.gd` | `ChampionSkill`: strike / volley / heal / guard / rally skills (round 5, then every 10 s) |
| `scripts/game/sfx.gd`, `sfx_bus.gd` | autoload `Sfx` (music cross-fade, pooled 2D/3D sounds) and the static `SfxBus` door every script calls |
| `scripts/game/icons.gd` | `Icons`: resource / class / domain / power icons (art/ui/icons) and unit portraits (art/ui/portraits) |
| `scripts/fx/skill_fx.gd` | `SkillFX`: ground rings, rising motes, floating text (skills, captures, stage-ups, training) |
| `scripts/world/minimap.gd` | `Minimap`: the island painted once, live dots, camera box, tap to look |
| `audio/sfx`, `audio/music`, `audio/ambient`, `audio/voice` | 103 sound effects, two music loops (world, battle) and five domain themes, ten beds, 185 god lines (all ElevenLabs). Levels: `scripts/game/sound_levels.gd`, written by `tools/audio/levels.py`. See "The mix" |
| `scripts/units/hero_flameborn.gd` | Flameborn: fire crown on the head and flare during Cast; `sword_drawn()` |
| `scripts/fx/fire_crown.gd` | `FireCrown`: GPU particles + flickering light, built in code |
| `scripts/units/ember_sapling.gd` | Ember Sapling: live flames on its three buds (BoneAttachment3D on crown / branch tips), flare on Cast, burn out on Death |
| `scripts/fx/impact_fx.gd` | `ImpactFX.spawn(parent, pos, kind, size)`: one-shot bursts "hit" (sparks), "dust", "stone", "fire" (Fire Burst ring) |
| `scripts/fx/projectile.gd` | `Projectile`: stones, arrows, bolts, boulders (1.8 m splash), spell sparks |
| `scripts/game/battlefield.gd` | battle sandbox: armies, touch input, selection, orders, HUD, enemy AI, win/lose |
| `scripts/game/rts_camera.gd` | `RTSCamera`: drag-to-pan (ground stays under the finger), pinch/wheel zoom, bounds |
| `scripts/game/hp_overlay.gd` | `HPOverlay`: 2D health bars over every unit |
| `scripts/game/game_state.gd` | autoload `Game`: resources, army at home, training, marches, camps/fields, battle hand-off |
| `scripts/world/world_gen.gd` | `WorldGen`: the island (terrain mesh, regions, lava channels, roads, walk grid, sites) |
| `scripts/world/map_props.gd` | `MapProps`: cities, camps, fields, Sanctum, ruins, Passes, shrines, Gates, lairs (the `art/world` models plus Seeds, fires, lights, banners, Hollow crystals); forests, spires, clouds (MultiMesh shapes) |
| `shaders/ground.gdshader`, `scripts/fx/ground_mat.gd` | battle and city ground: three tiles blended by noise (see Graphics quality pass) |
| `scripts/fx/look.gd` | colour grading, glow, vignette, blob contact shadows |
| `shaders/tree.gdshader` | world-map trees: texture × instance tint, snow from INSTANCE_CUSTOM.r, wind sway |
| `art/world/<name>/SM_<Name>.glb` | the 18 world-map models and 2 trees (front = +Z, origin on the floor). Godot extracts their textures next to them on import (gitignored) |
| `tests/probes/world_props_shots.gd` | close-up screenshot of one site of each kind (`ONLY=heart,city` to pick) |
| `scripts/world/world_map.gd` | world map scene: input, panels (train / gather / attack / march), HUD |
| `scripts/world/march_view.gd` | `MarchView`: a march's squad, banner and dashed route |
| `scripts/world/world_overlay.gd` | `WorldOverlay`: site labels, camp levels, field amounts, march markers |
| `shaders/*.gdshader` | terrain (ten hand-painted ground layers blended by vertex weights, triplanar rock, lava glow), water (sea, marsh), lava |
| `art/terrain/T_GroundArray_{BC,N}.png` | the ground layers as Texture2DArrays (10 vertical slices of 512 px; the `.import` files hold the slicing, keep them) |
| `scripts/test/unit_showcase.gd` | test bench (controls below) |
| `tests/probes/*.gd` | headless gameplay probes and screenshot scripts (see Verification) |

Excluded from import (`.gdignore`): `tools/`, `docs/`, and every `art/*/blend`, `renders`, `source` and `textures`
folder. The textures are embedded in the GLBs. Blender and FBX import are off in the project settings.

## Characters in game (13 Dec 2026)
- **Roster** (`UnitDefs.TROOP_ORDER`): Infantry Militia, Spearmen, Shieldwardens, Templars, Godguard; Cavalry Outriders, Lancers, Knights, Dread Riders, Paragons; Archers Slingers, Bowmen, Longbows, Arbalests, Starshot; Siege Rams, Catapults, Trebuchets, Siege Towers, Titan Engines; the Ember Sapling; elites Ashborn, Stormriders, Rootbreaker, Veil, Sunguard. T1 keep their hand-made scenes; the rest are built from their rigged / static models.
- **Stats** (GDD Balance): class base x tier multiplier (x1, 1.6, 2.6, 4.2, 6.5); battle health = GDD health x7.5, damage per second = attack x0.7 (ranged x0.6), damage taken x100/(100+defence), counters 1.2/0.8 (infantry > cavalry > archers > infantry), siege x0.5 on troops and x8 on structures. Costs: class cost x tier (x1, 1.8, 3.2, 5.5, 9), from T3 a fifth in Ore, elites add Faith. Lairs, Passes and shrines are held by the Hollow (see below).
- **Stages**: lifetime Faith sets the Godseed stage (200 / 2,000 / 12,000 / 45,000 = the GDD values /10); each stage opens a troop tier; elites need Ascendant and their own domain.
- **God and champion**: world map "God & champion": domain (Seed in the city and in battle, Sapling, elite), Awakened body (marches as the hero: Flameborn keeps Fire Burst, the others a Divine Blow), champion who leads attacks (skill fires on its own, the battle button fires the hero's).
- **Rigged models**: clips aliased (idle/walk/slash/shoot/cast/hurt/death/cheer -> Idle/Walk/Attack/Cast/Hit/Death/Cheer), hips drift removed so the walk plays in place at the unit's speed; archers' Attack = a 1.3 s kneeling-aim window of the 9 s Tripo "shoot" preset. Weapons: right-hand axis (1, -0.6, 0), lance (1, -0.15, 0), shields on the left forearm, quivers on Spine2, bows / staves / lanterns kept upright (found with `tests/probes/units_probe.gd` side views and `weapon_probe.gd`).
- **Cavalry**: horse plays its walk while moving (frozen at rest), rider sits at the horse's Spine_1 height and bobs with it, legs bent by SeatPose; on death the horse goes down on its side.
- **Battle**: tap your Seed (sandbox) to train any unlocked troop there with the city's resources; Fire Burst = press, then drag (or tap) where it lands, up to 9 m away.
- **Rivers and bridges**: three rivers from the outer wall to the sea (bend around sites), stone bridges where roads cross (marches walk the road over them). WorldGen.VERSION 6.

## The Hollow (13 Dec 2026)
- **Monsters** (`UnitDefs.HOLLOW`, models in `art/hollow/`): Husk (infantry swarm), Stonegrub (slow, armoured; its lairs give extra Stone), Rotwing (flier: hovers 2.4 m up, dives to strike), Hollow Knight (heavy, greatsword), Dreamweaver (floating caster; its aura weakens enemies within 6 m: they deal 10% less), Pass Guardian and Tidelord (bosses), and five Behemoths: Ashmaw, the Drowned Choir, Rotroot, the Bone Bell, the Gilded Tyrant. Bosses fire a Crushing Blow / Undertow / Cataclysm every 10 s.
- **Rigs**: Husk, Knight, Pass Guardian and Gilded Tyrant are Mixamo-rigged bipeds (idle, walk, slash, hurt, death, cheer); Stonegrub, Ashmaw, Bone Bell and the Drowned Choir are beasts with one cycle (walk / march) used for every state, a forward lunge for attacks and a topple on death. Rotwing, Dreamweaver, Tidelord and Rotroot are static models with procedural float / sway clips (`SiegeUnit` styles "wing", "ghost", "sway").
- **Garrisons** (`Game.garrison(level, kind)`): Husks at Lv 1-2; Stonegrubs from Lv 3; Hollow Knights and Rotwings from Lv 5; Dreamweavers from Lv 9. A Pass adds its Pass Guardian, a shrine a Tidelord (with half the escort). Health and damage grow with the level: x(0.55 + 0.05 x level).
- **Behemoth lair**: one in the Heartlands (behind the Outer Passes). Today's Behemoth (a different one each weekday; the GDD rotates them weekly) with 10 Husks, 4 Rotwings and 3 Hollow Knights; loot x3 plus 200 Faith; it comes back after 7.5 min. On the world map the lair shows the Behemoth itself, moving through its idle.
- **Checked** (`tests/probes/hollow_shots.gd`, `world_probe.gd`): the world probe still takes Lv 2 lair, Outer Pass Lv 6, Inner Pass Lv 10 and a shrine; a T3 army beats a Lv 10 lair with 24 of 26 left; a T4 army of 34 beats the Behemoth Ashmaw with 7 left after 151 s.

## Game shell (13 Dec 2026)
- **Title screen** (main scene `scenes/ui/Title.tscn`, `scripts/ui/title.gd`): a painting of the Godseed on its altar behind the painted GODSEED logo (see "Painted skin"). Continue (with the save's day, stage and troops), New realm (asks before replacing a save), Settings, Quit. Android back quits here.
- **Saving** (`Game.save_game` / `load_game`, `user://save.dat`, binary `var_to_bytes`, written through a .tmp file): resources, army, Faith, god and champion, training, marches, sites, day. Saved every 20 s while playing, when the app goes to the background or closes, and from the menu. A battle left half-way is fought again on Continue (its march waits at the camp).
- **Time away** (up to 3 days since 16 Dec 2026, see "Saving and time away, repaired") is played on load: training finishes, marches walk, gather and come home, lairs and fields come back, shrines pay Faith; a march that reaches a camp waits there and its battle opens on the map. The map then shows "Welcome back" with what came in. One season day = one real day (HUD "Day N").
- **New realm**: fresh start plus a welcome card with four tips.
- **Menu** (world map, also Android back): Resume, Settings, Save, Save and exit, and the developer buttons Battle test / Showcase.
- **Settings** (`GameSettings`, `user://settings.cfg`, `UiKit.settings_modal`): music and sound volume, graphics High / Low (Low = 3D at 75% resolution, no shadows), battery saver (30 fps).
- **Checked** with `tests/probes/shell_probe.gd` (new realm, save backdated 2 h with 8 Militia training and a gathering march: on Continue all 12 Militia are home and 480 timber came in).

## Divine powers and Aspects (13 Dec 2026)
- **Data** in `scripts/game/divine.gd` (from the GDD Content tab): 15 powers (3 per domain, waking at Sapling, Exalted, Ascendant) and the Aspect trees (two choices at Sapling, Awakened, Exalted, Ascendant; the Awakened pick is the god's body).
- **Time**: recharges = GDD hours x0.1 (Meteor Brand 8 h -> 48 min), durations = GDD minutes x0.2 (Warfire 30 min -> 6 min), like the Faith thresholds /10.
- **No other players yet**, so powers aimed at enemy cities or marches act on the Hollow or your own armies; each entry keeps the GDD text in `gdd`. Meteor Brand: a Hollow site's garrison -20% defence; Warfire: your troops +10% attack; Cataclysm: the Hollow within 2 tiles -15% health; Stormroad: marches x2 speed; Fogbank: the Hollow stand unaware for 8 s of each battle; Tidal Surge: the Hollow in an area at half speed; Overgrowth: refill a field, gathering x2; Thornwall: your troops regain 1% health a second; World-Tree: +10% Faith and 0.5%/s healing; Veilstep: the next march slips through Hollow-held Passes; Grave Call: 10% of your last battle's dead return; Eclipse: the Hollow in an area -15% damage; Sunward Shield: your troops take 20% less damage; Edict: +5% gathering and training; Judgment: knocks out 10% of a garrison.
- **Aspects** feed `Game.bonus()` (attack, damage taken, healing, march speed, gathering, training, Faith), `Game.site_mod()` (what the Hollow of a site suffer) and `Game.army_mods()`; the battlefield applies both at the start of a camp battle and shows a "Divine favour" line.
- **UI**: world map "Powers & Aspects": the domain's three powers (cast, or tap a target for targeted ones; recharge clock), and the Aspect choices for each stage reached. Active effects run under the top bar; cursed Hollow sites say so on their label.
- **Checked** (`tests/probes/divine_probe.gd`): every domain at Ascendant casts its three powers; the same lair fought plain (32 s) and under Meteor Brand + Cataclysm + Warfire with Warbrand / Pyrelord / Worldsmith (27 s); Veilstep lets a march reach a Heartlands lair while every Pass is Hollow-held. World probe unchanged (4 wins).

## City screen (13 Dec 2026)
- **Scene** `scenes/city/City.tscn` (`scripts/city/city_view.gd`), opened from the world map city card ("Enter city"): the Sanctum in the middle, military buildings on the inner ring, economy, knowledge and the domain building on the outer ring, walls with towers (taller with the Walls level), pines outside. Buildings use the Tripo city models (`art/city`, base colour and normal 1024 px, ORM 512 px; see Graphics quality pass); empty plots show stakes and "Build X", locked ones stay quiet.
- **Buildings** (`scripts/game/buildings.gd`, the GDD's 20 shared + 5 domain buildings): levels 1-25. The Sanctum caps all others and is capped by the stage (5 levels a stage); each new stage also needs the Sanctum at the current stage's top level (Faith alone no longer opens it). Times follow the GDD Sanctum bands x0.1 (level 5 = 90 s, level 10 = 18 min, level 25 = 3.6 h), other buildings 50-80% of that. Costs grow x1.38 a level, a fifth in Ore from level 11.
- **What works now**: Farm / Lumber Camp / Quarry / Mine / Temple produce into storage (2 h, the Temple 72 min) - tap the icon over a building or "Collect all"; Barracks / Archery Range / Stables / Siege Workshop are needed to train their class and give +4% training speed a level; War Camp sets march size (30 + 10 a level); the Hospital holds 15 wounded a level (70% of losses) and heals them for 30% of their Grain price; the Great Forge gives +5% siege damage, the Storm Harbor +10% march speed, the Grove of Beasts free, faster healing. Walls, Watchtower, Storehouse, Market, Rally Hall, Forge, Embassy, Ossuary and Hall of Law can be built and say what they will do once rivals, alliances or gear arrive.
- **Builders**: two for the first 7 season days, then one. **Research** (Academy): Economy, Military, Divinity and a domain tree (14 techs, levels 1-5, one at a time, capped by stage and by half the Academy level).
- **Start**: Sanctum, Walls, Farm, Lumber Camp, Temple, Barracks, Archery Range and War Camp at level 1.
- **Checked** (`tests/probes/city_probe.gd`): build queue and builder limit, output and collection, the Sanctum stage gate, research effect, march size, healing; overview and card screenshots. World, divine and shell probes unchanged.

## Surface textures (13 Dec 2026)
- Every procedural surface now has an ElevenLabs-made, hand-painted tile in `art/textures/` (sources and generation ids in `tools/textures/source/`, cut and made seamless by `tools/textures/make_tileable.py`): T_Grass, T_Steppe, T_Snow, T_Marsh, T_Ash, T_Cobblestone (1024 px, one image each), T_StoneWall, T_RoofTiles, T_WoodPlanks (whole pattern repeats cropped, so bricks and tiles wrap), T_Rock, T_HollowCrystal, T_Basalt (512 px, from a swatch sheet).
- `MapProps.tmat(name, tile_m, tint, emit)` makes a world-space triplanar material, so boxes, cylinders and merged batches all take it.
- Used for: battle grounds by biome (grass, steppe, snow, marsh, ember ash) and their rocks; the city's grass, plaza, ring roads, spokes, plot bases, empty plots, walls, towers, roofs and stakes; the Sanctum stairs on the world map, Hollow crystals (lairs, Passes, the Behemoth lair), Ember basalt spires, banner and march poles; the showcase floor.

## Graphics quality pass (13 Dec 2026)
- **Ground** (`shaders/ground.gdshader`, `scripts/fx/ground_mat.gd` `GroundMat.make(look)`): three art/textures tiles per look, blended by a large noise mask (`art/textures/T_GroundNoise.png`, 3 channels) with a height blend for painted edges: A = main tile at a 20 m repeat plus a rotated copy at 0.61x faded in by noise (hides the repeat without blurring), B = patches, C = worn ground; macro light / warm drift at 150 m and a saturation control. Looks: grass (grass + dry steppe + muddy marsh), steppe, snow (two snow tints + exposed rock), marsh, ember (ash with glowing cracks + basalt + rock), city, and "plot" (empty city plots: packed dirt, mud and loose cobbles, small repeats). Used for the battlefield (per biome), the city ground and empty plots. 10 texture reads on High; Low reads 3 (no rotated copy, no third layer, no normal maps).
- **Normal maps**: `tools/textures/make_normals.py` makes `art/textures/T_*_N.png` from each tile (height from luminance minus its large-scale shading, wrap-around blur and Sobel, OpenGL green-up) and the ground noise. Their committed `.import` files mark them as normal maps; the noise imports lossless. `MapProps.tmat` adds them (normal_scale 0.8) on High, so walls, roofs, cobbles, rocks, crystals and basalt have relief.
- **City building textures**: base colour and normal maps now 1024 px (the size embedded in the GLBs, the project default), ORM 512 px. The ORM was shrunk inside the GLBs (`tools/textures/shrink_glb_images.py 512 _ORM art/city/*/SM_*.glb`) instead of through committed per-image `.import` files: those made Godot's glTF importer skip extracting the images on a fresh clone, so the buildings imported untextured (the CI APK had this too). Do not commit `*_T_*.png.import` files again. `tools/import.sh` (the APK workflow's import step) is a safety net for that case.
- **Finishing** (`scripts/fx/look.gd`): `Look.grade(env, contrast, saturation, brightness, glow_threshold)` (filmic, Environment adjustments, glow on levels 3-5 in soft light) and `Look.vignette(parent, strength)` (`shaders/vignette.gdshader`, a CanvasLayer under the HUD) in the battle, the city and the world map; `Look.blob_shadow(node, size)` (`shaders/blob_shadow.gdshader`, no texture) under every non-structure Unit, so units sit on the ground without SSAO. Keep the blob's default depth_draw: with depth_draw_never it did not draw at all in the battle scene.
- **Tone**: grass tinted and desaturated (no more neon), snow tinted blue-grey with `tonemap_white` 6 so it no longer clips, ember cracks glow at 0.55 instead of blowing out, world-map lava energy 1.5 -> 1.15. City labels and resource bubbles shrink as the camera comes in (`_scale_labels`, x0.3 at the closest zoom).
- **Low quality** keeps the grading and the blob shadows (nearly free) and drops glow, the vignette, the ground's extra layers and all normal maps.
- **Measured** (`tests/probes/perf_probe.gd`, now also the city): texture memory world 126 MB (was 104), battle 152 MB (was 145), city 111 MB; draws battle 484 (+28 blobs), city overview 446 (the empty plots' stones are one merged mesh per plot).
- **Checked** (sheet `docs/godot_shots/graphics_pass_sheet.jpg`, before left, after right): `tests/probes/gfx_shots.gd` (new: battles on all five biomes mid-fight, the city overview, a close-up and a zoomed view, two world map views; `QUALITY=low`, `ONLY=battle|city|world`), world probe (4 wins), divine, shell, city, ground and hollow shots.

## Art direction, step 1: one hand (13 Dec 2026)
The look is set by the Claude Doc "GODSEED — Art direction" (https://claude.ai/artifact/7maYnRJUVXmbYTojPs3HCq):
pillars, palette per domain, light rules, asset rules, screens, motion, UI. Mockups: `tests/probes/artdir_mock.gd`
(restyles the city at runtime, changes no game code), sheets `docs/godot_shots/city_now_vs_mockup.jpg`,
`stage_moods.jpg`, `mockup_closeup.jpg`.
- **Colour match** (`tools/textures/colour_match.py`): every city building's colour map is graded from its source in
  `art/city/<b>/textures/` and written into its GLB (no `.import` files): value and saturation pulled 65% toward one
  shared mean (0.34 / 0.40), greys warmed, saturated reds pulled toward Ember terracotta (#B5482E). Domain buildings
  (Great Forge, Storm Harbor, Grove of Beasts, Ossuary, Hall of Law) keep their colours (half pull, no roof shift).
  Re-run it after replacing a building model.
- **Walls**: new Tripo models from ElevenLabs images in the art direction style (`docs/reference/city_walls`):
  `art/city/wall/SM_CityWall.glb` (2,500 tris, 10.8 x 3.6 m), `tower/SM_CityTower.glb`,
  `gatehouse/SM_CityGatehouse.glb`. `city_view._walls()` lays as many wall sections as fit between the 16 towers
  (stretched to close the gap, taller with the Walls level), towers with their doors facing out, and the gatehouse in
  the southern gap; a missing model falls back to the old textured shapes.
- Tower (3,000 tris) and gatehouse (6,000 tris) models are in; all three are colour-matched like the buildings.

## Art direction, step 2: city layout (13 Dec 2026)
- No round stone pads or ring roads. The Sanctum keeps its plaza; each building stands on the grass of a fenced
  yard (`_yard`: low fence open toward the Sanctum, crates and hay in built yards); empty lots are fenced dirt yards.
- `_streets()` (built once): curving cobbled paths from the plaza to every yard gate and a main street from the
  gatehouse (it steps round a yard in its way); 28 cottages and townhouses (`art/world` models, far LODs) facing
  the centre and 34 oaks (`MapProps.forest`, tinted down) fill the free ground, clear of yards and streets; the
  domain's Seed on its altar in front of the Sanctum with a warm light. Fixed seed: the town is the same each visit.
- Cost (`perf_probe` city): 524 draws, 0.42M triangles (was 424 / 0.13M), textures 121 MB (was 112).
- Close-ups: `tests/probes/city_shots.gd` (gate, street, plaza, east wall).

## Art direction, step 3: light (13 Dec 2026)
Decisions (art direction doc): a new city starts bright and gains warmth and gold with each stage; team markers are
fixed colours (you blue, every enemy red), domain colours stay on cloth, roofs and banners.
- `Look.sky_ambient(env)`: ambient from a static procedural sky (cool blue from above, warm earth from below, rendered
  once, radiance 32 px) instead of one flat colour. City, battle, world map.
- `Look.rim(node)`: a warm rim on every lit opaque StandardMaterial3D under a node (copies cached per source material,
  High quality only). City buildings, houses and walls; every `Unit` model.
- `Look.corner_shade(parent, size)`: soft dark ground shade at the foot of buildings and houses (fake AO).
- `Look.divine_pool(parent, at, colour, size, energy)` + `shaders/divine_pool.gdshader`: an additive, breathing pool of
  the domain's light (`Look.DOMAIN_LIGHT`) on the ground plus an OmniLight. The city's Seed now stands on the
  Sanctum's raised cobbled plaza (two steps) inside its pool.
- `Look.stage_mood(env, sun, divine, stage)`: Seed stage = clear white sun, neutral saturation; each stage warms the
  sun, raises saturation and brightness a little and strengthens the Seed's light (x2.4 at Ascendant).
  `city_view._update_mood()` follows `Game.stage()`.

## Art direction, step 4: life (13 Dec 2026)
`scripts/fx/life.gd` (`Life`), all GPU particles or vertex shaders, no per-frame scripts except the villagers:
- `Life.smoke`: chimney smoke on every fourth city house, world-map cities and camps.
- `Life.banner` + `shaders/banner.gdshader`: waving cloth in the domain's main colour (`Look.DOMAIN_MAIN`), six round
  the Sanctum plaza and two inside the gatehouse; all face the same way, as wind would have them.
- `Life.birds` + `shaders/birds.gdshader`: eight birds circling the Sanctum (one MultiMesh, moved and flapped in the
  shader). High quality only.
- `Life.weather(parent, biome, centre, size)`: battle particles: pollen (grass), dust (steppe), snowfall, low marsh
  mist, rising embers. High quality only.
- World map cloud shadows: `shaders/terrain.gdshader` darkens soft patches of `macro_noise` drifting with the wind
  (`cloud_shadow`, `cloud_wind`, `cloud_scale`; one extra sample).
- Villagers: `art/city/villager/SK_CityVillager.glb` (ElevenLabs image `docs/reference/city_life/villager.png` ->
  Tripo hd v3.1, 7,700 tris -> mixamo rig -> preset walk + idle, 1024 px maps; dequantized with gltf-transform since
  Godot 4.3 can't read KHR_mesh_quantization). `scripts/city/villager.gd` (`Villager`) walks one street back and
  forth with pauses, the hips drift taken out of the walk. 12 on High, 6 on Low.
- Checked: `tests/probes/life_shots.gd` (snow / ember / marsh battles, world near home), `city_shots.gd`.

## Art direction, step 5: battle readability (13 Dec 2026)
- Team rings: fixed colours (you blue #3A8DFF, every enemy red), wider (0.86-1.1 x radius) and 85% opaque.
- Hit flash: `Unit._flash()` lays an additive warm-white overlay on the struck model for 0.18 s (attached only
  while it fades). Hit sparks are bigger (30, 0.1 m) and scale with the effect's size.
- Field edges: `battlefield._edges(biome)` rings the field with trees (`MapProps.forest`): snow-capped pines on
  snow, mixed woods on grass and marsh, a few dry oaks on steppe, dark basalt spires on ember
  (`MapProps.spires(xforms, tint, emit)`). The fighting area (44 x 60 m) stays clear.
- Ember ground: `crack_cool` in `shaders/ground.gdshader` (GroundMat "cool") turns the crack web to dark cinder
  outside a few hot patches, which still glow; the troops no longer drown in orange.
- Checked: `tests/probes/life_shots.gd` (adds a wide shot per biome), world probe 4/4.

## Art direction, step 6: UI skin (13 Dec 2026)
- `UiKit.game_theme()`: stone-and-gold skin (warm stone #2A2320, gold rim #C9A45C, heavier lower edge, soft
  shadow, Cinzel on buttons) for Button, Panel(Container), ProgressBar, HSlider, VScrollBar and label outlines.
  `GameSettings` merges it into `ThemeDB.get_default_theme()` at start: setting it on the root window does not
  reach HUDs, which sit under CanvasLayers (they stop theme inheritance).
- `UiKit.press_juice`: every button squashes to 0.94 on press and springs back (hooked through
  `GameSettings._on_node_added`). Buttons with long or two-line text switch to the body sans
  (`ThemeDB.fallback_font`), since Cinzel is for titles and short buttons.
- World map nav column widened to 280 px, 22 px text (Cinzel runs wide).
- Empty city lots: a small worked dirt patch (40% of the footprint) with stones, stakes, a timber pile and a sign
  inside the fenced grass yard, instead of a full dirt disc.
- Building level looks (`city_view._tier_trim`, art direction "three looks by level"): from level 10 a raised
  dressed-stone plinth (the model stands on it) and two banners in the domain colour at the front; from level 20
  taller banners, two stone braziers with live fire (`FireCrown`) and a pool of the god's light on the yard.
  Procedural, no new models. Checked with `tests/probes/tier_shots.gd` (levels 5 / 15 / 25, close-up and city).
- Grand models (14 Dec 2026): from level 20 (`Buildings.GRAND_AT`) every one of the 24 city buildings switches to a
  grand version, `art/city/<b>/SM_City<Name>Grand.glb` (`Buildings.model_at`; a building without one would keep its
  normal model). ElevenLabs images in `docs/reference/city_grand` (same identity, bigger and richer), Tripo hd v3.1
  (task ids in its `tripo_tasks.json`), baked to 6,000 tris (Sanctum 10,000), ORM 512 px, colour-matched
  (`colour_match.py` handles grand models too: `farmgrand` etc.). First batch: Sanctum, Farm, Lumber Camp, Temple,
  Barracks, Archery Range, War Camp; second batch (the other 17) the same day. Forge, Great Forge and Mine carry a
  glow map. Shiny Tripo metal reads black without reflection probes, so `tools/textures/tame_metal.py` softens it in the ORM (Academy and Hall of Law domes). A fully grand city (all 24 at level 25, `tests/probes/grand_shots.gd`): 1,076 draws, 0.72M triangles, 143 MB of textures; this is the late-game worst case. City draw batching (14 Dec 2026, `scripts/fx/batch.gd`, class `Batch`): the Mobile renderer draws every
  mesh on its own, so static opaque meshes that share a material are folded into one mesh per material. Walls and
  streets (houses) are merged once; every plot's yard, fence, plinth, poles and props are merged city-wide into
  `PlotBatch`, rebuilt (`Batch.unmerge` then `merge`) whenever a plot changes (`city_view._batch_plots`). Corner
  shades merge too (`batch_any` meta); building models, banners' cloth, light pools, villagers and fire stay as they
  are. The 70 pines beyond the walls are a MultiMesh forest (`MapProps.forest`). Fully grand city: 1,076 -> 470
  draws, shadow-casting surfaces 410 -> 59 (`tests/probes/draw_census.gd` lists what is drawn).
- UI audit: `tests/probes/ui_shots.gd` (title, city / site / heroes panels, menu, settings, welcome).
- Step 7 of the plan (new image prompts carry the shared style tail) is a rule in the art direction doc, already
  followed for the walls, tower, gatehouse and villager.

## Balance pass (14 Dec 2026)
Measured with `tests/probes/balance_probe.gd` (headless camp battles at 3x speed, each matchup from both sides;
`ONLY=triangle,tiers,lairs,boss`).
- **Bug fixed: rigged melee troops (T2-T5 infantry and cavalry, elites, champions, rigged Hollow) struck once every
  6.8 s**, because their Attack was Tripo's whole 6.6 s "slash" preset, while `UnitDefs` sets damage for a 2 s
  swing: a third of their intended damage per second. Their Attack is now the 2.2 s window round the swing
  (0.6-2.8 s, blow at 1.5 s, like the archers' 1.3 s aim window), and `RiggedUnit` rescales `damage` whenever it
  changes the cooldown, so every unit keeps the stats' damage per second.
- **Squad rally:** a unit that is attacked while idle brings idle allies within 6 m with it (`Unit._rally`), so a
  squad answers archers together instead of one by one. Never overrides a player order.
- **Results after the fix:** infantry > cavalry and archers > infantry hold at T1 and T2 from both sides. Cavalry
  beat archers when they charge; cavalry left idle under archer fire still lose (the player is meant to send
  them). Equal cost: T2 beats T1 (6 Spearmen beat 10 Militia, 5 left), T3 beats T2 (6 Shieldwardens beat 10
  Spearmen). Before the fix T1 beat T2. Lairs Lv 1-11 against a 30-troop army of the matching tier: all won with
  25-28 left, no spike (before: Lv 9 took 176 s with 16 left). Behemoth vs the 34 T4 army: won, 10 left in 80 s.
  World probe 4/4.

## First session (14 Dec 2026)
GDD "First session", for one player. `scripts/game/tutorial.gd` (`Tutorial`: steps, lines, voiced lines) holds the
steps; `Game.tut` is the step (saved; -1 = done, and old saves load as done); `scripts/ui/guide.gd` (`Guide`) shows
the step's line at the top and a pulsing pointer on the place or button to tap (an edge arrow when it is off screen).
- **New realm** -> `scenes/ui/Intro.tscn` (`intro.gd`): the fall (three lines and a falling seed, about 20 s,
  Skip), then five domain cards (portrait, god, pitch, voiced line from `audio/voice/god_<domain>.ogg`, ElevenLabs
  v4, one take each). The domain can be changed for free until Sapling (`Game.can_change_domain`, the God panel
  locks it after).
- **City:** the Sanctum is missing until the player taps the Seed; it rises from the ground (`city_view._plant`).
  New realms start without Farm and Barracks (`Buildings.TUTORIAL_START`); the tutorial builds them, instantly.
  Then "Train" on the Barracks.
- **World map:** 5 Militia train instantly; the domain's first Epic champion joins (modal); the nearest Lv 1 lair
  (camera goes there) -> Attack -> the battle (a line from the god) -> when the march brings the Faith home, the god
  speaks (voiced) and the road to Sapling is shown -> send gatherers to the nearest field -> "Your realm is yours".
  A lost first battle goes back to the hunt step.
- **First-day timers** (`Game.timer_cap`): nothing over 1 minute in the realm's first 30 minutes, nothing over 30
  minutes on day 1 (builds, research, training).
- Not for one player: joining an alliance, the newcomer shield, the shop rules.
- **Checked** with `tests/probes/tutorial_probe.gd` (plays it through the real buttons, screenshots every step):
  passes for Ember and Verdant. `tests/probes/check_scripts.gd` now loads every script under `scripts/`.

## Daily Rites, Ichor and speed-ups (14 Dec 2026)
- **Daily Rites** (`scripts/game/rites.gd`, `Rites`): five quests a day from a pool of ten (hunt, gather, train,
  build, collect, cast a power from Sapling, research with an Academy, heal with a Hospital, take a Pass or shrine from
  Awakened, win battles led by the champion), picked by the day number (hunting always one). Goals grow with the
  stage. Each pays Faith (30 a stage), resources (with the Sanctum), 5 Ichor and a 5-minute speed-up; all five pay
  the Rite of the Day (x3, Ore, 25 Ichor, a 1-hour speed-up). `Game.note(event, n)` counts; world map "Daily Rites"
  (with the number ready to claim) after the tutorial.
- **Ichor and speed-ups** (`Game.ichor`, `Game.speedups` {m5, h1, h8}): loot keys "ichor", "m5", "h1", "h8".
  `UiKit.speedup_modal` on every timer (building upgrades, research, the training queue): use speed-ups or finish now
  for 1 Ichor a minute, capped at 48 hours of finishing a week (the GDD's weekly cap). The tutorial ends with 100
  Ichor, three 5-minute and one 1-hour speed-up. Icons `art/ui/icons/ichor.png`, `speedup.png` (ElevenLabs).
- Checked with `tests/probes/rites_probe.gd` (headless: rites, claims, the day change, timer caps, speed-ups,
  Ichor finishing and its cap).

## Champions grow; ruins (14 Dec 2026)
GDD "How champions grow", for one player (`scripts/game/champions.gd`, `Champions`; `Game.champs`, `sigils`,
`relics`).
- You own the champions you recruit; the tutorial gives the domain's first Epic. Others cost Sigils (Rare 10, Epic
  20, Legendary 40) in the God & champion panel. Saves from before keep the champion they had.
- **Levels 1-60** from battle XP (15 x level for a win, 5 x level for a loss): +2% health and damage a level.
  **Stars 1-5** from Sigils (10, 20, 40, 80): +10% a star; passives at 2 (+5% march attack), 3 (+5% march defence)
  and 5 (skill twice as often). **Gear** (weapon, armour, charm; tiers 1-5) forged at the Forge from Relics and Ore
  (Forge level 1, 4, 7, 10, 13). **Kinship** +10% for a champion of the god's domain (it was only text before).
- Applied in battle (`battlefield._spawn_camp_battle`: champion health, damage, skill rate; `Game.army_mods(champion)`:
  march attack and defence).
- **Sigils and Relics**: lairs drop Relics (1 + level / 2) and Sigils (level / 3), the Behemoth x3 and 5 more Sigils,
  Passes and shrines 2+ Sigils and 4 Relics; **ruins** (the Heartlands' four, level 7) need a march led by the
  champion and pay the most Sigils and Relics, then lie empty for 15 minutes. Ruin battles use the ruins model.
- "Train champion" in the God & champion panel opens the champion's panel (XP, stars, passives, gear).
- Checked with `tests/probes/rites_probe.gd` (recruit, stars, gear, XP, march bonus) and `tests/probes/ruin_probe.gd`
  (a champion's march clears ruins: Sigils 0 -> 6, Relics 12, the champion levels up).

## The season against computer rivals (14 Dec 2026)
GDD "Seasons and endgame", for one player (`scripts/game/season.gd`, `Season`; `Game.season`, `age`, `dominion`,
`season_result`, `pantheon`, `titles`).
- **The calendar** (an Age of 56 days, `Game.day`): Awakening (days 1-14; the Outer Passes open on day 5), Shrine
  Wars (15-35; inner Passes and shrines open), the Hollow Tide (36-42: lairs +2 levels and back 2.5x faster, and
  every 8 hours the Hollow take back one of your Passes or shrines), Ascension (43-54: Gates level 14, the Heart level
  18 once you hold 2 Gates; Dominion 1 a minute a Gate, 6 for the Heart), Interregnum (55-56). The world map's site
  panels say when something opens; the HUD shows the phase; "Season" opens the calendar, the Age's rule, the
  Dominion standings and the Pantheon.
- **Rival alliances** (computer): three (`Season.RIVALS`) share the Gates you don't hold and take the Heart when they
  can; every 6 hours each Gate (or the Heart) you hold has a 30% chance to be stormed (`Game.site_lost`, a toast).
- **Rival lords**: the ten lord cities on the map are now beatable computer armies (`Game.lord_army`, every class at
  the tiers their level allows; outer lords level 2 + day / 6, Heartlands lords 6 + day / 5). Beating one plunders it
  (`Game.lord_loot`) and it rebuilds for 30 minutes. Lords never attack you (no city defence yet).
- **Ages** (`Season.AGES`, one rule each: Plenty +20% gathering, Ash +10% Faith, Storms faster powers, Iron less
  damage taken, the Hunt faster lairs), in turn.
- **Interregnum**: ranks by Dominion, Ichor (1000 / 500 / 400 / 200) and a title, a Pantheon record of the god; then
  "Begin the next Age": the city, troops, research and seed start again, champions, Ichor, speed-ups, titles and the
  Pantheon stay (`Game.new_season`), and the player chooses a god again (the domain cards, no fall).
- Checked with `tests/probes/rites_probe.gd` (phases, opening days, Tide raid, Dominion rates, results, carry-over)
  and `tests/probes/season_shots.gd` (a rival lord beaten and plundered, Gate panel, Season panel, results, the next
  Age's cards). `world_probe.gd` now starts at day 16.

## Weekly events and the Return Gift (14 Dec 2026; weekday cycle 15 Dec 2026)
- **Weekly cycle** (`scripts/game/events.gd`, `Events`; GDD Live ops): the same events on the same real weekdays:
  Builder's Rite Monday-Tuesday (builds, research), Hunter's Rite Wednesday-Thursday (lairs, ruins, Behemoth, Passes),
  the Faith Festival on Friday (1 point per 10 Faith earned), the War Rite Saturday-Sunday (rival lords, city
  defence, Passes and shrines, champion wins) with the **Behemoth Raid** (Behemoth loot x1.5 at the weekend).
  `Events.window(unix)` gives the running event, its key and its end (local calendar). Five milestones (50 to 800
  points); rewards reached but not claimed when an event ends come by mail. `Game.event_clock` fixes the time in
  tests.
- **Return Gift** (GDD Comebacks): loading a save 3 days or more after it was written gives 3 one-hour and one
  eight-hour speed-up, 50 Ichor and resources, with a short catch-up note (`Game.return_gift`, shown once).

## Saving and time away, repaired (16 Dec 2026)

- **`shell_probe.gd` hung** because it was older than the tutorial: New realm opens the Intro scene now, and the probe waited for the world map for ever. It now walks through the Intro and the city, checks what it sees, prints SHELL PASS / FAIL and gives up with the name of the stage it is stuck in. The game itself did not hang, but checking it turned up three real bugs:
- **Timestamps were rounded.** Saves were written with `var_to_str`, which keeps 6 digits of a float: the unix time in a save was up to 83 minutes off, so time away was lost or given for free at every Continue. Saves are now binary (`var_to_bytes`, exact); text saves from before still load.
- **Only 8 hours away counted**, a leftover from the 10x prototype: a 20-hour build stood still overnight, the Temple never filled its 12 hours, and the season day fell behind. Now `MAX_AWAY` is 3 days (the GDD's Return Gift starts there), the calendar moves day by day while it is played, and steps get coarser with the length (`AWAY_STEPS`), so 3 days take 0.1 s on the build machine instead of 4 s.
- **Time in the background was lost** when Android kept the app and resumed it: Godot does not count that time (measured: 8 s suspended, 0.14 s counted). `Game._resume` now plays it when the app comes back (`away_owed`, `settle_away`), reloads the open map or city and shows "Welcome back"; during a battle it waits until the map or the city opens. A glance away under a minute is played without the card.
- **Closing the game during a city defence lost the whole home army**: it stands in `pending_battle`, which is not saved. `save_game` now writes it back at home with the attackers a minute away: back within that minute you fight again, later the garrison has fought (both in `save_probe`).
- **Checked** with `tests/probes/shell_probe.gd` (SHELL PASS, with screenshots), the new `tests/probes/save_probe.gd` (SAVE PASS, no graphics needed: round trip of every saved field, a 20 h build, two days, ten days, background, clock set back, broken / cut / old / foreign saves), rites, tutorial and pacing probes. The background case is simulated by sending Android's pause and resume messages to the game, not tried on a phone.

## Phone notifications on Android (16 Dec 2026)

- **Plugin** `addons/local_notification`: an own small Android library (Java, Godot plugin version 2, singleton `LocalNotification`) with `show(title, text, seconds, id, alert)` and `cancelAll()`. `Scheduler` keeps the plan in SharedPreferences and sets one alarm each; `Receiver` shows it, also with the game closed, and sets the alarms again after a restart of the phone. Two channels: "City news" and "Attacks" (high importance). Tapping opens the game. Permissions: POST_NOTIFICATIONS (asked when the player turns notifications on), RECEIVE_BOOT_COMPLETED, SCHEDULE_EXACT_ALARM.
- **Timing**: Android batches alarms, so city news can come late (up to an hour when the phone has been idle for long). Attack alerts are exact on Android 12 and 13; from 14 on they may come up to 10 minutes early instead, unless the player allows exact alarms in the phone's settings. For an attack less than about 23 minutes off, the early part is 3/7 of the time left: the emulator test caught that a fixed 10-minute window could deliver such an alert after the attack. A phone lying idle for long (Android's Doze) may still hold an attack alert back unless exact alarms are allowed.
- **Build**: `export_presets.cfg` now uses the Gradle build. The APK workflow installs Godot's Android template, builds the library (`tools/build_android_plugins.sh`; the `.aar` is not committed), exports, and fails when the plugin, its receiver or the permission is missing from the APK.
- **Without the plugin**: set `gradle_build/use_gradle_build=false` and the plain export works as before (checked: exported and signature verified); the plugin takes no part unless its library is built, and `Notify` then shows nothing. (With the library built, Godot asks for the Gradle build.)
- **Notify**: also announces an attack that sets out while the player is away (its time is known: `_raid_next`); "Save and exit" hands over the plan too; Continue and New realm clear it.
- **At most 3 a day, over all visits**: the limit used to count per visit. `Notify.deliver` keeps the planned times in `user://notify.cfg` and only fills what is left of the last 24 h; attack alerts do not count (`rites_probe`, with a stand-in for the plugin). Store unix times in a ConfigFile as int: it rounds big floats like `var_to_str`.
- **Tests**: `.github/workflows/notification-plugin.yml` runs the scheduler on an Android 14 emulator (see the workflow run for its result). Not tested on a real phone, and the game itself was not started on Android here.
- **The offer** (GDD: ask after the first long build finishes): when a build of 15 minutes or more (`Notify.LONG_BUILD`) has finished, the city shows one card, "Shall we call you?" (`Notify.should_offer` / `offer`). The phone's own permission question comes only after "Yes, tell me". Asked once, never during the tutorial or in builds without the plugin; the switch in Settings stays. Checked in `rites_probe` and by screenshot with a stand-in for the plugin.

## Long press for details, tidier panels (17 Dec 2026)
- **Hold for details** (`scripts/ui/hold_card.gd`, `HoldCard`): a finger held 0.4 s on anything with details shows a card beside it, gone on release; the hold never presses the button, a drag still scrolls, two fingers and anything under an open menu do nothing. One `HoldCard` layer sits under the root window (GameSettings adds it). Give a control details with `HoldCard.on(control, callable_or_dict)`; a plain `tooltip_text` works too. `HoldCard` names no game state.
- **The cards** (`scripts/ui/details.gd`, `Details`, scenes only because it names Game): resources, Ichor, the realm and city status lines, raids, active powers, marches, troops, champions, god bodies, domains, powers, Aspects, talents, gear, banners, saved marches, buildings, research, reward rows; in battle the god's button and the selection line. Numbers come from the tables and Game when the card opens, never from the text. Champion skills and elite traits are described in words because their numbers live in code.
- **Panels on the world map** are `_w` wide: what fits between the minimap and the navigation (`SIDE`), at most 1240. Build rows with `_row()`, `_grid()` and `_cell()`. The X is in the title strip (`UiKit.close_x`), so no panel needs scrolling to close. Your city: troops in two columns (one with larger text at 16:9), home count on the portrait, price as icons (red = short), and what opens a locked tier in the same place as the Train buttons; it refreshes while open. Attack: what goes and the button on top, god switch, saved marches and Clear / Fill in one row, troops with portraits in 2-4 columns. An open letter or Codex page has the panel to itself.
- **Thumb size**: `UiKit.press_juice` raises every button to at least `UiKit.THUMB` (60) units both ways. Small row buttons: `UiKit.small_button`. Long times read "17h 36m" and "1d 12h" (`WorldOverlay._clock`).
- The tutorial pointer marks buttons low on the screen too (it used to show an edge arrow over them); a brightened square plate no longer turns into gold leaf when pressed (`gilded.gdshader`).
- **Check**: `tests/probes/hold_probe.gd` (real touches; BIG=1, WIDE=1 headless for 20:9, SHOT_DIR with xvfb for pictures), `skin_shots.gd` (more screens: full army, talents, Codex list, speed-up, city cards).

## Painted skin (17 Dec 2026)

Everything code draws now has a painted texture, made on ElevenLabs (16 sheets, 1,339 credits; `tools/textures/source/ui/*.webp`, generation ids in `source/elevenlabs.json`). `tools/textures/cut_ui.py [skin|icons|scenes|fx|mats]` cuts them into the game's files.

- **`UiSkin`** (`scripts/ui/ui_skin.gd`; not `Skin`, Godot has a class of that name) hands them out: `tex` (art/ui/skin), `scene` (art/ui/scenes), `fx` (art/fx/sprites), plus builders: `panel`, `topbar`, `plate`, `bar`, `parchment`, `header`, `plaque`, `backed`, `gild`, `decal`. A missing picture falls back to the old plain drawing for most UI parts.
- **`PlateBox`** (`plate_box.gd`) is a StyleBox whose end ornaments keep their shape at any button size; tall, square and portrait buttons use a nine-patch tile.
- **Every button** gets its plate from the theme, and `UiKit._dress` adds an icon from the start of its text (`BUTTON_ICONS`) and the padding that clears the ornaments. `set_meta("bare", true)` opts out.
- **Gold-leaf lettering**: `shaders/gilded.gdshader` changes only gold-coloured text, so one material works on whole buttons and labels.
- **Panels** carry a painted strip with their title (`_title(text, head)`, `UiSkin.header`, `UiKit.modal(..., head)`); letters and Codex pages are ink on parchment. City building names are plaques drawn by `CityOverlay`, like the world map's.
- **Title, opening and god cards**: a title painting and logo, one painting per line of the opening, a hall behind each god. Victory and defeat have a painted band.
- **Effects**: flames, smoke, dust, sparks, snow, mist and sparkles are painted sprites; selection, move, target and shockwave rings are ground decals; Fire Burst aims with the Ember circle and a cast power turns the domain's circle on the map (Umbra has no circle of its own and uses the shockwave ring).
- **Surfaces**: sea, marsh and lava shaders mix in painted tiles; banners are woven cloth, the Sanctum plaza is mosaic on paving, the Godwell spires are obsidian, empty plots are soil, crates are timber, arrows and boulders are textured. Tiles in art/textures: T_Gold, T_BasaltSlab, T_Parchment, T_Cloth, T_Paving, T_Obsidian, T_Water, T_Lava, T_MarshWater, T_Bark, T_Timber, T_Soil, T_Mosaic.
- **Bug found on the way**: glowing `MapProps.tmat` materials added their tint to the texture, so Hollow crystals were flat cyan and spires flat grey; they now multiply.
- Import settings matter: the project default compresses textures in blocks, which spoils UI art, so `art/ui/skin` and `art/ui/icons` are committed as lossless and `art/ui/scenes` as WebP.
- Pictures of every screen: `tests/probes/skin_shots.gd` (`ONLY=title|world|city|guide|fight|battle`, `BIG=1`, `LOW=1`).

## Play-test round (16 Dec 2026)

Tools: `tests/probes/monkey_probe.gd` (a random player on the real buttons and map, for hours of realm time; reports script errors, impossible numbers, lost units, buttons off the screen), `clip_sheet.gd` (pose strips of every character, with the real death), `battle_film.gd` (a battle close up, frame by frame), `defence_probe.gd`. Found and fixed:
- **Orders**: a tap near the horizon sent troops marching off the battlefield; orders now stay on the field.
- **The Huntmother** stood, walked and fought backwards (`turn` in UnitDefs); the Trebuchet was mounted backwards too.
- **Strikes went backwards**: beasts, Rotwings, floating Hollow and siege engines lunged away from their target (forward is -Z).
- **Catapults and Trebuchets throw**: the arm is cut out of the one-piece model by position at load and hinged (`SiegeUnit.ARMS`).
- **Riders** slid off the saddle and bent through the horse (`RiggedUnit._sit_still`); a dying horse fell on its own rider.
- **Spears** hung before the face: upright at rest, free in a blow. Nerys's and Silas's staffs were upside down, Mira held her hook by the wrong end. Long weapons of the dead fall flat instead of standing in the air.
- **Casters** walked a metre away from their shadow while casting. Dead beasts sank into the ground.
- **Health bars** of big gods and engines cut through the body.
- **Interface**: leftover window handlers from closed screens (an error for each), the march count pushed off the top bar by five-digit stocks (now 90.1k), two city labels on top of each other.
- Not judged: how motion feels at full speed (checked in still frames), sound, a real phone.

## Motion pass: blows, steps, skills (17 Dec 2026)

Tools: `motion_probe.gd` (headless numbers for every unit: hit time against the furthest point of the weapon or hand, foot speed against ground speed, height of the dead), `skill_film.gd` (five pictures of every champion's skill, god's blow and Sapling's attack; `GROUP=gods`), `clip_sheet.gd` with `PLAN="Attack@0.7,Death@1"` and `VIEW=side`, `battle_film.gd` with `DIST` and `FROM`.
- **Walks**: only the first unit of each rigged type walked at the right speed. The clips are shared and the hips' drift is removed once, so every later one measured no drift and played its walk at 2.5x. The drift is now kept on the clip. Horses run at their own measured pace (`RiggedUnit.PACE`); the Huntmother, Stonegrub and Ashmaw walked backwards (their clips play in reverse now). Paces from powers and Aspects change the steps too.
- **Shots** (`PoseBake`): the Tripo "shoot" clip aims 115 degrees away from the target. Archers now stand side on, draw and loose at 0.78 s with an arrow on the string; crossbows are shouldered and kick. Five of seven bows were held string first. Missiles leave from the hand, or from the top of an engine's arm.
- **Thrusts** (`PoseBake`): spears and lances stab, level, out at 0.75 s (they were swung over the head); halberds, axes and swords keep the swing, its hit moved from 1.50 to 1.42 s. The Paragons' lance and the Stormriders' trident were held by the wrong end.
- **Between blows** archers and spears hold their stance ("Ready"), so they do not bob up and down.
- **Casts** are a 2.4 s window (throw at 1.3 s) instead of the 5.4 s preset. Beasts rear and lunge (0.55 s), bodies without a skeleton strike at 0.5 s: hit and pose together. Damage per second is unchanged (`_prepare_model` rescales it).
- **Skills** had no motion and struck a target at any distance. Blows and volleys are now the attack itself, in reach; heals, guards and rallies raise the weapon or throw ("Skill"); rings open where the blow lands; volleys send a missile to each target. The god's button sends him at the nearest enemy and he strikes when he reaches it.
- **The dead**: floating or sunken bodies are set on the ground (`_settle`).
- **Standing under fire**: idle cavalry within 20 m answer archers, also when the one hit is already fighting; a unit whose foe has fallen goes on to the next one in the fight within 14 m. A unit sent into a melee that blocks its way joins it after 1.5 s (a god could walk on the spot all battle).
- **Balance after it**: the tier 1 and 2 triangle holds from both sides (before, Outriders lost to Slingers when they stood idle); lairs Lv 1 to 11 won with 27 or 28 of 30; champions +0.27 to +0.41 and god bodies +0.31 to +0.41 on the old bench (army alone -0.03).
- Left: at most 10 of a type are drawn (each carries the rest, `CROWD`); the Umbra Sapling's tiny steps still slide; the Knights' horse and the Huntmother have short steps and slide a little; not seen at full speed on a phone.

## Feet, blends, stand-ins (18 Dec 2026, animator)
Tools: `feet_probe.gd` (foot-in-contact speed of every walk/run clip at 1x: `IDS=...`), `blend_probe.gd` (each change
of clip for every rigged type: largest joint step in a frame against its clips and against its own blow; `BLENDS=`
tries cross-fades), `battle_film.gd` now takes `ARMY="Spearmen:60,..."`, `ENEMY="Husk:80,BoneBell:1"`, `LEFT=1` (resumed).
- **Feet**: paces re-measured on the foot (`RiggedUnit.PACE`: Knights' horse 0.64, Stormriders 1.21, Huntmother -0.29,
  Bone Bell 0.32) and `STRIDE` for two-legged rigs whose hips drift further than their feet step: the Umbra and Aurum
  Saplings walk with their run (scuttle), Tide / Verdant Saplings, Rootbreaker, Dorran, Toma at their foot speed.
  Clamps 2.7 (two legs), 3.6 (beasts: the Huntmother walks its cycle at 3.45x), 3.3 (horses). A grown god (node
  scale 1.15 / 1.3) takes fewer, longer strides (`Unit.play`, horses too). Slip now 0-1% for the eleven (was 9-84%);
  64 of 67 walks within 8%. Movement speeds unchanged.
- **Blends** (`Unit.blend_for`, `RiggedUnit.BLEND_TO/BLEND_FROM`): at 0.15 s almost every change but idle/walk moved a
  joint faster than the unit's own blow (casters' windows and the cheer start far from idle). Into a blow a third of
  the way to its hit (0.15-0.45 s; from the archers' and spears' stance 0.15), a call at least 0.3, a hit 0.25, death
  0.35 (was 0.1), cheer 0.6, idle/walk 0.25, out of blows, hits, calls, cheers 0.5. Damage times unchanged (the clip
  clock starts at the change; every hit is after the fade). Worst left: idle to cheer 2.1 (Silas), idle to hit 2.3.
- **Stand-ins**: units of one model share its clips, so a stand-in body fought with the blow of whoever was built
  first (Benedikt slashed with Kael's sword, Radiant thrust with the Sunknight's lance). A unit that fights
  differently from the clips' first owner now gets its own clip list (`_alias_clips`, meta `how`); casters never thrust.
- **Films** (21 a side, Bone Bell host; resumed at half strength; stand-ins with `GODSEED_NO_PACK=1`): resumed units
  start in their lines (no slide), nobody frozen in the fight; the Bone Bell stays at the back of its host until reached.
- Left: Paragons' horse measures 0.19 m/s at the hooves (-83%: unchecked whether the clip or the probe); riders whose
  horse dies sit upright on it while it falls; `ring_shock.png` mask is in `tools/textures/cut_ui.py` (`disc`), the
  shared art is not re-cut.

## Riders fall, the Paragons' horse, blows that cannot be measured (18 Dec 2026, animator)
Tools: `rider_probe.gd` (`MODE=death`: hips height through the rider's death clip; `MODE=hooves`: per low bone of a
horse's walk its lift, swing, speed in contact and height going back / forward; `CHAIN=1`, `WEIGHTS=1` print the
leg chains and skin weights), `clip_sheet.gd` takes `ZOOM=1.5` (camera further out) and `DEATH_WAIT=frames` (first
frame after the death).
- **Riders** (`RiggedUnit._throw`): the horse rolls onto its side in 0.9 s (back toward the rider's right); the rider
  tips with it, still seated, for 0.3 s, is thrown clear past its back (the seat's influence fades as he flies) and
  is on the ground at 0.85 s, beside the horse. His own death clip plays from 0.75 s, so its hips reach the ground
  (1.6 s into every rider's death) as he lands. A lance or trident falls flat beyond him. Before: he stood up beside
  the horse and then fell. Short weapons (the Dread Riders' flail) stay in the dead hand, as on foot.
- **Outrider** (one baked model): its death clip already throws the rider; its lance stood upright in the ground. A
  still copy now falls flat beside it (`Unit.drop_meshes`).
- **Paragons' horse** (0.19 m/s at the hooves): the probe is right, the clip and rig are wrong. The front-right hoof
  and half of the front-left (skinned to two chains, `bone_7-9` and `0_Left_Limb_1-4`, that move differently) are
  lower going forward than back (7 vs 9 cm) and drift forward 0.14-0.20 m/s while down: they shuffle. The hind-left
  leg has no bones below the hip (rigid). The hind-right and the other front-left chain step at 1.05-1.46 m/s, which
  is the pace used (1.15). Needs a re-rig or a new walk (Tripo/Blender); not done.
- **Blows the probe cannot measure**: Slinger (no hand bones the probe knows): side strip at 0.9-1.55 s, the sling
  comes forward level at 1.17 s, the release. Titan Engine (no arm): the frame kicks back at 0.20 s, stone out at
  0.22. Tempest (no skeleton): its attack now turns once quickly so the trident is back at the front, and it is
  highest, at 0.22 s as the bolt leaves (before it was half a turn away, the surge at 0.45). Radiant: arms out at
  1.1-1.17 s and held to 1.55; the bolt leaves at 1.30 inside the held throw (the probe's 1.41 is the hand creeping
  2 cm); left as is. Catapults, Trebuchets, Arbalests are within 0.03 s. Dread Riders read +1.42 off: the flail head
  hangs furthest forward at rest; its fastest point is 1.49 against the hit at 1.42.

## The Paragons' horse re-rigged (18 Dec 2026, animator)
- **Rig**: `tools/blender/build_paragons_horse.py` (headless Blender, `pip install bpy`; run it through
  `python3 -c "import bpy; __file__='tools/blender/build_paragons_horse.py'; exec(open(__file__).read())"`, a bpy
  script file crashes in glog init here) builds `SK_ParagonsHorse.glb` from the unrigged `SM_ParagonsHorse.glb` (same
  mesh, BC / N / ORM / E textures kept, 5.88 MB). 25 bones: Root, Spine_0-2 (the rider sits on Spine_1, at v1's spot),
  Neck, Head, Tail_0-2, four legs of upper / fore / cannon / hoof. Weights: body and caparison on the spine, each leg
  below the hem (z 0.6) rigid per bone with 6 cm blends at the joints, the long fire tail on the tail chain. The v1
  Tripo rig (a front leg on two chains, a hind leg with no bones) is gone.
- **Move clip** (`walk`, the name the game plays): a trot on diagonal pairs, 1.0 s, each hoof down 38%, planted
  fetlocks move back at exactly 1.53 m/s (`PACE`), 2-bone IK per leg (knees forward, hocks back), hooves fold in the
  swing; the body is 5-6.5 cm crouched so the straight legs reach both ends of the stance (miss 0.6 cm). Idle is that
  clip frozen and death the horse's roll in code, as for the other horses.
- **Measured**: feet_probe 1.52 (pace 1.53; was 0.19 against 1.15); motion_probe slip 0%; rider_probe hooves: all four
  hooves at the same speed in contact, 10 cm low going back, 21 cm going forward. At 2.13 m/s it plays 1.4x.
- Left: the trot is quicker in step than the other horses' (1.4 cycles/s against about 0.7-1.2); the barding does
  not move with the legs (legs swing under it).

## Rules and settings the GDD asked for (16 Dec 2026)

Found by reading the GDD's Design tab against the code; one-player rules that were missing:
- **Rival attacks have weight.** They were about 25 troops against 800 and never won. `Game.raid_army` grows the attackers to 35-80% of your whole army (at home and marching, weighed by tier), one in five to 90-140% from day 7. The red line says the odds against what is at home now (`raid_odds`), so troops out on marches leave the city open. The battlefield shows both armies at one common scale. `tests/probes/defence_probe.gd` (real battles, no input): attackers "weaker" or "a match" lose, "stronger" ones win. In the pacing simulation 1 of 50 attacks breaks through (its army is home at night); pacing unchanged.
- **Wounded god**: a sacked city halves Faith income and locks powers for 8 hours and costs 10% of the Faith earned toward the next stage (never a stage).
- **Picks hold**: the Awakened body could be swapped at will. Now the first choice holds (saves from before get one free choice), and one **Rite of Rebirth** an Age swaps one pick, body included.
- **Three saved marches** in the attack panel (an empty one saves the troops picked, "Save" overwrites). Troop buttons step by 1/20 of the contingent, and Attack sits above the troop list.
- **Settings**: subtitles (every voiced god line, on by default, `Sfx._subtitle`), vibration, larger text (interface x1.15), less motion (no button springs, birds or weather).
- **Panels scroll** when taller than the screen (`UiKit.scroll_into`): with many troop types the top used to be cut off.
- Screenshots: `tests/probes/access_shots.gd`. Vibration was not felt on a phone.
- Still open from the GDD for one player: long-press for details. (The first download under 150 MB: "Download split".)

## App icon (16 Dec 2026)

- The Ember Seed on a night-blue glow, rendered from the game's own model: `tests/probes/app_icon_probe.gd` (cut-out render), then `tools/textures/app_icon.py`. Files in `art/ui/app_icon`: `icon.png` (512 px, project icon and store size), `icon_192.png`, and the two 432 px layers Android 8+ cuts to a circle or rounded square. Checked at 288 to 48 px in a round cut; not seen on a phone.

## Economy pass (16 Dec 2026)

- **Measured** with `tests/probes/pacing_sim.gd`, which now prints every resource each day and a ledger of where resources came from and went (`Game.ledger`, filled by `add(loot, src)` and `spend(cost, n, sink)`; not saved). Before: stocks grew without end (day 21: 770k Grain, 880k Timber, 500k Stone; day 56: 1.9M / 4.5M / 2.7M / 1.0M Ore), builders' timers were the only brake, and Faith was never spent.
- **Changes**: production growth a level 1.16 -> 1.10 (the Temple keeps its own 1.19, so Faith pacing holds); Lumber Camp 40 -> 20, Quarry 25 -> 12, Mine 15 -> 13 a minute at level 1 (the Farm stays at 40: upkeep is Grain's sink); building cost growth 1.38 -> 1.39; Hollow lair loot about a third lower (Grain 140 + 80 x level, Timber 80 + 45, Stone 25, Ore 15 from level 4).
- **Power ranks** (GDD Balance, was missing): after Ascendant each of the god's powers can be raised to ranks 2-5 for 100,000 / 200,000 / 350,000 / 550,000 Faith (`Game.buy_rank`, `ranks` saved, reset each Age); each rank +10% effect (`Game.pw(id)` scales every power's numbers) and -10% recharge. Buttons in the Powers panel.
- **After**: day 21: 590k Grain, 240k Timber, 150k Stone; stocks build while the Sanctum waits at 20 for Ascendant, then go into the costly levels 21-25 (now resource-gated); Grain runs tight under T5 upkeep at Ascendant (the pressure upkeep is for); 900k Faith goes into ranks. Pacing: Sapling 2, Awakened 6, Exalted 18, Ascendant 36, Sanctum 25 on day 55 (targets 2, 7, 21, 35, 25 by 56). The sim now saves for the Sanctum when resources are all that block it.

## God voice sets, first batch (16 Dec 2026)

- One voice per god (ElevenLabs v4, one take per line, audio tags such as [whispers] performed): Kharzul (Ember) "Grav", Merrowen (Tide) "Grizzy", Sylvara (Verdant) "Raven", Nocthis (Umbra) "Callum", Solenne (Aurum) "Kristen". The five intro-card lines (`audio/voice/god_<domain>.ogg`) were re-voiced so each god sounds the same everywhere.
- 12 lines per god, `audio/voice/<domain>_<key>.ogg` (trimmed, mono, -16 LUFS): `greet_soft` (Seed and Sapling, whispered), `greet` (Awakened on), `win`, `loss`, `power`, `aspect`, `march`, `stage1`-`stage4` (the `Lore.STAGE_LINES`, whispered at Sapling, full voice by Ascendant). Text in `Lore.GOD_VOICE` / `STAGE_TAGS`; `Lore.subtitle()` drops the tags.
- Played by `SfxBus.god(domain, key)` -> `Sfx.voice()`: one line at a time, music ducked 8 dB while the god speaks. Hooks: city entry (at most every 3 minutes, not in the tutorial), stage up (1.2 s after the chime), an Aspect pick, casting a power, sending a march with the god, the end of a battle (win / loss).
- **Second batch (16 Dec 2026)**: 12 more lines per god (60, same voices and processing): `aspect_<aspect id>` for each of the 30 Sapling / Exalted / Ascendant Aspects, and `greet_` / `win_` / `march_<body>` for each of the 10 Awakened bodies. `SfxBus.god(domain, key, variant)` picks through `Lore.voice_key`: an Aspect always has its own line, a body shares the moment with the general line about half the time (`Game.voice_body()`, from Awakened on). Choosing a body plays its greeting. 1,611 credits (half price through the connector). `rites_probe` checks that every line has its file; nobody has listened to the takes yet.
- **Third batch (16 Dec 2026)**: 12 more lines per god (60): `idle1`-`idle4` (city chatter, every 100 s while the city is open and no card is), `built` (about one build in three), `raid`, `held`, `sacked` (an attack sets out, its report), `age_<phase>` (with the story card; the Awakening has none). Chatter and `built` start at Sapling. Recorded as one take per god and cut at the pauses, 2,352 credits. An offline recogniser (pocketsphinx, choosing among the god's 12 lines) matched 58 of 60 files; the other two (`ember_held`, `ember_sacked`) are growled and were checked by their place in the take only. Nobody has listened to them.
- A body's set is now 33 lines, inside the GDD's 30-60. Left for later: loss and power lines per body.

## God growth and Aspect parts (15 Dec 2026)

- `scripts/fx/god_look.gd` (`GodLook`, no Game reference) does the GDD's "bodies grow at Exalted and Ascendant and gain added parts".
- **City** (`city_view._update_god`, rebuilt when the stage, body, an Aspect or the Ascended look changes): Seed on its altar (Seed), the domain's Sapling on the altar (Sapling), then the Awakened body standing on the plaza in front of the Sanctum, 6 m tall at Awakened, 12 m at Exalted, 20 m at Ascendant (`CITY_HEIGHT`).
- **Battle and march**: the god body is x1.15 at Exalted and x1.3 at Ascendant (`BATTLE_GROWTH`) and wears the same parts; the Ascended gold glow moved to `GodLook.gild`.
- **Parts**: the Sapling Aspect gives an aura of motes in the domain colour (rising for the first pick, circling for the second); the Exalted Aspect a head piece; the Ascendant Aspect a back piece. 20 models in `art/gods/parts/<aspect id>/SM_Part_<Id>.glb`: Tripo text-to-model hd v3.1 with PBR textures, decoded from meshopt with gltf-transform, loose stray bits cut, baked with `tools/blender/bake_asset.py` to 3,000 tris and 1024 px BC / N / ORM (+ E for the Ember pieces). Task ids in `art/gods/parts/tripo_tasks.json`.
- **Fitting**: head pieces ride the head bone, back pieces the upper spine (`mixamorig_` / `tripo__` prefixes stripped). Seat height and crown width per body (`HEAD_FIT`) were measured from each body's skinned head vertices. The floating Leviathan and Tempest carry them on the model at the top / back of their box, back pieces at 65%. Rigged bodies are measured from their skeleton, because Tripo skinned meshes report boxes many times too big.
- **Checked**: `tests/probes/god_shots.gd` (city, stages 0-4, `GOD=<domain>:<body>[:b]`), `tests/probes/parts_shots.gd` (every body with its A or B parts, front and back).

## Power sounds and domain music (15 Dec 2026)

- Each of the 15 god powers has its own sound, `audio/sfx/power_<id>.ogg`, played by `world_map._power_fx` (`SfxBus.play("power_" + id)`).
- `build_done` plays when a building finishes (`city_view._on_built`); `mail` plays on `Game.mail_came`.
- Five 90 s themes, `audio/music/theme_<domain>.ogg` (fade in 1 s, fade out from 86 s, loudnorm I=-18). The world map and the city call `SfxBus.music("theme_" + Game.domain)`; `Sfx.music` falls back to `world` if a theme file is missing. Battle keeps its own loop.
- Made with ElevenLabs (sfx `eleven_text_to_sound_v3`, music `eleven_music_v2_5`, one take each). Speech-to-text on the five themes returned no words.

## Story chapters, mail and notifications (15 Dec 2026)
- **Story chapters** (`Season.CHAPTERS`): every Age has five beats, one as each phase begins (Awakening, Shrine Wars,
  the Hollow Tide, Ascension, Interregnum), shown on the world map once (`Game.story_beat`, `story_seen`) and kept in
  the mail.
- **Mail** (`Game.mail`, `send_mail`, `claim_mail`; world map "Mail" with the unread count): defence reports, the
  Age's results and its Ichor (claimed from the mail), unclaimed event rewards, story beats. 40 kept; carries over
  between Ages.
- **Notifications** (`scripts/game/notify.gd`, `Notify`; Settings "Notifications", opt-in, asks for the Android
  permission): when the app goes to the background, `Notify.plan` lists builds, research and training that finish
  within a day (at most 3) plus an attack alert 5 minutes before a raid; `Notify.deliver` hands them to an Android
  local-notification plugin (singleton `LocalNotification`), see "Phone notifications on Android".
- Checked with `tests/probes/rites_probe.gd` (event calendar, milestones, mail, story beat, notification plan) and
  `tests/probes/season_shots.gd` (mail screen).

## City defence (14 Dec 2026)
Rival lords attack your city (one player; `Game.raid`, `_tick_raids`, `start_defence`, `_finish_defence`,
`_auto_defend`).
- No attacks during the 72-hour newcomer shield (realm age) or the tutorial. Then every 18-30 hours a lord (outer
  ones before day 15, any after) marches with `lord_army(level)`. The **Watchtower** gives the warning time (10
  minutes + 5 a level): a red line on the world map counts down and a toast calls the army home.
- On arrival, if the world map is open, the **defence battle** opens: your whole army at home, your god and champion
  if home, in front of your city (`site_kind` "defend"); the **Walls** make defenders take 2% less damage a level
  (up to 40%). Every loss is wounded while the Hospital has room (GDD: defending your own city). A win pays half the
  lord's plunder value; a loss lets them plunder a quarter of everything above what the **Storehouse** protects
  (1000 + 1500 a level).
- If you are elsewhere (city screen, a battle, away), it is fought without you: tier-weighted army strength with
  the Walls and your god against theirs. The world map shows a report either way.
- Walls, Watchtower and Storehouse texts now say what they do.
- Checked with `tests/probes/rites_probe.gd` (shield, warning, plunder, Storehouse) and
  `tests/probes/defence_shots.gd` (warning, battle, report: held).

## Talents, the Codex and the god's voice at each stage (15 Dec 2026)
- **Talents** (`Champions.TALENTS`): one point a level from level 10, spent in three paths of four talents (5
  ranks each): Field (march attack, march defence, champion damage, skill sooner) for the marches the champion
  leads; Garrison (defenders safer at home, Hospital room, attack warning, Storehouse protection) and Gathering
  (gathering speed, carried, march speed, city production) for your city while it is your lead champion
  (`Game.lead_talent`). Reset for 50 Ichor. Champion panel: "Talents" tab.
- Fixed: the Iron Will passive and the march defence bonus made troops take *more* damage (defence is a
  damage-taken multiplier); they now lower it.
- **Codex** (`scripts/game/lore.gd`, `Lore`; `Game.codex`, carries over between Ages): 29 pages in four groups.
  The myth and your god from the start; the Godwell when you first take a Pass; the other gods when a champion of
  theirs joins you or you choose them; each kind of Hollow (and each Behemoth) the first time you beat it; six ruin
  tablets, one per ruin cleared. Season panel -> "Codex"; a toast names each new page.
- **The god speaks at each new stage** (`Lore.STAGE_LINES`, a scene with the god's portrait and a line per domain
  and stage; text only, no new voice recordings).
- **Second champion** (`Game.second`, `second_home`; GDD "a lead and a second champion"): picked in the God &
  champion panel; joins attacks with the lead, fights with its own strength (the march bonuses come from the lead)
  and learns at half the lead's XP.
- The opening's three lines now tell the GDD myth (the Maker, the five gods, the seeds).
- Checked with `tests/probes/rites_probe.gd` and `tests/probes/ruin_probe.gd` (talent and Codex screens; the
  ruin unlocks the first tablet).

## Rules closer to the GDD, and real time (15 Dec 2026)
- **Upkeep** (`Game.upkeep`, `_tick_upkeep`): every troop (at home, marching, wounded) eats 2 Grain an hour per
  tier. Out of Grain, training and healing stop; troops never desert. The city panel shows the upkeep.
- **March slots** (`Game.march_slots`): 2 at Seed, 3 at Sapling and Awakened, 4 at Exalted, 5 at Ascendant.
- **Scouting**: Hollow camps from level 5, Passes, shrines, the Godwell and rival lords show only an estimate
  ("about 14-26") until scouted; "Scout" (50 Grain) sends a fast march (faster with the Watchtower) and the report
  lasts an hour (`Game.scouted`).
- **Losses** (GDD "Losses and healing"): every loss in a Hollow hunt (lairs, ruins, Behemoths) is wounded; field
  battles wound 60% while the Hospital has room; defending your city wounds all while it has room.
- **Healing**: 25% of the troop's training cost and half its training time, one at a time.
- **Keeper level** (`Game.keeper_xp` from all Faith ever earned, carries over): unlocks banner colours (Keeper 5,
  10, 15, 20, 30; Season panel) used by the city's banners. **Ascended**: a god that won an Age wears a gold glow in
  battle (`battlefield._ascended_look`, kept through hit flashes by `Unit.rest_overlay`) and stands as a stone
  statue on the Godwell's rim in later Ages (`world_map._build_statues`).
- **Stage scenes** now also remember the Aspects you chose.
- **Real time** (the biggest change): the prototype ran 10x compressed. Now `Buildings.TIME_SCALE` is 1 and
  `UnitDefs.STAGE_FAITH` is the GDD's 2,000 / 20,000 / 120,000 / 450,000; the Temple makes 1 Faith a minute at
  level 1 and stores 12 hours; a shrine pays 40 Faith an hour. Marches, lair respawns and battles keep their short
  times. The first-day caps keep the first hour quick.
- **Pacing check** (`tests/probes/pacing_sim.gd`): a computer player plays the 56 days, 5 sessions a day (collects,
  claims, builds the Sanctum first and uses speed-ups on it, researches, trains, gathers and hunts what it can beat).
  Battles are an army-strength estimate. Result: Sapling day 2 (GDD 2), Awakened 6 (7), Exalted 18 (21), Ascendant
  37 (35), Sanctum 25 by day 45 (56). Resources pile up for an active player (Grain over a million late), so upkeep
  bites only a player who neglects farms; a later economy pass can tighten that.
- `UiKit` no longer depends on the Game autoload (`SpeedupModal` holds the speed-up card): that dependency broke
  script loading in `-s` probes.
- Checked with `tests/probes/rites_probe.gd` (upkeep, slots, scouting, healing, hunt wounds, Keeper level).

## Balance of the five gods and the late game (17 Dec 2026)

Measured with `tests/probes/gods_probe.gd` (real battles, one thing changed at a time, 3 jittered runs; `ONLY=`, `MATCH=`, `SEEDS=`) and `pacing_sim.gd` (`DOMAIN=all`, `PICKS=0000` = Aspect A/B per stage; it now casts powers, raises the champion, sends siege and mixed marches, takes Gates, and prints each day's work as "todo" rows). Margin = our health left after a win, minus theirs after a loss; on the tier 3 bench attack x1.1 is about +0.1, x1.4 about +0.27. Noise is about 0.05 to 0.1. Defence is now per tier (`TIER_DEF`), so "before" and "after" margins are compared within a column, not across.

**Broken or worthless before, and what changed**

| What | Before | Now |
|---|---|---|
| Rootbreaker Treants | far worse than the troop they replace (-0.34 against +0.05) | own share of the class numbers (`mul`), mend 1% a second |
| Stormriders, Veil Archers | their traits did nothing | +20% damage; 30% less damage taken |
| Ashborn | up to +30% as they fall | up to +50% |
| A god in battle | same strength at every stage, lost among tier 5 troops | `GOD_GROWTH` x1 / 1 / 1.25 / 2 / 3.2 |
| God bodies | casters (Tempest, Radiant) twice as good as the rest | hp / dmg per body in `GODS`; a Fire Burst left unused for 4 s is thrown by the Flameborn himself |
| Champion rarity | price only | `RARITY` x1 / 1.2 / 1.4 on health, damage, skill |
| Guard and rally skills | 25% / 15% for 4 s, weakest | 34% / 28% for 6 s |
| Siege | useless (no walls anywhere) | Passes, Gates, Heart and lords' cities have walls (3% + 2% a level, at most 35% less damage); a tenth of the march in siege breaks them. The Kilnwalker breaks half |
| Big marches | only 10 of a type fought, the rest were only losses | each one shown carries the rest (`CROWD`, square root), on both sides |
| Upkeep by tier | 2 4 6 8 10: tier 2 lost to tier 1 | 2 3 5 7 10: each tier beats the one below at equal upkeep |
| Archers against infantry | lost from tier 4 | `TIER_DEF` 1 / 1.5 / 2.2 / 3.1 / 4.2 (was 1 / 1.6 / 2.6 / 4.2 / 6.5) |
| Fogbank, Whisperer, Wraithlord, Dawnbringer | ran out before the armies met | count from contact; Dawnbringer heals when the army falls under 70% health |
| Gates | a level 14 lair, no challenge for tier 5; the panel showed a Guardian the battle did not have | a host (10 Passes' worth, the Heart 15) with its Guardian |
| Lords late in the Age | about 60 troops against 250 | `lord_host` (level 10 x3.3), plunder grows with its square root |
| Powers with a target | not castable on Gates, the Heart, ruins | `Divine.HOLLOW_KINDS` |

**Aspects and powers** (texts in `divine.gd` are the rules): Forgeheart 15% less upkeep; Pearlkeeper 15%; Wavecaller 15% march and +10% archers; Tempest 15%; Undertow and Tidal Surge also weaken the Hollow by 10%; Deepcrown drowns 10%; Maelstrom 12 s; Harvestheart adds 5% production; Beastfriend 20%; Green Crown 8%; Gravekeeper 15%; Grave Call 20%, Soulbinder 30%; Veilstep hides your marches for 5 s of the fight (Nightveil 8 s); Endless Night 20%; Magistrate 10% training and 4% building; Edict 10% and building too; Arbiter 8%; Bulwark 25%; Highsun 20%; Sun-Eater 25%. Meteor Brand: 15% more damage taken (defence -20% did nothing to Husks). Warfire 15%, Cataclysm 18%. Thornwall 0.8% a second (was 1%: the only right pick).

**Results**

Pacing (all five gods; before, the same player: Ascendant on day 37 for every god measured):

| God | Sapling | Awakened | Exalted | Ascendant | Sanctum at the end | Faith | Dominion, you v best rival |
|---|---|---|---|---|---|---|---|
| Ember | 2 | 6 | 18 | 37 | 24 | 894k | 71k v 98k |
| Tide | 2 | 6 | 18 | 37 | 24 | 893k | 122k v 56k |
| Verdant | 2 | 6 | 18 | 36 | 24 | 964k | 149k v 35k |
| Umbra | 2 | 6 | 18 | 37 | 24 | 891k | 85k v 87k |
| Aurum | 2 | 6 | 18 | 36 | 24 | 943k | 150k v 35k |

The B picks (1111) land on the same days. The Sanctum ends at 24, before and after these changes, where the older simulation reached 25 on day 55: this player also pays for the siege workshop, the domain building and gear. Dominion was about 165k v 25k for everyone; now who holds the Godwell is open (the same god gets 70k in one run and 119k in another: it is luck, not the god). No attack out of 52-54 got through (1 in 52 before, for four of the gods measured).

God bodies (Awakened, tier 3 bench, no god -0.01; Ascendant, tier 5 bench, no god +0.26) before -> now:

| Body | Awakened | Ascendant |
|---|---|---|
| no god | +0.09 -> -0.01 | +0.17 -> +0.26 |
| Flameborn | +0.15 -> +0.28 | +0.18 -> +0.41 |
| Kilnwalker | +0.21 -> +0.31 | +0.23 -> +0.50 |
| Leviathan | +0.20 -> +0.25 | +0.22 -> +0.51 |
| Tempest | +0.29 -> +0.26 | +0.20 -> +0.47 |
| Elderwood | +0.21 -> +0.28 | +0.18 -> +0.49 |
| Huntmother | +0.14 -> +0.24 | +0.23 -> +0.50 |
| Reaper | +0.19 -> +0.32 | +0.24 -> +0.50 |
| Wraithlord | +0.21 -> +0.31 | +0.23 -> +0.50 |
| Sunknight | +0.21 -> +0.31 | +0.19 -> +0.49 |
| Radiant | +0.34 -> +0.30 | +0.31 -> +0.47 |

Saplings: all five +0.62 to +0.64 (none +0.63): equal, and too small to matter in an 18-troop fight.

Elites in place of their tier 5 troop (none +0.15): Ashborn +0.22, Stormriders, Rootbreaker and Sunguard +0.24, Veil +0.23. Before (none +0.05): +0.17, +0.04, -0.34, +0.17, +0.05.

Champions at level 20 without Kinship (none -0.01):

| Skill | Rare | Epic | Legendary |
|---|---|---|---|
| strike | Corin +0.28 | Mira, Vesper +0.28 | Kael, Odrin, Morvane +0.35 |
| volley | Ysra +0.23 | Nerys +0.32, Sela +0.30, Fenn +0.24 | |
| heal | Toma +0.24 | Silas +0.32 | Oona +0.34 |
| guard | Lio, Hale, Aldric +0.28, Pip +0.26 | Dorran, Bram, Tavian +0.35 | Seraphine +0.39 |
| rally | Edda, Benedikt +0.27, Kaya +0.20 | Iria +0.28 | |

Before, all guards +0.17 and all strikes +0.32 whatever the rarity. At level 60 with a whole tier 5 march against the Heart (alone +0.30): Kael +0.52, Nerys +0.49, Oona +0.62, Seraphine +0.61.

Aspects at Ascendant with all the god's powers up (none of the three picked: Ember +0.48, Tide +0.47, Verdant +0.45, Umbra +0.44, Aurum +0.53), A / B; "map" = no battle effect by design:

| God | Sapling | Exalted | Ascendant |
|---|---|---|---|
| Ember | Warbrand +0.50 / Forgeheart map | Pyrelord +0.54 / Ashcaller map | Sun-Eater +0.53 / Worldsmith +0.54 |
| Tide | Wavecaller +0.50 / Pearlkeeper map | Undertow +0.57 / Maelstrom +0.58 | Deepcrown +0.54 / Skyrender +0.58 |
| Verdant | Harvestheart map / Beastfriend +0.47 | Bloomward +0.57 / Wildbloom map | World-Root map / Green Crown +0.51 |
| Umbra | Gravekeeper map / Whisperer +0.44 (hidden under Veilstep here) | Soulbinder map / Nightveil +0.46 | Endless Night +0.50 / Deathless map |
| Aurum | Magistrate map / Shieldbearer +0.57 | Arbiter map / Bulwark +0.56 | Dawnbringer +0.60 / Highsun +0.57 |

Powers (none +0.10, first row of each god wakes at Sapling, then Exalted, Ascendant): Meteor Brand +0.21, Warfire +0.21, Cataclysm +0.24; Stormroad map, Fogbank +0.23, Tidal Surge +0.22; Overgrowth map, Thornwall +0.18, World-Tree +0.15 and Faith; Veilstep +0.14 and the Passes, Grave Call (troops back), Eclipse +0.20; Sunward Shield +0.23, Edict map, Judgment +0.22.

Triangle, equal cost, tier 1 to 5: infantry beat cavalry +0.55 to +0.65; archers beat infantry +0.51, +0.47, +0.29, +0.18, +0.07 (tier 5 before: -0.15); cavalry beat archers when they charge, -0.25, +0.18, +0.01, +0.17, +0.38 over both sides. Equal upkeep, a tier against the one below: +0.18 to +0.52 everywhere (tier 2 before: -0.11 to -0.32).

Siege: 18 tier 3 troops against a level 14 Pass -0.39, with two Trebuchets more 0.00, with four more troops instead -0.12; against a lord's city -0.04, +0.37, +0.28; against a lair siege adds nothing. Four siege among 18 is too many.

Where a whole march stands (god and champion along): Gate, tier 3 -0.55, tier 4 +0.47, tier 5 +0.78; Heart, tier 4 -0.35, tier 5 +0.57 (hosts of 12 and 18 Passes; they are 10 and 15 now); level 12 lair and Behemoth +0.75 to +0.99; a level 16 lord against tier 5 -0.01.

**What there is to do, by phase** (simulation, 5 sessions a day; hunts, gathering, the Behemoth, Rites, powers and one rival attack a day go on through the whole Age):

| Days | New work | Gap found |
|---|---|---|
| 1-14 Awakening | buildings, research, outer Passes (5), first champions and stars | none |
| 15-21 | inner Passes and shrines | none |
| 22-35 | one or two buildings a session | **worst gap**: every shrine taken by day 18 and nobody came for them. Now the rival alliances try twice a day and succeed half the time |
| 36-42 Hollow Tide | Passes and shrines to win back, Ascendant, power ranks | nothing new to fight. Now a horde marches on the city about every day, 0.8 to 2.0 of your army's strength (`Season.HORDE_SHARE`), the Behemoth with the last one; a held city earns Faith, Relics, Sigils |
| 43-54 Ascension | Gates and the Heart, retaken about 7 times a day; war losses to replace | Gates were a walkover: hosts (above). Research ends about day 47 and the champion is level 60 about day 45 |
| 55-56 Interregnum | results, the next Age can begin at once | little to do, by design |

**Known limits**: the simulation weighs battles by strength. A horde of 1.4 or 2.0 looks the same on the battlefield (10 of a kind at most, and every type of yours shows at least one), so big hordes are easier fought by hand than their odds say. Cavalry still lose to archers when they are left standing under fire.

## Texts that tell the truth (17 Dec 2026, writer)
- **One source for a number.** Powers and Aspects carry `amt` in `Divine.POWERS` / `ASPECTS`; Game reads them (`Game.pv(power, i)` with the rank, `av(aspect, i)`, `av_or(aspect, power)`) and the text shows them (`{0%}` percent, `{0x}` multiple, `{0}` as it is). Never read `["text"]` from those tables: use `Divine.power_text(id, Game.pw(id))` and `Divine.aspect()`. Change a number in the table and both follow. Same for event points (`Events.text`), season phases (`Season.phase_text`), elite traits, champion skills, walls and god growth (`Details.trait_text`, `skill_text`, `walls_line`, `god_growth`, from the constants in `Unit`, `ChampionSkill`, `UnitDefs`). `Game.power_secs` and `power_recharge` are the real times (Aspects, Litany, rank, the Age's rule): the panel ignored Litany and the Age before. No rule changed: 80 rows of every bonus, all gods and picks, are identical before and after.
- **Texts that were wrong**: Walls "up to 40%" (it is 50%); the Hospital heals for a quarter of the whole training cost, not for Grain; "Arrives with gear" on the Forge; buildings that do nothing in one-player say so (Market, Rally Hall, Embassy, Ossuary, Hall of Law); a shrine pays while you hold it, not "for the rest of the Age"; Dreamweavers weaken your troops, they do not heal (GDD and code); "strike back" is nobody, not only the Hollow; siege is weak against troops except the Treants; the Godwell goes to the most Dominion, not to whoever holds the Heart last. Lairs in the Tide panel now show the level, garrison and loot they really fight with (+2).
- **New rules explained where they are met**: the attack panel shows what the walls stop and how much the siege picked now breaks (`Game.breach`, the same sum as the battle; hold the line for the card); Gates, Heart, shrines and Passes say who comes for them and how often; each phase's letter shows its rules under the story; the season panel and the results say the Age can go to a rival (`Season.verdict`); the stage scene says how much stronger the god now fights; the horde has its own raid card. What is taken from you is written to one "Land lost" letter a day (`Game._lost`; before, losses while away were silent).
- **Story**: lore, chapters, opening and tutorial lines were gone over against the GDD. Two rival lords were renamed (Lord Bram and Lord Corvin sounded like the champions Bram and Corin). No recorded line was changed; lines worth re-recording are listed in `tools/text/strings.md`.
- **Translation**: `tools/text/strings.py` writes `tools/text/strings.md`: every player-facing string with file and line, marked plural / name / glue / order / voiced, and the sentences that will break.
- **Check**: `tests/probes/text_probe.gd` switches powers on and off and compares Game with the number in the text, and checks that every voiced line has its recording (`DUMP=file` writes every effect value, to compare two versions); `tests/probes/text_shots.gd` takes the pictures.

## Test round after the team day (17 Dec 2026, QA)
- **Where the fallen go** (`Game._settle_losses`, one place for every battle): each of them goes to exactly one place. First those who walk home with the march (Gravekeeper, Deathless under Eclipse), then the Hospital (hunts: all the rest; your city: while there is room; field battles: 60% while there is room), the rest are dead. Before, a hunt with those Aspects gave the same troops back twice. Grave Call (20%, Soulbinder 30%) raises the dead first and then gets the wounded out of their beds; before, it made new troops after a hunt. It also works after a defence fought while you were away.
- **Two marches to one place** (`Game.fight_over`): the second turns back when the first has cleared or taken it, also when both arrived while you were away. Before, it fought a beaten lair or a Pass you already held, for a second loot.
- **Starting army**: the Ember Sapling is a Militia for the other four gods (it stood in every army).
- **A Pass that is lost shuts at once**; before, marches could go through until the map was opened again. The island (`WorldGen`) is made once and kept, so every later opening of the world map is about 0.45 s shorter on this computer (1.1 s -> 0.65 s).
- **Probes**: `troops_probe.gd` (10,367 checks: every battle, god, pick, Hospital; recall, closing the app); `pass_probe.gd`; `oldsave_probe.gd` (saves of 16 Dec, commit a1d117c, days 3, 16 and 44 in `tests/fixtures/saves`: keep them, and add new ones when the save changes); `age_probe.gd` (a whole Age, the results card, the second Age); `tour_probe.gd` (city at each stage, battle in each biome, opening times, leaks). `monkey_probe.gd` has `GOD`, `LOW`, `BIG`, closes the app at random moments and counts troops over every battle. Set `XDG_DATA_HOME` to your own folder: all worktrees share one `user://save.dat` otherwise.
- **Draw calls**: `perf_probe.gd` opens a new realm, so its world numbers include the welcome card (about 480 draws of 1,200-1,500). In Godot 4.3's Mobile renderer every letter of text is one draw; without the card the interface is about 500 of 690. Godot 4.4 batches 2D.

## Test round on day two (18 Dec 2026, QA)
- **FastText boxes after a scale change** (fixed): Godot throws a font size's glyph pages away when the window's scale
  (font oversampling) changes; FastText cleared its kept letters only when it saw a new oversampling, so a change and a
  change back before its next draw (Larger text on and off, a resize and back) left it pointing at freed pages: letters
  drawn as solid boxes ("PL██N"). Now, once a frame for each font size, one kept letter is checked against Godot's
  page (`FastText._current`); the map plaques' kept lines too (`Line.check`). Cost: one TextServer call per size per frame.
- **"VICTORY" / "DEFEAT"** were English in every language (all-capital texts escape the scan): the banner now says
  "Victory" / "Defeat" with `uppercase` and has the six translations (machine-made).
- `CityView._update_status` no longer fails when a refresh comes while the city is being left (seen in `lang_shots`).
- **Probes**: `text_hunt.gd` (FastText against Godot's text, control by control: wrapped, cut, centred, outlines 1-12,
  spacing, Polish, German, numbers that changed length, buttons in every state with icons, a scrolled list, a modal,
  hundreds of new glyphs, the window scaled; `CASES=`, `live_` cases: Larger text turned on with nothing redrawn).
  `battle_close.gd` (the real battle scene closed at the start, in the middle, on the VICTORY banner, 3-6 times each,
  9 kinds of battle; a defence away 5 and 11 minutes). `monkey_probe.gd` `PACK_AT=<frame>`: the pack lands mid-game.
  `tests/fixtures/saves/main31f_stage{1,3,4}.dat`: saves of the last main before day two (31f383c, monkey-made).
- **Left**: after Larger text is turned on, a few letters of wrapped labels in `text_hunt` live_labels differ from
  Godot's (up to 174/255 on a handful of pixels, one glyph each) until the next redraw; the game's own screens
  (`hud_draws SWITCH=1`) show 0. Symbols (warning sign, stars, envelope, arrow) are not in Cinzel or the body font:
  they come from the system's fallback font, unchecked on a phone.

## Test round on the Saga (18 Dec 2026, QA)
- **A wanderer or caravan that left** (fixed): a march sent to a wandering Behemoth or a caravan that left before it came
  (or that a first march had beaten) fought with a script error (`Saga.event_battle` read an emptied event) and a plain
  lair or field battle. Now `Game.fight_over` turns it back like a siege that ended; `event_battle` / `event_loot` are
  safe on an emptied event (a battle resumed after closing the app).
- **Map events without the world map** (fixed): `Saga.map` was filled only by the world map, so time away played while
  loading (before the map opens) and a session spent in the city brought no wanderers, waves or caravans, and after a
  new Age it kept the old Age's island until the map opened. Now `Saga._tick_map` patches the shared island
  (`WorldGen.island()`, which the world map uses too) when the map is empty or of another Age.
- **Every Behemoth wanders** (fixed): the wanderer was `BEHEMOTHS[(day + 2) % 5]`; every 40 h is 5 days in 3 steps, so
  only 3 of the 5 ever came and the Codex pages of Ashmaw and Rotroot could not be reached. Now each in turn
  (lifetime count `saga.stats.wanders`).
- **Probes**: `saga_edges.gd` (events that leave, two marches to one wanderer, a siege on a place lost, all in truce,
  truce and Keeper rewards answered twice and across a save, a collapsed Pass, closing in a siege battle with a truce
  letter waiting; 27 checks). `saga_ages.gd` (GODS=a,b,c: three whole Ages of the simulation in a row; per Age the
  Saga's and the save's size, letters twice on a day, truce and island letters, events, the Crown, locked Codex pages).
  `saga_shots.gd` takes `BIG=1` and names pictures by language. `tests/fixtures/saves/main425_{day45,stage3}.dat`:
  saves made with the code of 425edc9 (main before the Saga).
- **Measured**: `perf_probe.gd SAGA=1` (day 47, siege, caravan, wanderer, wave): world 320 / 245 / 321 draws (whole,
  home, Godwell), the same as without (the events have no art of their own). A 30-minute monkey at stage 4 (Umbra,
  seed 9, 54,000 frames, 100 scenes): 0 bad, 0 script errors, 0 orphan nodes; on the world map objects 4,682 -> 6,031
  and memory 315 -> 404 MB, back to 313 MB on the title screen (to watch: a longer run to see whether it levels off).
- **Left**: see the QA report of this round (the simulation gathers nothing from fields, so gather steps of the sagas
  are never reached in `pacing_sim`; a march to a collapsed Pass is stopped only by its site panel).

## Long sessions: what leaked (18 Dec 2026, QA)
- **Rim copies** (fixed, the leak): `Look.rim` kept one rim-lit copy per source material, keyed by its instance id,
  for ever. Each battle and each city visit loads the models again with new materials, so the cache grew about 18
  copies a battle (3,550 after a 90-minute monkey) and kept those models' textures in memory. Now every 64 new
  copies the cache drops those whose source is gone. That was also the ~50 objects a round in `tour_probe` (now flat).
- **Lambdas on Game** (fixed): `WorldMap` and `CityView` connected `func(_m): SfxBus...` to `Game.mail_came` /
  `march_home`. A lambda that does not use `self` is not tied to the scene, so it stayed connected after the scene was
  freed: one more connection (and one more mail sound) per visit. Now methods. Rule: connect a scene to Game, Sfx or
  the window with a method, or disconnect on exit (as `UiKit.scroll_into` does).
- Android back closes the top card (it closed the oldest one when cards were stacked). `Sfx.cues_heard` keeps 200.
- **Measured** (`monkey_probe LOG=1 SEED=9 STAGE=4 MINUTES=90`, the same 73 battles and 134 map visits both times),
  world map, minutes 2 / 20 / 42 / 60 / 85: objects before 4,793 / 5,761 / 6,777 / 7,477 / 8,839, after
  4,787 / 4,831 / 5,150 / 4,967 / 5,349; memory before 321 / 367 / 403 / 428 / 474 MB, after 321 / 266 / 359 / 313 /
  380 MB (it moves with the models and sounds loaded, no climb). `leak_probe MODE=battles` 40 rounds: +20 objects a
  round before, flat after. Idle, zoom and pan, marches, panels (cards closed): flat before and after.
- Caches that grow and stop: FastText glyphs (about 3,200 kept letters), `Sfx._streams` (each sound once, ~75),
  Lang (capped 3,000), FastText lines (capped 400). Cards left open stack (each is a few hundred nodes) until closed.
- **Probes**: `leak_probe.gd` (MODE=idle|panels|marches|zoom|battles|mix, a census every game minute, LEVEL/CLIMB at
  the end), `leak_census.gd` (monitors, every static cache, Game's connections, tweens), `monkey_probe LOG=1`.

## Size that counts, raid bosses, closing in battle, pacing (18 Dec 2026, design)
- **Size counts truthfully.** A battle field holds at most 2 x `UnitDefs.LINE` (21) troops plus leaders (43 measured at most), shared between the sides (`UnitDefs.lineup`, `room_for`: every type in its share, at least one of each). Each one shown carries the rest of its type in full (health and damage x sent / shown; `CROWD` and the square root are gone), and the leaders of an army (your god and champions, a host's boss) grow with it: x troops / 21, never below 1, so a battle of 200 a side plays like the measured 21-a-side bench. The battle's top line counts the troops behind those shown. Survivors and losses come from `Battlefield._state()`.
- **Weights from real battles** (`tests/probes/truth_probe.gd`: one army against another grown to a ratio of `Game.strength`; "even at" 1.00 = true). `UnitDefs.weight` = `TIER_STAT` x `CLASS_WORTH` (infantry 0.95, cavalry 1, archers 1.1, siege 0.6), the Hollow by level (`level_worth`), a boss with its host. Even at (the player's side keeps a ~5% edge): the same T3 army at 18, 54 and 216 a side 1.04 / 1.05 / 1.05; T2 v T3, T4 v T3, T5 v T4 1.06-1.10; lairs Lv 6 / 10 / 14, a Gate, a Behemoth 0.94-0.98 after the new Hollow weights. `Game.defence_strength()` adds the god (`GOD_WORTH` 0.15) and champion (`CHAMPION_WORTH` 0.15) and takes the square root of attack / defence bonuses and Walls; `raid_odds` and the defence fought without you use it.
- **Odds against results** (`defence_probe.gd`, `ROLLS`, `HORDE=1`, `TIDE_DAY=42`; lord and horde attacks at 0.6 to 2.4 of your army): shown ratio 0.38-0.77 "far weaker / weaker": won; 0.90 "a match": won with 112 of 292 (lords) and 286 of 560 (horde) left; 1.03 "a match": lost narrowly; 1.16-1.55 "stronger": lost. The Tide's hordes are now 0.8 to 1.5 of your army (`HORDE_SHARE`, was 2.0: the last ones could not be won); the day-42 Behemoth is part of the horde's strength.
- **Gods and champions back on their table** (gods_probe bench; after the motion pass they were ~0.1 high: bodies Awakened +0.31 to +0.43, champions at level 20 +0.25 to +0.48): `GOD_BASE` 0.87 on every body, `GOD_GROWTH` 1 / 1 / 1.05 / 2.2 / 3.7, champions 400 health and 23 (ranged 17) damage. Now (1 run each): bodies Awakened +0.24 to +0.40 (none -0.10), Ascendant +0.46 to +0.59 (none +0.29); champions +0.22 (Ysra) to +0.40 (Kael, Odrin), Legendary +0.30 to +0.40, Epic +0.25 to +0.37, Rare +0.22 to +0.34 (none -0.13).
- **The Behemoth is a raid boss**: 13,000 health and 160 damage (was 6,000 / 120), and its lair is `BEHEMOTH_HOST` 1 / 1 / 3 / 6 / 10 lairs strong by your god's stage (`Game.guards`; 4 / 8 / 13 put Ascendant back to day 39), so a whole march of the time is needed (whole marches of 200-245 with god and champion still win it with +0.85 to +0.89); its Faith grows with the square root of the host. 13,000 health left the bench of 34 tier 4 troops without a god 8 and 15 of 34 in two runs (was 23): now 14,500 (weight 65). Gates and the Heart: `GATE_HOST` 17, `HEART_HOST` 20 (were 10 and 15 under the square root).
- **Closing the app in a battle**: the save keeps the battle as it stands (`Game.battle_state` -> `Battlefield._state`: how many of each type still fight and their health, the god's and champions' health; `m["fought"]`, `raid["fought"]`). Opening it again the battle goes on from there, never with full troops. A defence waits `BATTLE_WAITS` (10 minutes) for you; later the garrison fights it out from the strengths left (`_auto_defend`). A pause (a phone call that does not close the app) changes nothing. `troops_probe` checks both.
- **Pacing** (`pacing_sim.gd`, all five gods, picks 0000, and Aurum 1111): Sapling 2, Awakened 6, Exalted 19-20, Ascendant 35, Sanctum 25 on day 53-55 (before: Ascendant 37-39, Sanctum ended at 24). Dominion is now about 16-30k against the best rival's 130-140k: the simulation dares a Gate only at even odds with marches of about 160. Levers: Behemoth Faith x sqrt(host), `SHRINE_FAITH` 48, `COST_GROWTH` 1.382, Lumber Camp 24 and Quarry 14 and Mine 14 a minute, lair Timber 120 + 45 a level, 2,500 Timber at the start. The simulation weighs battles with `Game.strength` now and dares a Behemoth or a Gate at even odds.
- **First hour** (`FIRST_HOUR=1 CITY=1 WAIT=120 pacing_sim.gd`: one hour acted on every 5 s, prints each stretch with nothing to start; without `CITY` a free march slot counts as something to do, and then there was no wait over 45 s).

## The Saga: the late war, new Ages, quests, map events, Deeds (18 Dec 2026, design)
One player against the computer: more to do in an Age and more reason to play the next. Rules and tables in `scripts/game/saga.gd` (`Saga`, takes the game state as `g`), state in `Game.saga` (one saved Dictionary; `Saga.fix` fills old saves, `Saga.carry` keeps sagas, lifetime counts, Deeds and Keeper rewards into the next Age). UI only in existing panels: tabs in Daily Rites, letters in Mail, lines in the Season panel and the site panels. Nothing shows before day 2 of the first Age (the first hour is as it was).
- **The late war (days 40-56).** Day 40 the Iron Covenant declares war; day 46 the Drowned Moon declares war too, or offers a truce if you hold 2 Gates. Truce letters on days 44, 48, 52 (Accept / Refuse in the letter; the price is mostly Timber and Stone, `200/2000/800` x Sanctum level, measured against the simulation's day-44 stocks): 36 h without storms or sieges from them. Every 10 h an alliance at war besieges a place you hold (Gates in Ascension, else Passes and shrines); a march breaks it within 6 h (their host: a lord army of outer level +1/+2), else it falls. Gate and shrine storms now come from alliances at war three times as often and never from one in truce. **War Orders**: three a day from day 40 (hold 2 Gates, break a siege, beat lords, take Gates, hunt, champion wins, a caravan), in Ascension each pays Dominion: 500 or 3% of the leading rival's (a siege broken 2%), so a daily player can close in. A war council letter every day 40-55. **The climax**: day 54 (the Last Night) the alliance at war besieges the Heart until the day ends; whoever holds the Heart then wears the Godwell Crown, +15,000 Dominion (the results card says who).
- **Each Age is new.** The Age's Hollow (`AGE_HOLLOW`: 40% of the Husks swapped at equal strength for Stonegrubs, Rotwings, Dreamweavers, Hollow Knights; Husks in the Hunt), the Behemoth order turns by one each Age (`UnitDefs.behemoth_shift`), three Age events on days 10, 25, 46 (a day-long boon each, 15 in all), and the island changes with the props it has (`AGE_MAP`, applied by `Saga.patch_map` on the world map and in the simulation): a lair turned to ruins, a lair and a field changed places, one Pass collapsed for the Age; a letter says what changed.
- **What carries over.** Keeper level rewards by mail (Ichor every level, Sigils and a 1-hour speed-up every 5); titles that do something (`TITLE_POWERS`: Ascended +5% Faith, Exalted +5% gathering, Steadfast 3% less damage, and the Deed titles); the Pantheon (+2% production for each different god in it); finished god sagas (a gift in every Age).
- **Quests.** Rites panel tabs: War Orders; **Labours** (four a week, bigger than the Rites); **the god's saga** (8 steps per god in its voice, 40 in all; the end gives a title "Chosen of ...", a Codex page in the new "Sagas" group and a gift for every Age: Ember +5% attack, Tide +8% march speed, Verdant +8% gathering, Umbra 4% less damage, Aurum +8% building speed; progress is kept per god across Ages); **Oaths** (one per champion, five kinds; kept: +5% health and damage for good, `Champions.OATH_POWER`); **Deeds** (13 achievements, each a title, four with a banner: Behemoth bone, Siege iron, Godwell crown, Saga silver).
- **The map.** From day 6: a wandering Behemoth at a lair (8 h, every 40 h), a Hollow wave over one of the six sectors (lairs +2 levels, loot x1.5, 6 h, every 60 h), caravans at fields (6 h, every 30 h) to raid (a rival's: twice a city's plunder) or save (from the Hollow: Ichor, Relics, Sigils, a speed-up). Ruins offer a choice: search them, or break into the deep vault (4 levels and twice the Hollow, 2.5x the loot, Ichor and a Codex tablet; once a day, the ruin then stays empty 45 min). Each shrine has a blessing besides its Faith (`BLESSINGS`, turned each Age). Champion gear sets: all three pieces of tier 2+ give +2% health and damage a tier (`Champions.set_tier`).
- **Measured** (`pacing_sim.gd` STEP=20, all five gods, the simulation now plays the Saga as a keen player: claims, truces only with something to keep, one Saga march a session, the god stays for the Behemoth, one vault a day): Ascendant day 34-36, Sanctum 25 on day 54-55 (without the Saga, `SAGA=0`: 35 / 55); Dominion about 80k against the leader's 146-152k (was 21k against 173k). An Age of the simulation meets 3 truce letters, 21-25 sieges broken, 24 wandering Behemoths, 26 caravans, 38 vaults, 3 Age events, Keeper rewards to level 50, 53-63 claims, 8 Deeds; it never holds the Heart (it dares Gates only at even odds), so the Crown went to the Covenant. `age_probe` checks all of that and the second Age (Ash: a lair is ruins, a Pass collapsed, more Rotwings, the Behemoth order turned, the letter); `saga_shots.gd` (pictures with xvfb) opens every new panel, makes a truce and breaks a siege through the real buttons.
- **Texts**: 255 new, all six languages machine-made (no native speaker has read them).
- **Not done / open**: the god's saga steps that need lords (the simulation never attacks lords, so it stops at step 4 of Ember's saga); no new art or sound (events reuse lairs, fields, ruins and Passes; a collapsed Pass still shows its fortress); no new god voice lines for the saga; Dominion is still hard to win against the rivals' Gate income (the Crown and the Orders narrow it); the deep vault and caravans have no own battle scenery.

## The Saga's look (18 Dec 2026, technical artist)
Every Saga event has a mark on the map and its battles their own scenery, made from the models, textures and sprites
already shipped (no new pictures, no new models, 0 credits).
- **Map** (`SagaLook`, `scripts/fx/saga_look.gd`, a node the world map adds after its sites): reads `Game.saga` twice
  a second and rebuilds only the mark whose state changed. A **collapsed Pass**: the fortress sunk 3.4 m, squashed
  and leaning, its tower drums and slate roofs fallen across the road, a rubble mound wall to wall, dust (High), a dark
  ring; its plaque shows only the name on grey. A **siege**: a ring and ten banners in the alliance's colour, their war
  camp outside, three campfires, a smoke column seen across the island; the plaque turns the alliance's colour.
  **Alliance colours** (`SagaLook.ALLY_COL`, after their letters): Covenant iron-rust, the Drowned Moon grey-violet
  wax, the Thornbound green. **Wandering Behemoth**: the beast (its rigged model, idling) on the lair, a violet ring
  and beam. **Hollow wave**: a purple ring and violet mist (High) over every living lair of the sector. **Caravan**:
  three wagons (planks, wheels, a cloth cover in the owner's colour) rolling up and down the field's road, a ring;
  a caravan to save has Hollow crystals round its field. **Deep vaults**: an open stair framed in stone with cyan
  light welling up beside every ruin whose vault is open today (a cyan beam far out). **Blessings**: a beam and ring
  per shrine in the blessing's colour. **The Crown**: a turning gold crown and beam over the Heart (the alliance's
  colour if they wear it). **The war**: while an alliance is at war (not in truce) the sky greys, the air browns, the
  sun warms and dims 12% over 3 s, and back. Event sites keep their plaques when zoomed far out.
- **Cheap**: rings and beams go through `SagaLook.glow` (any number in one draw each, colour and strength in the vertex
  colour; `shaders/saga_ring.gdshader`, `saga_beam.gdshader`); vault frames, rubble, banners and wagons are merged per
  material; wagons, the war camp, the Behemoth and mist are not drawn beyond 160-200 m.
- **Battles** (`SagaScene`, `scripts/fx/saga_scene.gd`; `Battlefield` asks `SagaScene.decor` before its usual
  scenery and calls `SagaScene.mood` after its light): a **caravan** fight on a road down the field with the wagons
  stopped behind the guards, one overturned, spilled crates, the owner's banners; a **deep vault** underground: basalt
  floor, black air, cave spires and hanging teeth, Hollow crystals, three cyan lights, no weather; a **siege relief**:
  the besieged place behind the besiegers (Pass fortress, shrine, Gate or the Sanctum), their palisade with gaps,
  two war camps, banners, fires; **the Last Night**: the same before the Sanctum at night (moonlight, fires, torches).
- **Checked**: `tests/probes/saga_look.gd` (xvfb, `SHOT_DIR`, `QUALITY=low`, `ONLY=`): every mark near and far, the
  war light and its return in truce, the four battles front and back, draw calls per picture. Sheets: `docs/godot_shots/saga_look_map.jpg` (before left, after right), `saga_look_battles.jpg`.
- **Not done**: the battles' grass tufts still show on the vault's basalt; no phone measured.

## Winning an Age on Dominion, the simulation bot, the first hour (18 Dec 2026, design)
- **The simulation plays the whole Saga now** (`pacing_sim.gd`): it fights rival lords at 1.25 odds (their plunder valued like
  a good lair), and in Ascension `_godwell()` comes first in a session: a siege on a Gate or the Heart (the Last Night's
  decides the Crown) is broken with the god and the strongest full march (`_full_march`: best troops first, siege a tenth);
  then the nearest free Gate, and the Heart once two are held, each at even odds, taken back at the next session when stormed.
  Fields are filled before gathering (`init_site`, as the world map does: before, only Verdant's Overgrowth ever brought
  anything home, so Tide's saga stopped at step 0). `SKILL=0|1|2` (sloppy, attentive, strong): 4 / 5 / 6 sessions a day;
  sloppy leaves lords, sieges, caravans and vaults alone and wants a 15% edge at the Gates; strong keeps a third Gate
  against storms. `SEEDS=1,2,3` plays every god with each seed in one run; an `AGE` line per Age gives rank, Dominion of
  all four, hours the Heart was held, Gates held on average, the Crown, lords, sieges, Dominion from claims, saga step.
- **Numbers**: a beaten lord rebuilds 12 h (`CITY_RESPAWN`, was 30 min: farmed 7 a day), plunder x0.25 (`LORD_LOOT`; x1 gave
  Sanctum 25 on day 45, x0.45 day 48-51); the Heart's host 14 (`HEART_HOST`, was 20: 1.55 x a Gate, never taken by a
  full march; now 1.1 x); War Orders 2.5% of the leader's Dominion (was 3%), a broken siege 1% (was 2%).
- **Measured** (STEP=20, all five gods; won = most Dominion at the end): attentive (SKILL=1) 10 of 25 Ages at 2.5%
  (seeds 2-5; seed 3 won 5/5, seeds 2, 4, 5 lost, by 2.6k-52k, several within 5k) plus seed 1 won 5/5 at 2%: about 15
  of 30. Results go by seed (the storms and sieges), not by god: every god won and lost. Sloppy (SKILL=0, seeds 1-2, 2%):
  0 of 10, second with 46-60k against 150-165k. Strong (SKILL=2, seeds 1-2, 2%): 10 of 10, 110-158k against 55-106k
  (Verdant seed 2 by 4k). Attentive: Ascendant day 34-35, Sanctum 25 day 52-56; 220-250 lords, 25-28 sieges broken,
  Heart held 19-96 h of 288, 1.3-1.7 Gates on average; every god's saga reaches step 8 except Umbra (7).
- **The first hour**: a third builder while the realm is younger than an hour of game time (`NOVICE_SECS`, first Age only;
  the HUD's "Builders n/3" shows it, no new text). `FIRST_HOUR=1 CITY=1 WAIT=120`: no stretch over 2 minutes in the first
  21 minutes for any god (the 2-3.5 minute waits with both builders busy are gone); Verdant's hour ends with 2:20 (was
  12 min). Still 2-8 minute stretches between minutes 22 and 60 (longest Tide 7:50 at 40-48, Aurum 7:00 at 47-54) with
  three builders and the research busy for 5-18 minutes: there is then only a march to send (without `CITY` the
  simulation always had one).
- **Left**: the Saga's sieges and storms are the only luck in the simulation, so an Age's result depends mostly on the
  seed; the bot judges battles by `Game.strength`, not the battlefield. Umbra's saga stops at step 7 (defend 3: only a
  few city attacks come after step 6). Six sessions a day race the economy (Ascendant day 30, Sanctum 25 day 44).

## The Saga's words (18 Dec 2026, writer)
Text, data and three small rules; no new art or sound. Words in `scripts/game/saga_text.gd` (`SagaText`), the rules that use them in `saga.gd`.
- **The five god sagas rewritten** with a turn in the middle, each its god's sin: Kharzul made the knife (step 5-6, Ashmaw ate the forge-city), Merrowen drowned her own court (step 5), Sylvara hid the knife in her roots (step 5-6), Nocthis told the others where to cut (step 5-6), Solenne finds her own one-Age law and keeps it (step 5-6). Counts and goals unchanged. Each saga's end letter now opens with the god's own words (`CHAINS[..]["end"]`).
- **The rival alliances have a leader, a motto and a voice** (`RIVAL_VOICE`): Marshal Varga Ironvow of the Iron Covenant (terse orders), Lady Ondine Moonmere of the Drowned Moon (courtly), Grell Thornhand of the Thornbound (a trader's patter). Their words close the day-40 council, the Moon's declaration, every siege and truce letter and every rival caravan. **Rules that lean on it:** the Covenant weighs 4 instead of 3 when an alliance at war picks a siege or storm; on a truce day the Moon offers when it is at war; half the rival caravans are the Thornbound's. Measured (`pacing_sim` STEP=20, all five gods): Ascendant day 34-35, Sanctum 25 day 54-55, 23 sieges, 3 truces, Dominion 78-84k v 149-150k (was 80k v 146-152k).
- **Letters that change.** The war council of days 40-55 has three versions, one per Age in turn (Age 1 reads the old text, Ages 2 and 3 `WAR_ALT`); 4 Hollow wave letters, 3 caravan-rescue letters, 4 ruin descriptions (by ruin), a wandering-Behemoth letter of its own for each of the five; a line of scene before each of the 15 Age events. Day 54's council no longer says every alliance marches on the Heart (one does, and only if you hold it).
- **Champions**: a line on each of the 25 cards about who they are (`BIO`), and a letter when the oath is sworn and when it is kept (`OATH_LETTERS`, in their voice, the count from `Saga.OATHS`). Sworn letters go out one a minute from day 2, once per champion for good (`saga.oaths_told`, carried into the next Age; old saves get theirs one by one).
- **Codex: 17 new pages, two new groups** ("The Ages", "The alliances"): each Age's history (opens while you play it), the Godwell Crown (at the Crown), the three alliances (their first letter), the Hollow surge, why Behemoths walk, the deep vaults (first wave, wanderer, vault), and each Behemoth's secret (beating that one on the road): Ashmaw ate Anvilhold, the Drowned Choir is Merrowen's court, Rotroot grew from the knife, the Bone Bell tolls Nocthis's secrets, the Gilded Tyrant reads Solenne's laws.
- **Ages after the fifth**: the code has five Ages and cycles them (`Season.age_for`); from the sixth on the island letter says the Age comes round again ("Age %d of the Keepers") and, for Plenty, that the island is whole again.
- **Checked**: `text_probe` (124 new checks: each oath letter names its oath kind and count, every page, Behemoth, Age and council day has its text), `saga_text_probe.gd` (new: two Ages of war by the Saga clock; day 41 reads differently, 6 truce letters of which 4 from the Moon, oath letters once and not again next Age), `saga_shots`, `age_probe`, `save_probe`, `oldsave_probe`, `lang_probe`, `check_scripts`; `lang_shots` in de and pl: 6 cut texts, all the march timer box at the top left ("Angriff auf Bau der Hohlen St. 2"), none of these texts. 236 new texts in all six languages, machine-made.

## Languages (17 Dec 2026, localization)
English plus German, French, Spanish, Italian and Portuguese (Brazil): the GDD's launch list ("German, French, Spanish, Italian, Portuguese and Polish") without Polish. **All of it is machine-made; no native speaker has read it.** Voices stay English, their lines are subtitles.
- **How it works.** English text is the key. `lang/<code>.po` holds the translations (`lang/godseed.pot` is the empty template for a translator's tool), read by `Lang` (`scripts/ui/lang.gd`): only the language in use is loaded. It follows the phone; Settings has a Language choice, kept in `GameSettings.language` ("" = automatic). `GODSEED_LANG=de` in front of any probe or game start forces one. When the settings card closes after a change, the scene is loaded again, so texts with numbers follow too.
- **Writing a new text.** A whole text goes to a Label or Button in plain English: the control translates it. With a number or a name in it: `Lang.f("%s reached level %d.", [name, 5])`; names and resource ids given to it are translated too. Plurals stand in the text: `"%d [march|marches]"`. Draw calls and string sums need `Lang.t()`. Never glue parts of a sentence. Texts kept in the save (mail) use `Lang.k()` and are read with `Lang.show()`, so a letter follows the language; letters from older saves stay in English. Raw English may be kept and compared everywhere else: `button.text == "Attack"` works in every language, and `Lang.en(text)` gives the English of a text with numbers (button pictures, the tutorial pointer and the probes use it).
- **After changing texts:** `python3 tools/text/lang.py` brings the files up to date and lists what is missing; `--check` fails on a wrong placeholder, plural, line break or end space; `--todo de` prints what is untranslated, `--merge de file.json` puts translations in. Words the scan can't see are in `tools/text/words.txt`; terms and rules in `lang/glossary.md`.
- **Fit.** `UiKit.fit(label)` keeps a label with a fixed width whole by smaller letters (not in English), `UiKit.shrink(label, room)` does it once. `tests/probes/lang_shots.gd` opens about 108 screens, panels and cards in `GODSEED_LANG` (with `BIG=1` in larger text) and lists every text that is cut or off the screen; `GODSEED_LANG=eo` is a pseudo-language, 40% longer, that shows texts without a translation as UNKNOWN. `tests/probes/lang_probe.gd`: placeholders, plurals, kept letters, letters of both fonts, the saved choice.
- **Fonts.** Cinzel and the engine's body font (Open Sans) have every letter of these five languages and of Polish and Turkish (only the capital ẞ is missing in Cinzel, and nothing uses it). Cyrillic, Greek: the body font has them, Cinzel does not. Arabic, Hebrew, Chinese, Japanese and Korean need a font of their own (2-10 MB each) and right-to-left layout: a later step.
- **Adding a language:** a name in `Lang.NAMES`, the code in `LANGS` in `tools/text/lang.py`, run it, translate. Polish needs three plural forms (`[one|few|many]`); `Lang` and the check know that.

## Polish, the sixth language (18 Dec 2026, localization)
- **Polish (`pl`, "Polski")** has all 1416 texts, **machine-made like the others; no native speaker has read it.** Terms are in the `pl` column of `lang/glossary.md`. It says "ty" to the player and avoids the player's gender (impersonal past: "Zasadzono boga"); the gods keep their own (Kharzul, Nocthis he; Merrowen, Sylvara, Solenne she). Plurals: `"%d [Pieczęć|Pieczęcie|Pieczęci]"` gives 1 Pieczęć, 3 Pieczęcie, 5/12 Pieczęci, 22 Pieczęcie (checked in `lang_probe`).
- **Letters:** Cinzel and the body font have every Polish letter (ą ć ę ł ń ó ś ź ż and capitals): `lang_probe` finds none missing, and the painted titles show them (MAPA ŚWIATA, ŹRÓDŁO). No fallback font was needed.
- **Fit:** `lang_shots` in Polish at 1600x900 finds 0 cut texts, normal and larger text. The champion buttons now take smaller letters when a translation is wider than the room beside the portrait (it was "Pieczęcie: 20"); `lang_shots` measures an expanded button icon at its drawn size (it counted the whole button height before).
- **Phone notification channels** ("Attacks", "City news", seen in Android's app settings) come from string resources in the plugin (`addons/local_notification/android/src/main/res/values*/strings.xml`: en, de, fr, es, it, pt-BR, pl), so they follow the phone's language, not the in-game choice. A channel made earlier is renamed the next time a notification shows. **Unbuilt here** (no Android SDK on this machine): the workflow's `tools/build_android_plugins.sh` builds it; the notification texts themselves already come translated from GDScript.
- New texts since the first round (the lost-Age lines, the pack download line) were already translated in all five languages; `lang.py --check` passes for six.

## Names in sentences (18 Dec 2026, localization)
QA found names put into sentences in the wrong case ("Belagert von Der Eiserne Pakt", "Atak na Brama", "Popielna Paszcza, wędrujący"). English is unchanged; the rest is machine-made like before.
- **How it works** (`scripts/ui/lang.gd`). A translation may ask for a form of a name: `"Belagert von %s:dat"`, `"{site:acc}"` (forms: `nom gen dat acc ins loc art`). The form is an entry with `msgctxt "dat"` for that name in `lang/<code>.po` (kept at the end of the file by `lang.py`). A name without that form stays as it is, with a starting article in small letters ("le Pacte de fer"). A preposition before it and the name's article are joined where the language does: de `von dem` -> `vom`, `zu der` -> `zur`, `bei dem` -> `beim`; fr `de le` -> `du`, `à les` -> `aux`, `de` + vowel -> `d'`; es `de el` -> `del`, `a el` -> `al`; it `di/a/da/in/su` + `il/lo/la/l'/i/gli/le`; pt `de/em/a/por` + `o/a/os/as` (`Lang.JOIN`, `Lang.ARTICLES`). Text made from a pattern ("Hollow lair Lv %d", "%s Lv %d") has forms of the pattern, and a pattern's form may ask its own name for a form (`"%s:acc St. %d"`). `[1$m:wędrujący|f:wędrująca|n:wędrujące]` follows the gender of argument 1 (`msgctxt "gender"`: m, f, n, p; a gender not listed takes the first). `Lang.gender(name)` reads it.
- **Converted**: the march chips and march panel titles (de acc/dat, pl acc/gen, Romance `art`), "Besieged by", "Caravan of", the caravan letter, sieges, truces and the Crown with plural alliances ("Die Dornengebundenen belagern", "Związani Cierniem oblegają", "les Liés d'épines assiègent"), the four Hollow wave letters (de dat/acc, Romance `de/di/em` + article), "%s on %s!", "%s, wandering" (pl and fr by gender). Forms are written for every site a march can reach (fields, lairs, ruins, Passes, shrine, Gate, Heart, Behemoth, the 10 rival lords in pl and Romance), the three alliances and the six regions. "House of the Drowned Moon" now has its article in de, fr, es, it, pt ("Das Haus ...") like the other two alliances. Sentences where a name stands after a colon were left alone.
- **Adding one**: write `%s:form` in the translation, then the form for every name that can come there: `lang.py --merge de file.json` takes `{"@dat The Iron Covenant": "dem Eisernen Pakt"}`. `lang.py --check` refuses an unknown form, a gender other than m/f/n/p, a form of a name the game no longer has, and wrong placeholders in a form. `lang_probe` has 40 checks of it in all seven languages (English unchanged).
- **The scan** (`tools/text/strings.py`) now sees single hyphenated words ("Behemoth-slayer"): the five Deed titles that showed in English everywhere are translated. `lang.gd` itself is no longer scanned. `GODSEED_LANG=eo` (pseudo) in `lang_shots` and now in `saga_shots` lists texts on screen without a translation: 0 besides names.
- **Fit**: march chips take smaller letters (19 down to 13, `CHIP_ROOM`) when a place name in a translation is wider than the chip ("Attaque contre le Repaire des Creux niv. 2").
- French goals (Labours, Orders, Deeds) were half infinitive, half imperative: all imperative now ("Bats", "Fouille", "Brise").

## Interface round on day two (18 Dec 2026, ux)
- **City plaques clear of the HUD**: `CityOverlay.blockers` is the city's `_blockers` list (top bar, status line, the
  buttons on the right, open cards). A plaque under one moves out the shortest way, at most `PUSH` (70) units, else it
  is not drawn. The amber plaque of a building at work is told by the label's `busy` meta (it looked for an arrow).
- **Whole sentences**: march chips (`MARCH_LINE`, by kind and phase: "Attack on {site}" and the time on a second line,
  with the kind's icon), the attack on the city (`RAID_LINE`, one sentence per odds from `Game.raid_odds_level()`, which
  replaces `raid_odds()`; the hold card the same), "Sending %d / %d troops" + "Led by %s", season phases, champion
  passives and stars, "%s to level %d" in the city. Six languages, machine-made.
- **No fallback-font symbols**: `tests/probes/glyph_probe.gd` asks both fonts (Godot's body font and Cinzel) for a
  symbol: neither has the warning sign, the play triangle, the stars, the envelope, the arrows or the tick; both have
  the bullet, middle dot, guillemets and dashes. Now: the raid line has the horn icon (a StyleBoxEmpty margin and a
  picture), mail rows the envelope / relic as button icons, stars are words and numbers, arrows are words, the current
  season phase has "»".
- **Panels at 16:9 with larger text** (`skin_shots` prints `scroll need=.. room=..` for every panel; BIG=1, 1920x1080,
  room 809): Powers 974 -> 805 (no intro line; aspects of stages not reached show their name, the text on hold),
  Season 924 -> 770 (later phases a size smaller; banners you have and the next one), Academy 1033 -> fits (three
  columns, no second intro), full-army attack 1424 -> 1342 (rows closer). Champion and Champions still scroll a little.
- **Hold cards on the map and in battle**: where no control is under the finger, `HoldCard` asks the scene's
  `hold_details(at)` and holds it with a small stand-in control. The world map gives the site (level, left, held by,
  cleared), the battle the unit's live health, damage, defence, range, skill and trait. `HoldCard.held` keeps the
  release of that press from being a tap.

## Toasts, march chips, claims, relief odds (18 Dec 2026, ux, round 3)
- **One place for toasts** (`UiKit.place_toast`, world and city): with nothing open, centred under the god's subtitle,
  the attack line and the guide card (world y 184 or lower; city under the status line), wrapped and no wider than the
  room between the side columns (`SIDE` 340 each), so it never lies on the march list or the navigation. With a panel,
  a card or a modal open: the lane at the foot of the left column over the map, 22 px, a narrow plaque, its foot on the
  minimap's top (city: the screen's foot) and never above the march list's foot (when the column is full it slides over
  the minimap). It is never over a panel's title or first lines. A new toast kills the old one's fade. The label's
  wrap width is set before its size (an old one-line width held the size: a plaque off the left edge).
- **March chips** (`CHIP_W` 322, `CHIP_ROOM` 244, clear of an open panel's frame): a long sentence breaks between words onto another line
  (`_chip_wrap`), 19 px, 17 px when it would need two extra lines; the chip grows as tall as its lines. No more 13 px.
- **Claims**: a Claim button that cannot be claimed yet has the lock, not the tick (`UiKit._dress`: "Claim" disabled);
  "Claimed" keeps the tick, greyed. One rule for every Claim (Rites, War Orders, Labours, Saga, Oaths, Deeds, the event,
  mail).
- **Breaking a siege at your own place**: the walls line is gone (they are yours); `RELIEF_LINE` gives the besiegers'
  strength against the march picked and the odds (thresholds of `raid_odds_level`), or asks for troops. Six languages.
- **Less scrolling, 16:9, larger text**: troop rows have the name and the count on one line and +/- at 28 px;
  champion rows 4 apart and their intro at 23 px; the god's bodies 66 high; the six Rites/Saga
  tabs take smaller letters (21 down to 17) to stay on one line. Numbers: see the report.
- `skin_shots` has `toast_panel`, `toast_free` (world) and `card_toast` (city).

## Interface round 39 (22 Dec 2026, ux)
- **Champions list fits** at 16:9 and 20:9 with larger text, English and German, also at stage 0 with the five gods'
  row (was 930 against 809 room, 1000 at stage 0): the god's bodies come first, then one paragraph (the god, the
  champions, Sigils and Relics, 22 px), champion cells 62 high (`CHAMP_CELL_H`, was 78; 18 px), rows 2 apart, the
  panel's rows 6 apart (`_clear_panel` puts 10 back), the second-champion and Train buttons 62. The lead's line
  ("Kael Ashbrand - Legendary, ...") is gone: the lead is the gold name, its details on its hold card and in Train
  champion. At stage 0 the header is 76 high and, when the paragraph would take a fourth line, the "Tap yours..." hint
  is left out.
- **Full-army attack**: a whole army (18-21 kinds) cannot fit (1297 against 809), so the list still scrolls, but
  Attack, the god's toggle, the three marches, Save and Clear are on top and on screen without scrolling (checked).
- **The walls line** (and at your own place the relief line, `RELIEF_LINE`) is a label of its own under the Attack
  row, the panel's whole width, 23 px: 1-2 lines (was 4-5 in the narrow column beside the button). It keeps the
  walls' hold card.
- **Toasts off panel headers**: `_place_toast` is split from `_show_toast` (world and city). `_process` re-places a
  toast still showing when a panel, card or modal opened or closed under it (`_toast_lane`), so a "New Codex page"
  toast fired as a site opens goes to the lane at the foot of the left column.
- **Mail rows** all in the buttons' Cinzel (one `UiKit.display_font(700)` per list, ellipsis when long); a title over
  24 letters took the body sans before (`UiKit._body_font_if_long`).
- **Big numbers grouped**: `Lang.group(n)`: from 10,000 up (four figures stay as they are, like the top bar's "8450"),
  "220,000" in English, "220.000" in de, es, it, pt_BR, "220 000" with a no-break space in fr and pl (both fonts have
  it). `Lang.f`/`k` use it for every `%d` and every whole number in `%s` or `{name}`, so vows, tiding costs, Dominion,
  Faith earned and the rest need no change; `Lang.en` gives the English grouping. The top bar keeps `UiKit.short`.
- **Probe** `tests/probes/ux39_shots.gd` (xvfb; BIG=1, GODSEED_LANG, any window): Champions list fits (and at stage
  0), the full-army panel's main buttons in view, the relief line at most 2 lines, a Codex toast off the header of a
  panel opened just after it, one font for every Mail row, a vow at "123,456 of 220,000" in the language's grouping,
  the no-break space in both fonts. Sheet: `docs/godot_shots/ux_r39_sheet.jpg`.

## Phone performance (13 Dec 2026)
- **Textures** import VRAM-compressed (project `importer_defaults`); Godot's headless import otherwise left the GLB-extracted textures lossless (uncompressed in memory). UI icons and portraits keep lossless via their committed `.import` files. Weapons are 512 px, world models 1024 px.
- **LODs**: Godot's own LODs barely reduce the Tripo meshes (UV seams everywhere), so world models and trees have hand-made far LODs (`tools/blender/make_far_lod.py` -> `SM_*_far.glb`, no images; `MapProps._add_far_lod` puts the near material on them, switch at 95 m). Trees: near / far MultiMesh per 48 m chunk, none beyond 250 m. City houses hide beyond 190 m.
- **Shadows**: world map one orthogonal pass (140 m), battle two splits (60 m).
- **Measured** (`tests/probes/perf_probe.gd`, per frame): world zoomed out 465 draws / 0.74M triangles, at the city 677 / 0.29M, Godwell 491 / 0.72M, battle ~460 / 0.35M; texture memory world 104 MB, battle 145 MB (all textures capped at 1024 px by the import defaults). APK 371 MB (462 MB on 14 Dec 2026 after the graphics pass and art direction: city maps at 1024 px, tile normal maps, wall / tower / gatehouse / villager models).
- **Android build**: `export_presets.cfg` (arm64, debug-signed, unused character and Hollow SM files excluded) and `.github/workflows/android-apk.yml`, which imports (`tools/import.sh`), exports and publishes the APK on the repo's `test-apk` release on every push to the branch. It no longer also uploads a build artifact: those filled the account's artifact quota and failed every build from 13 Dec evening to 14 Dec morning.

## Art pass: the world map as one picture (17 Dec 2026)
- **`tests/probes/art_audit.gd`**: the game without its HUD, as a stranger sees it. `SET=world|battle|city|fx`, `ONLY=w_grass,w_pass` (name prefixes), `QUALITY=low`. Look at its pictures before and after any change to shaders, light or placement.
- **Terrain** (`WorldGen.build_chunks`, was `build_mesh`): a grid of ~96 m meshes instead of one, so only the ground in view is drawn; squares of deep sea floor are left out. `_pads()` paints worn ground round every site (earth round cities, fields and Passes, flagstones round shrines and ruins, dead ground round Hollow lairs). None of this is in the terrain cache, so `VERSION` did not move.
- **`terrain.gdshader`**: roads take their detail from T_Soil (the road slice has wheel ruts that all run north-south: they striped every other road); one noise eats into the edges of roads, pads and beaches; zoomed out, each layer blends to a 4.3x larger repeat; meadows get sun-bleached stretches; the Godwell's glow follows the rock's pattern. `high_quality = false` (Low) drops the normal maps and the fine edge noise.
- **`water.gdshader`**: reads the terrain heights as a texture (`WorldGen.height_texture`, half floats): turquoise shallows, deep blue outside, foam at the shore, opaque far out (the sea floor's square edge showed). The marsh pools use it with their own `level` (`MARSH_POOL_Y`, drawing only: walking still uses `MARSH_Y`).
- **`MapProps.dressing`**: tufts, reeds, flowers and rocks as MultiMeshes per chunk, drawn within 115 m (`tuft.gdshader`: plain blades, no texture, no alpha). Low keeps only the rocks. The battlefield uses it too, instead of 70 separate rock meshes. Trees now stand in woods with clearings; far meshes from 72 m.
- **Missing models fixed**: the near and far meshes had 6-8 m visibility margins, a band where a hidden mesh stays hidden; a camera jump to about 95 m showed neither, and whole Passes and lairs were gone. The margins are removed.
- **Hollow crystals** (`MapProps._crystals`, `crystal.gdshader`): one mesh of six leaning, cut prisms instead of cones.
- **Battle air**: each biome has its own fog colour at 0.0028 (a grey 0.006 washed every field out).
- **Effects**: a god's circle on the map is painted, not added (added light vanished on sunlit grass), opens fast, stands, then fades, and is just wider than a lair; Umbra has her own (`circle_umbra.png`, `cut_ui.py umbra`). Fire Burst starts on a ring, not as one yellow ball. Banners carry a lozenge (the bar read as "no entry").
- **Measured**: `perf_probe.gd` with the HUD, before -> after: world whole 763 -> 787 draws, home 1,444 -> 1,387, Godwell 1,188 -> 1,208, battle 657 -> 615, city 587 -> 574; triangles whole 0.76 -> 0.72M, home 0.31 -> 0.30M, Godwell 0.74 -> 0.73M, battle 0.41 -> 0.46M. Without the HUD (`art_audit`), whole 268 -> 188 draws, far views 10-15% fewer, middle views level. The "Phone performance" figures (465 / 677 / 491 / 460) are from before the painted skin: the world map was already well over them at the start of this pass.

## Download size (17 Dec 2026)
APK 546 MB -> about 176 MB (worked out from a full `--export-pack` plus the engine library; the GitHub build gives the real number). The GDD's 150 is not reached.

| Download, MB | Before | After | How |
|---|---|---|---|
| Textures | 353 | 79 | size by use, ASTC 8x8 for the phone, unused files out, UI as WebP 0.9 |
| Models and animations | 90 | 50 | animation keys thinned, numbers rounded, clips nothing plays removed |
| Sound | 21.5 | 18.6 | 5 domain themes and 17 effects were stored at 192 kHz, now 44.1 kHz |
| Engine library | 72 | 22 | packed in the APK (`compress_native_libraries`) |

- **`tools/slim_import.gd`** (run by `SLIM=1 tools/import.sh`, which the workflow does; not needed on a computer). It rewrites Godot's import output in `.godot/imported`, never the art, and fixes the `.md5` files so Godot keeps the result. Why not import settings: the settings of GLB textures cannot be committed (see `tools/import.sh`), and the importer has no ASTC 8x8. `SIZES` is the table to change: path, colour, normal, ORM and glow size. A new model kind falls under the last line (512 px). `-- check` lists what is not slimmed.
- **Textures**: only the phone's file (etc2) changes; the editor and the probes keep the PC one. City buildings, world sites, gods, horses, siege engines and bosses keep 1024 px colour maps; foot troops and champions get 512 (a unit is about 190 pixels per metre at the closest battle zoom). ASTC 8x8 also halves the phone's texture memory against ETC2. `SLIM_FORMAT=etc2` goes back to ETC2 at the same sizes (roughly 65 MB more).
- **Animations**: 74 rigs compared with the originals: at most 0.5 degrees off (fingers 1.5). `slash` and `shoot` keep keys only around the window `RiggedUnit` cuts out; if those windows move, change `WINDOWS`. `run` is dropped (nothing plays it).
- **Measuring**: `tools/apk_report.py <apk or exported .zip> [--top 30]`; the workflow prints it and warns above 150 MB. `tests/probes/size_shots.gd` shoots units, city and world at the closest zooms (sheet `docs/godot_shots/apk_size_sheet.jpg`, before left, after right).
- **Not checked**: a phone. The software renderer here has no ASTC and unpacks it, so the pictures are right but the phone's own ASTC path was only read in Godot's source.
- **To get under 150**: built, see "Download split" below.

## Download split (18 Dec 2026)
The APK (182 MB on the test-apk release, 17 Dec) is cut in two: the app (about 109 MB expected) and one extra pack,
`godseed_more.zip` (67.3 MB measured: the "Android pack" preset exported here after `SLIM=1 tools/import.sh`),
fetched by the game after the first start. The app's number is worked out from the 17 Dec APK
(`python3 tools/packs.py --estimate <apk>`, which gives 72.6 MB for the pack before the audio savings); the first
GitHub build gives the real one (the workflow prints `SIZES:` in its log and summary).
- `tools/slim_import.gd` now slims the pack's files too (they leave preset.0 but still ship); before that fix the
  pack came out at 321 MB.
- **Cheap savings first**: the 360 god lines 96 -> 48 kbps mono (7.7 -> 4.8 MB), the five domain themes 160 -> 112
  kbps (5.7 -> 4.1 MB); `tools/audio/levels.py` re-run: 21 of 271 gains moved more than 0.2 dB (peak-limited voices,
  the re-encode moved their peaks), the largest `verdant_stage1` 1.1 dB. Nothing else unplayed or doubled was found
  (238 json reports: 0.06 MB).
- **The one list**: `tools/packs.py` (`MORE`, `KEEP`): champions but Kael and the five who join in the tutorial (Dorran, Nerys, Fenn,
  Vesper, Tavian), troops tier 3-5 and the elites, every
  god's second Awakened body and the Aspect parts, the Behemoths, Grand buildings, the domain themes, the god lines
  but `god_*`, `*_greet_soft`, `*_stage1`. Run it after adding art there (the workflow does): it writes the APK's
  exclude list and the "Android pack" preset (selected resources; Godot adds their dependencies). The same globs
  are in `scripts/game/packs.gd`; `python3 tools/packs.py --check` compares them.
- **In the game** (`Packs`, `scripts/game/packs.gd`): the title screen calls `Packs.start`: a pack on the phone
  whose sha256 matches `res://pack_version.txt` (written by the workflow) is loaded at once
  (`ProjectSettings.load_resource_pack`, never replacing the app's own files); otherwise it is fetched in the
  background (HTTPRequest to `user://godseed_more.zip.part`, checked by sha256, then kept). The title shows
  "Fetching the rest of the world: 42%"; offline it says so, tries again every 30 s and on a tap. The fetch
  goes on across scenes; nothing waits for it. No `pack_version.txt` (the editor, probes, old APKs): nothing fetched.
- **Address**: `Packs.URL` (the test-apk release asset). Change it there to move the host. Each build's zip
  differs, so an APK update fetches the pack again.
- **Stand-ins** until it lands (`UnitDefs.look` / `stand_in`, used by `make`, the statues and the lair bosses): a
  troop looks like the best of its class below it (T3-T5 and elites down to T2), a champion like Kael (archers:
  Bowmen, 10% larger), a god's second body like the first (the Kilnwalker as the Flameborn also brings the Fire
  Burst button until then), a Behemoth like the Pass Guardian. Stats, names and portraits stay their own; Grand
  buildings show the plain model; parts, themes and lines are skipped (Sfx drops its cache when the pack loads).
  Units on the field keep their stand-in; the next ones built are real. Use `Packs.has(path)` (not
  `ResourceLoader.exists`) for anything the pack may hold.
- **Google Play** gets everything in one bundle instead (install-time asset pack, "Round 53"); the split is for the test APK.
- **Checked**: `tests/probes/pack_probe.gd` (every unit, Grand building, part, theme, line with the pack missing,
  the pack loaded mid-battle; `FETCH=1`: a dead address, then a real fetch from a local server).
  `GODSEED_NO_PACK=1` makes the pack's files count as missing in the project; `tools/pack_test.sh` exports the
  real two halves as PC packs, and the probes run from the app pack alone (`--main-pack`).
  Shots: `docs/godot_shots/pack_battle.jpg` (stand-ins above, the pack loaded below), `pack_title.jpg`.
- **Not checked**: a phone, the real GitHub download (redirects to its file host), the Android ASTC pack itself.

## Export check (22 Dec 2026, round 43)
Rounds 34-42 had never been exported (GitHub builds nothing since 18 Dec, account billing). Done by hand on a fresh
clone: `SLIM=1` import, `tools/packs.py`, both Android presets with Godot's own templates.
- **The export works.** Import 8 min with no errors, slimming 541.7 -> 179.7 MB (1,124 files, the same as in the last
  GitHub build), 35 min on one core. Every `.import` in the APK and the pack points at a file that is there.
- **Sizes against the last release (425edc9: APK 108.8 MB, pack 67.5 MB)**: the app's own files grew by 81 files and
  1.4 MB packed (sounds 0.6, texts in six languages 0.4, scripts), so the Gradle APK should be about 110 MB; the pack
  is the same (67.5 MB). The plain (not Gradle) APK made here is 132.5 MB because it stores the art unpacked.
- **The extra pack could not reach a phone**: the repository is private, and its release files answer 404 to anyone not
  signed in, so the split build would show stand-ins for good (every new champion as Kael, no T3-T5 troops, no Grand
  buildings) and "The rest of the world waits for a connection". The workflow now looks at that: while the
  repository is private it builds one APK with everything (`tools/packs.py --whole`, about 177 MB) and no
  `pack_version.txt`, so nothing is fetched. Once it is public it splits again and then fetches the pack without
  signing in, to prove a phone can. **To get back under 150 MB**: a public repository, or the pack on a public host
  (`Packs.URL`) and `SPLIT` set to true.
- **Workflow**: pinned to `ubuntu-26.04` (what `ubuntu-latest` was in the last good build), actions moved to their Node 24
  versions (checkout, setup-java, cache v5, gh-release v3; GitHub is dropping Node 20), and it stops if
  `packs.py` and `packs.gd` disagree. A build takes 30 minutes, 24 of them the import; every push to the branch that touches code costs that.
- **`tests/probes/load_probe.gd`**: how long title, world, city and battle take to open and the memory after each, from
  the project or from an exported pack.
  Two runs each on this machine (software renderer, two frames of about 1.3 s included), code of the last APK -> now,
  first visit: world 5.8-6.7 -> 5.2-8.8 s, city 4.3-4.4 -> 4.3-4.4 s, battle 3.1-3.5 -> 3.9-4.3 s. Memory of
  the process after all four twice: 992-1,005 -> 1,016-1,048 MB; video memory the same (world 207, city 215, battle
  246 MB). The scripts take about 0.2-0.3 s longer to load at the start (Saga, tidings, missions).
- **Played from the exported packs** (`tools/pack_test.sh`, the app pack alone in an empty folder): title, world, city
  and battle with pictures, 20 minutes of `monkey_probe` (109 visits, bad 0), `pack_probe` (46 stand-ins, none after
  the pack loads mid-battle in 22 ms) and its `FETCH=1` (dead address, then a real fetch from a local server).
- **Not checked**: the Gradle build with the notification plugin (Google's and Maven's servers are not reachable from
  the build machine; neither its scripts nor the plugin changed since the last good build), and a phone.

## Interface draw calls (17 Dec 2026, technical artist)
Godot 4.3's canvas renderer makes one draw call of every rectangle a control draws: each letter, each letter's outline,
each piece of a plate, each map dot. A nav button cost about 30 calls, the world map at home about 1,000 of its 1,190.
(4.4 batches canvas drawing itself. **Since Round 53, on 4.7.2, Labels and Buttons draw themselves again**; of what follows only
`FastText.line`, `QuadBatch` and "redrawn only on change" are left, and `text_hunt.gd` and `hud_draws.gd COMPARE` are gone.)
- **`FastText`** (`scripts/ui/fast_text.gd`): `GameSettings` hooks every Label and Button as it enters the tree. When
  the control has drawn itself, its `draw` signal clears that and draws the same picture again with one mesh per glyph
  page for the outline and one for the letters, using Godot's own glyph pages, positions and pixel snapping (the layout
  follows label.cpp, button.cpp and text_paragraph.cpp of 4.3-stable). It runs only when the control redraws (new text,
  size, state, language, window scale). Typed-out text, tabs, shadows, LabelSettings, right-to-left and missing glyphs
  keep Godot's drawing; OptionButton and CheckButton too. `GODSEED_PLAIN_TEXT=1` turns it off for comparisons.
- **`QuadBatch`** (`scripts/ui/quad_batch.gd`): textured quads gathered into one triangle list per texture, with
  `claim` starting a new layer where things overlap. Used by `PlateBox.plate` (3 pieces -> 1), the map and city
  plaques (`UiSkin.plaque` now takes a batch; text from `FastText.line`, shaped once and kept), march medals, the
  minimap's dots and view frame, and the health bars (trough and fill share one texture made by `QuadBatch.stack`, so a
  whole battle's bars are one call and later bars still cover earlier ones).
- **Redrawn only on change**: `WorldOverlay` and `CityOverlay` redraw when the camera moves, while marches walk, and
  ten times a second for timers; the minimap when the camera moves and five times a second.
- **Checked** with `tests/probes/hud_draws.gd`: draws per HUD part; `COMPARE=1` shoots 11 world screens (HUD, city,
  Pass, heroes, powers, season, rites, mail, event, menu, settings) with Godot's text and with FastText and counts
  differing pixels; `SWITCH=1` turns on Larger text, resizes the window and changes the language with a panel open.
  All 11 screens at 1920x1080, 2400x1080 in German and 1600x900 (window scaled, no pixel snap): 0 differing pixels;
  Larger text on and off and German with a panel open: 0. The plaques, medals, dots and bars (always the new code) were
  compared with pictures of the code before (world, battle, city): the same; small plaque letters may sit a quarter
  pixel apart (their line is shaped once at a whole pixel).
- **Measured** (`perf_probe.gd`, 1600x900, before -> after): world whole 787 -> 320 draws, home 1,479 -> 258, Godwell
  1,306 -> 334, battle 633 / 606 -> 267 / 276, city 576 / 290 -> 190 / 151. Video memory the same (199 MB world).
  At home (1920x1080, `hud_draws.gd`): the world itself 177; top bar 143 -> 21, navigation 210 -> 40, plaques 144 -> 3,
  minimap 34 -> 3, story line 481 -> 13. Open panels: 400-2,200 -> 80-250.
- **Cost**: the redraw of a control runs in GDScript (shaping it a second time); glyph pictures and plaque lines are
  kept. Not measured on a phone.

## Using a unit
```gdscript
var u: Unit = preload("res://scenes/units/Militia.tscn").instantiate()
add_child(u)
u.play("Walk")                  # states: u.states()
u.position += -u.global_basis.z * u.move_speed * delta   # all clips are in place; move the node at move_speed
u.state_finished.connect(func(s): if s == "Attack": u.play("Idle"))
```
- **Facing:** every unit faces −Z (Godot forward).
- **Looping clips:** Idle, Walk, Move and CombatIdle. The other clips play once and then emit `state_finished`.
- **Cross-fade:** 0.15 s by default (`blend_time`).

## Clips and ground speeds
| Unit | States | Walk / Move speed |
|---|---|---|
| Militia | Idle, Walk, Run, Attack, Death | 0.94 m/s, run 4.18 |
| Slinger | Idle, Walk, Run, Attack (throws a stone), Death | 1.13 m/s, run 2.70 |
| Outrider | Idle, Move (trot), Attack, Death | 1.75 m/s |
| Ram | Idle, Move, Attack, Death (falls apart) | 1.2 m/s |
| Ember Sapling | Idle, Walk, Run, Attack, Cast, Death | 0.75 m/s, run 3.00 |
| Ember Seed | Idle, Hit, Death | static (sits on its altar) |
| Flameborn | Idle, Walk, Run, Draw, CombatIdle, Attack, Sheathe, Cast, Death | 0.93 m/s, run 3.73 |

Flameborn flow: Idle/Walk (sword on back) → Draw → CombatIdle ↔ Attack → Sheathe → Idle. Death can play from any state.

## World map
Laid out as the design document's world (Design tab, "World map"), at prototype scale. The look comes from the
reference `docs/reference/world_map_ref_v1.png`.

**Rings, from the rim in:**

| Ring | Radius | What is there |
|---|---|---|
| Outer Wilds | 108–172 m | your city and 7 rival lords, 22 nodes Lv 1–3, 11 Hollow lairs Lv 1–4 |
| Heartlands | 58–108 m | 3 rival lords, 14 nodes Lv 3–5 (Ore appears here), 7 lairs Lv 5–8, 4 ruins |
| Shrine ring | 26–58 m | the 6 shrines, 6 nodes Lv 5–6, 3 lairs Lv 9–12 |
| The Godwell | 0–26 m | the Heart on its plateau and the 6 Gates, in a basin of basalt and lava |

- **Walls and Passes:** mountain walls separate the outer three rings. Each wall has 6 Passes, held by Hollow Guardians: Lv 6 on the outer wall, Lv 10 on the inner. Marches cannot cross a wall until you capture one of its Passes. Capturing it opens the way for your marches from then on.
- **Sectors:** six, each with its own land: grass in the south and south-east, marsh in the south-west, snow peaks in the north-west, golden steppe in the north, forest in the north-east.
- **Resources:** Grain, Timber, Stone, Ore (from the Heartlands inward) and Faith. Faith comes from shrines (+6 every 10 s each) and from Hollow loot, never from gathering.
- **Not built yet:**
  - the Gates and the Heart open in Ascension (days 43–54) and need the season clock and alliances;
  - ruins need champions.
- **Scale:** the real world is a 256-tile hex map for about 1,000 players and needs the server. This prototype keeps its structure at about 1/50 of the size, with 6 shrines rather than 36.
- **Generation:** everything is generated from fixed seeds, so the same world and the same site ids come back every run. The terrain and walk grid are saved on the device (`user://world_terrain.bin`) after the first launch. Bump `WorldGen.VERSION` whenever the terrain code changes.
- **Ground painting (12 Dec 2026):** `WorldGen.LAYERS` = grass, forest, marsh, steppe, snow, sand, rock, basalt, road, paving. `_weights()` paints them with the same rules the old flat colours used (sectors, beach, Godwell basalt, rock on steep/high ground, snow caps, Heart paving, roads) and `build_mesh()` stores them in CUSTOM0/CUSTOM1/COLOR. Textures: ElevenLabs images made seamless (sources in docs/reference/terrain). To change a layer, replace its 512 px slice in the strip and reimport.
- **World models (12 Dec 2026):** every site uses its Tripo model. City = SM_CityWalls (sunk 0.35 m) + great hall at the back + 12 cottages/townhouses facing the square (street from the gate kept clear) + team banners + the Seed. Heart = SM_Sanctum ×1.4 with the Seed on its dais (y 3.32) and four solid stair flights to the roads. Fields: grain farm, lumber camp, stone quarry, ore mine, ember crystals ×1.8 (`FIELD_MODELS`: dir, model, scale, sink). Pass = SM_PassFortress with the "hollow" crystals in front (z 6.4). Shrine flame at y 2.65 in the bowl. Lairs: SM_HollowLair, a random turn, extra cyan shards above level 2. Not used yet: SM_AllianceFortress, SM_StoneBridge. The 13 big models' embedded textures are cut to 1024 px for phones (2048 sources stay in each `textures/`). Trees: SM_TreePine (500 tris) and SM_TreeOak (1400 tris), 512 px maps, drawn by `MapProps.forest` as MultiMeshes in 48 m chunks (culled off screen) with `shaders/tree.gdshader` (biome tint, snow on the tops in the snow sector, a little wind sway). Pines in forest/snow/marsh, mostly oaks on open grass. Shrines moved to r 42 at 18° + 60k so the Inner Pass rock wings don't overlap them (WorldGen.VERSION 3). Sheets: docs/godot_shots/world_models_sheet.jpg, world_models_closeups.jpg.

| Phone | Does |
|---|---|
| tap your city | army at home, training |
| tap a node | pick gatherers, Gather |
| tap a Hollow lair, a Pass or a shrine | its guardians and reward; pick troops, Flameborn leads (toggle), Attack |
| tap a march (or its row on the left) | what it is doing; Recall, Follow |
| drag / pinch | pan / zoom (labels thin out when zoomed far out) |
| My city / Godwell / Whole map | jump the camera |

- **Battles:** the guardians are still the human troop models in red, since there are no Hollow models yet. The lair, Pass fortress or shrine stands behind them.
- **Stand-in art:** the buildings are built from simple shapes in `MapProps`. Each builder returns one node, so Saba's models can replace them one at a time.

## Battle sandbox
Ember host (blue rings, south) against a rival warband (red rings, north). Each side guards an Ember Seed on its
altar. Destroy the enemy Seed or all enemy troops to win; lose your Seed or your whole army and it is a defeat.
The warband holds its ground (it engages anything that comes within aggro range) and marches on you after 35 s.

| Phone | Mouse / keys | Does |
|---|---|---|
| tap your unit | left click | select it; tap it again = every unit of that type |
| tap ground | left or right click | move the selection there, in formation (melee and big units in front, slingers behind) |
| tap an enemy | left or right click | the selection attacks it |
| one-finger drag | left drag | pan |
| pinch | wheel | zoom |
| Select all / Clear buttons | A / Esc | selection; Shift+click adds or removes one unit |
| Fire Burst button | F | Flameborn's ability: 70 damage to every enemy within 4.5 m, 12 s cooldown |
| Restart / Showcase buttons | R / Tab | |

### Unit behaviour (`Unit`, after `setup_battle(team)`)
- **Orders:** `order_move(point)`, `order_attack(unit)`, `stop()`. A moving unit ignores enemies until it arrives;
  an idle unit engages the nearest enemy within `aggro_range` and fights back when hit.
- **Attacks:** the blow lands at `hit_time`, the frame of the strike in the Attack clip; the unit is locked for the
  whole clip. Slingers release a real stone at the clip's own release frame (1.17 s).
- **Units turn before they strike.** A melee unit stuck behind allies switches to a closer enemy.
- **Death:** the Death clip plays, the body lies for ~4 s, then sinks away. Structures stay where they fell.
- **Flameborn:** walks with the sword on his back, Draws before his first blow, keeps the sword out for short
  steps after a target, Sheathes after 4 calm seconds. A Fire Burst asked for mid-swing is thrown as soon as he
  has sheathed.
- **Ram:** `siege_only`. It only goes for structures by itself (×8 damage against them), but it obeys an
  attack order on troops.

Stats live in each unit scene (`scenes/units/*.tscn`, Inspector → Gameplay):

| Unit | HP | Damage | Reach (edge to edge) | Cooldown | Hit at |
|---|---|---|---|---|---|
| Militia | 120 | 14 | 1.3 m | 2.0 s | 0.70 s |
| Slinger | 70 | 11 | 9 m (stone) | 2.6 s | 1.17 s |
| Outrider | 200 | 26 | 1.8 m | 2.2 s | 0.60 s |
| Ram | 320 | 10 (×8 on structures) | 0.4 m | 2.4 s | 0.63 s |
| Ember Sapling | 170 | 18 | 1.4 m | 2.2 s | 0.70 s |
| Flameborn | 650 | 48 | 1.6 m | 2.0 s | 0.80 s |
| Ember Seed | 900 | none (structure) | | | |

These numbers are first-pass placeholders for feel, not balance.

## Showcase controls
- **← / →:** select a unit.
- **↑ / ↓:** step through that unit's states.
- **1–8:** play state N on every unit.
- **Space:** replay the selected unit's current state.
- **W:** walk test. Every unit walks or moves forward at its authored speed, which is the in-game foot-sliding check.
- **R:** reset positions.
- **Mouse wheel:** zoom.
- **Tab / Battle button:** back to the battle sandbox.

## Verification (10 Dec 2026)
Claude checked the project with the official Godot 4.3 Linux build (SHA-512 matches the release):
- **Headless import:** clean, apart from one harmless LOD-generation warning.
- **`tests/probes/battle_probe.gd`:** plays the battle headless with injected touch events.
  - Tap select, second-tap select by type, drag pan, formation move and attack orders all work.
  - Charging the enemy Seed through their army ends in a Defeat at 46 s.
  - Holding the line and using Fire Burst ends in a Victory at 80 s.
  - No script errors and no units stuck walking in place.
- **`tests/probes/shots.gd`:** screenshots of the battle and FX close-ups, rendered with the Forward Mobile renderer on Mesa lavapipe (software Vulkan).
- **Fixes this found:**
  - The FX_FireCrown socket is dropped by the glTF importer, so the crown was at the unit root. It is now rebuilt on the head bone.
  - The Ember Seed sat inside its altar (`model_offset`).
  - Washed-out particle colours (`vertex_color_is_srgb`).
  - Units walked in place behind allies (local steering).
- **`tests/probes/world_probe.gd`:** the world map loop.
  - Every site is reachable.
  - Tapping the city opens training.
  - A gather march brings its load home.
  - An attack march with Flameborn opens the camp battle, wins, returns and brings the loot home.
  - Capturing the nearest Outer Pass opens the Heartlands but not the Shrine ring.
  - An Inner Pass then opens the shrines, and a captured shrine pays Faith.
- **`tests/probes/world_shots.gd`:** world map screenshots.
- **Not checked:** a real phone (touch feel, frame rate). Software rendering says nothing about phone performance.

## The mix (17 Dec 2026, sound designer)

Nobody listened to any of this: levels, seams and voice counts are measured, words are checked by transcription.

- **Levels**: files keep their own loudness; `SoundLevels.GAIN` (generated, do not edit) brings each to the level of its kind. Targets: music -17 LUFS, voices -16 (whispers -19), beds -26, effects by their loudest 400 ms from -24 (panels) over -20.5 (blows) to -15 (alarm, powers, victory). The settings' base levels come on top (music -8 dB, the rest -2 dB). **After adding or changing a sound run `python3 tools/audio/levels.py`**, then `tools/import.sh`.
- **Tools** (`tools/audio/`, need numpy, scipy, soundfile, pyloudnorm, ffmpeg): `measure.py` (table of every file, or `--wav <recording>`), `levels.py`, `process_new.py <folder>` (raw takes -> game files: silence cut, spikes held, beds re-cut to about 25 s from their own pieces), `loop_music.py` (finds two alike places and closes the loop), `source/elevenlabs.json` (generation ids and prompts).
- **Loops**: the five themes and the battle music had a fade at both ends, so the music died for up to 10 s every loop. They now loop inside the body of the piece (themes 57-75 s, battle 135 s).
- **Buses** (made by `Sfx` at start): Music, Ambient, Battle (3D), Ui, Voice -> Master with a limiter at -1 dB. The sliders move the buses, so they reach everything at once; give any new `AudioStreamPlayer` one of these buses, or better use `SfxBus`.
- **Limits** (`Sfx.LIMITS`, `FAMILY`): at most 16 sounds in 3D, 11 of them common blows; per family a number of copies and a gap (swings 3 / 70 ms, impacts 3 / 60 ms, deaths 2 / 140 ms, hooves 1 / 2.5 s). Each copy is 2.5 dB quieter than the one before; pitch +-7%; swing and hit pick one of two recordings. Skills, deaths and powers take a blow's place when all voices are busy.
- **God lines** lower music and beds by 8 dB and the battle by 6. The app in the background stops every player and goes on afterwards.
- **Beds**: `SfxBus.ambient(name)`: city, grass, forest, snow, marsh, steppe, ember, coast. The map follows the biome under the camera (once a second), a battle uses its biome, and `SfxBus.crowd(0..1)` adds the roar of a fight by the number of units attacking.
- **No silent button**: `UiKit.press_juice` gives every button its click (a second click in the same moment is dropped). Panels, refusals (`_refuse`), collecting, claiming, building, research, forging, speeding up, marches out and home, an alarm for raids (now in the city too), places and buildings when tapped, selecting and ordering units, cavalry, the Hollow, bosses, a falling god and the five champion skills have their own sounds.
- **Probes**: `sound_probe.gd` (a battle of 40 in real time: sounds a second, voices at once; `WAV=` records the mix; then the rules), `silence_probe.gd` (every name has a file, a level and a user; every button clicks).

## Voices re-recorded, the lost Age, sounds for the 18 Dec rules (18 Dec 2026, sound designer)

Nobody listened: words checked by recognition, levels measured.

- **Re-recorded** (same voices as before: Grav, Grizzy, Raven, Callum, Kristen; ElevenLabs v4, default settings, one take each): `tide_raid`, `ember_raid`, `ember_aspect_pyrelord` with the writer's words (`tools/text/notes.md`), and a new `<domain>_age_lost` for each god, played 1.4 s after the chime on the season results when a rival takes the Age (`world_map._season_results`). Text in `Lore.GOD_VOICE`, subtitles in all five languages. Voice ids and take ids in `tools/audio/source/elevenlabs.json` (`voice_18dec`).
- **Checked**: Scribe transcribed `tide_raid` and `ember_age_lost` word for word; pocketsphinx (offline) picked the right line for all 8 among the 8 new and 3 old texts (score 0.26-0.94; the lowest, `tide_raid`, is the one Scribe confirmed). Files at -16 LUFS or below their -1 dBTP peak cap (-16.2 to -20.0); `SoundLevels.GAIN` lifts them by up to +3.2 dB, the master limiter takes the peaks.
- **New sounds**: `hollow_horn` (ElevenLabs sound v3, 3.1 s, at the -15 LUFS class of alarm and powers): in battle when a Behemoth comes with a host of 2.5 lairs or more (counted from the battle's own enemy list against `Game.garrison(level, "behemoth", 1)`, so it follows `BEHEMOTH_HOST`), and for a battle against the Tide's horde; on the map 0.6 s after the alarm when the horde sets out. The roar waits 3 s behind the horn.
- **Reused**: `collapse` 1 s into a battle against walls the march's siege broke (`army_mods.breach` > 0: walls are broken in the sum, there is no moment in the fight); `skill_rally` instead of the opening drums when a battle the app was closed in goes on.
- **Fixed**: an effect started in the frame the app went to the background kept playing (3D players start a frame late, so the pause missed it; the sound probe caught it once in three runs). `Sfx` now stops the 3D blows and takes no new effects while away; music, beds and voices pause and go on as before.
- **Probes**: `sound_probe` `BIG=1` plays a whole late march (220) against a Behemoth with a host of 10 (171 Hollow): 8.8 sounds a second, at most 15 of 16 3D voices, 514 held back, the mix -19.2 LUFS, peak -3.6 dB; the death rule now counts the whole family (in a big fight the two places are often Hollow deaths). Normal run 6.5 a second, at most 14. `silence_probe` silent 0; `text_probe` 332 / 0 failed; `troops_probe` pass; `check_scripts` 0 failed.

## Sounds for the Saga's moments (18 Dec 2026, sound designer)

Nobody listened: levels measured, moments counted by probe.
- **How**: `Saga._cue(g, name)` emits `Game.saga_cue` (the simulation has no listener); `Sfx.cue` plays it from `Sfx.CUES` (file, delay, god line, second file). Delays of 1-1.5 s put a won battle's cue after the victory chime. A burst (a save catching up on hours away) sounds once per 1.2 s; the war, sieges, truces, the vault and the Crown always sound. `SfxBus.soft(n)` plays at the end of the frame unless a cue sounded in the last 0.5 s: the letter ping, the Rites claim chime and the site-lost sound use it, so a moment that comes with a letter is not doubled.
- **New files** (ElevenLabs sound v3, one take each, 97 credits; ids in `tools/audio/source/elevenlabs.json` `saga_18dec`): `war_declared`, `siege_start`, `last_night` (the siege of the Heart on day 54), `crown_won` (brass and choir fanfare, 4.9 s; the god's `win` line 3.2 s later when you also won the Age), `crown_lost` (choir falling; `age_lost` waits 3.2 s behind it) at the -15 class; `siege_broken`, `truce` (offered and accepted), `vault_open` (choosing the deep vault), `deed` (Deed claimed, saga's end with the god's `aspect` line), `age_gong` (Age event), `island_change` (the island letter) at -17; `order_done` (a War Order reaches its goal), `blessing` (a shrine taken), `oath` (sworn), `caravan` (sets out, saved) at -19. **Reused**: `roar` (wandering Behemoth), `hollow_horn` (Hollow wave), `capture` (caravan raided), `site_lost` + `collapse` 0.5 s (a place falls to a siege), `war_declared` (truce refused), `champion` (oath kept), `build_done` (Keeper level reward).
- **War drums** (`ambient/war`, 25 s loop, bed at -28 LUFS, under the biome bed): a second Ambient layer, on in the world map while `Saga.at_war` (an alliance at war and not in truce, days 40-55), off in a truce, after Ascension and when the map closes. No war variants of the themes: music costs 750 credits a piece.
- **Checked**: `saga_sound_probe.gd` (new, 24 cue tables with file and level; a first Age by the Saga clock sends war 2, sieges 6, falls 6, truces 3, Behemoths 30, waves 20, caravans 39, Age events 3, Keeper and oath; siege broken, caravan saved, blessing once each; the island letter in the second Age; drums off day 39, on day 41, off day 56 and in a truce; a burst of 5 sounds once): 0 failed. `silence_probe` silent 0, 24 cues sent and 24 in the table (it now checks both ways). `sound_probe` 6.4 sounds a second, at most 13 voices; `BIG=1` 8.8 a second, at most 15, 514 held back (unchanged). `check_scripts` 0 failed, `saga_text_probe` 0 failed, `age_probe` pass, `packs.py --check` ok.
- **Not checked**: the Last Night and Crown cues by a probe (the code path is one line each); how the cues sit over the map's music on a phone speaker.

## Tidings, second sagas, the alliances' stories, the first hour (19 Dec 2026, design)
Rules and words in `scripts/game/tidings.gd` (`Tidings`) and `scripts/game/saga_two.gd` (`SagaTwo`); state inside `Game.saga`
(`tidings`, `rivals`, chain keys `<god>_2`), so old saves load (`Saga.fix` fills them) and `Saga.carry` keeps which tidings were seen.
- **The day's tidings**: 24 short choices (a merchant, a lost champion, a festival, a plague, a fallen star, deserters, a
  Hollow nest, a lost caravan, pilgrims, a smith, a flood, bandits, an oracle, Behemoth tracks, an envoy, scholars, a
  drought, a tournament, a Hollow fog, a relic, two moons, refugees, rival scouts, a cartographer). One letter a day
  (20-28 h apart) with 2 buttons in Mail; amounts of Grain/Timber/Stone/Ore/Faith x Sanctum level. Answers pay or
  give, set a 12-hour mood (+-5-20% of production, Faith, attack, damage taken, march, build or training speed, read by
  `Saga.bonus`), add or lose troops, or wake a map event at once (`Saga.spawn_wave / spawn_caravan / spawn_wander`, the
  same markers and site panels as the timed ones; those three need days 6-54). Unanswered after 24 h, a letter's
  `default` answer happens (plague, flood, drought, fog). The pool turns by lifetime count: Age 1 shows all 24 in 55
  days, each 2-3 times; the next Age opens with other ones.
- **The first hour**: tidings at 25:00 and 47:00 of the first Age; from minute 20 to 60, every 4 minutes that all
  builders and the research are busy, "A builders' blessing" brings a 5-minute speed-up by mail (at most 8).
  `FIRST_HOUR=1 CITY=1 WAIT=120 DOMAIN=all pacing_sim.gd` (the bot answers tidings and uses the speed-up on the shortest
  build over 2 min): the longest stretch with nothing to do between minutes 22 and 60 is now 3:55 for every god (was up
  to 7:50 Tide, 7:00 Aurum, 7:50 Ember); 80-90 acting moments in the hour.
- **Second god sagas** (8 steps, open when the first is finished, in that god's voice, other kinds of goal): Kharzul humbles
  Marshal Varga (lords, caravans, sieges, Behemoths, Gates; gift +10% Hollow loot), Merrowen looks for her lost pearl
  (ruins, tidings, caravans, a deep vault, the Drowned Choir; +8% training speed), Sylvara grafts a bough with Kharzul
  (a pact; harvests, tidings, lairs, champions, defence, healing; +6% production), Nocthis steals Lady Ondine's lamp
  (+6% Faith), Solenne writes a second law with Kharzul (+6% attack). The end: a title, a banner of its own
  (`SagaTwo.BANNERS`, chosen in the Season panel with the Deed banners, `Saga.banner_won`), 30 Sigils, 100 Ichor and an
  8-hour speed-up. New events counted: `tiding`, `vault`; new step reading: `st: gates`.
- **The alliances' stories** (`SagaTwo.RIVAL_SAGA`): from the day an alliance goes to war with you (or offers a truce),
  three letters from its leader 3 days apart, and the ending with the war (day 55): took its truce and raided its
  caravan during it -> betrayal (the caravan letter warns; the truce breaks at the raid and its siege comes at once);
  took its truce and kept it -> alliance (60 Ichor, two 1-hour speed-ups); broke 2 of its sieges -> defeat (a twentieth
  of its Dominion is yours; Sigils, Relics); else it boasts. A first version ended the story after 9 days and an
  alliance stopped its sieges for the rest of the war: sieges fell from 25 to 15 an Age and Sanctum 25 came 2-4 days
  early (pacing_sim), so the endings now change nothing in the war itself.
- **Ages 4 and 5 played through** (`saga_ages.gd GODS=ember,aurum,ember,aurum,ember,aurum`, six Ages): new checks per
  Age: its Hollow kind in a garrison, every island change of `AGE_MAP` in place, its Codex page, its three events, >= 20
  kinds of tidings, the Covenant's story ended. The probe's old "3 truce letters" now allows 4 (day 46's Moon truce when
  you hold 2 Gates) and two Tide defence reports on one day (two attacks).
- **Probes**: `tidings_probe.gd` (every answer of every tiding, defaults, the pool over two Ages, a letter across a
  save, each second saga to its end, the four endings, the free speed-up; 180 checks).
- **Texts**: 246 new, six languages machine-made (no native speaker has read them). Rival names in a sentence go in
  brackets in translations (no case forms needed).
- **Not done**: no art or sound of their own (the tidings reuse Mail and the map events' markers); the second sagas'
  rewards are a gift, a banner and resources, not a new Aspect or champion; the bot never meets a tiding's map event on
  purpose (it treats them like the timed ones).

## Test round on rounds 38-40 (22 Dec 2026, qa)
- **A chief battle the app was closed in** (fixed): the battle went on from where it stood, but `start_battle` rolled
  the lair's brood and chief again from the day it was opened, so after midnight another chief (or none, or a brood)
  stood there, and a chief already killed stood up again in its kind's first unit. `save_game` now keeps the march's
  `kin` ({brood, chief}) beside `fought`, `HollowKin.apply(g, pb, kept)` uses it, and `Battlefield._state` says
  `chief_down` so `_make_chief` leaves a fallen chief down (its loot and Chiefbane count stay).
- **The lair panel and hold card read another chief than the battle** (fixed): they rolled the chief and brood at the
  lair's own level, the battle at the level a Hollow wave raises it to (+1 to +3, the Age's own waves): in a +3 wave 109
  of 520 lair-days showed another chief or brood. `Saga.lair_level` (the Tide and the wave) is used by `start_battle`,
  the lair panel (its army, chief, brood and loot lines) and the hold card.
- **The captain's maps** (fixed): `defector_back` names an alliance but its raid caravan was any alliance's (one you
  may be in a truce with: raiding it is a betrayal). `Saga.spawn_caravan(..., who)` takes the letter's rival.
- **A map follow-up on day 54** (fixed): a follow-up that wakes a map event could still come on day 54 and be answered
  on day 55 (r38 fixed the same for the daily pick); now days 6-53, as `Tidings._can`.
- **Champions list at stage 0** (fixed): with larger text at 2400x1080 it scrolled by 5 px in fr, es, it, pt_BR and pl
  (the paragraph takes three lines; English and German fit). The panel's rows are 4 apart while the gods' row shows.
- **Probe** `tests/probes/qa41_content.gd`: a follow-up across a save, a new Age dropping a pending one and running out
  the moneylender's letter, his default with 300 Grain a level (takes it all, never below 0, bane x0.9), paying back
  with 10 Grain refused, hermit XP with and without a champion, the healer (30 of 100), the grove with no wounded, the
  captain's maps for each alliance, no map follow-up on day 54, each Age's day-17 event after 3 days away from day 16
  (once, one letter), the panel's level/chief/brood in a wave against `start_battle` (520 lair-days), a chief across a
  save and the next day, vows kept in one Age and their gift under another god, not sworn again, Ember's broken vow
  sworn again next Age, a deeper oath's count across a save and an Age, Tide's 16 Aspect picks (siege prize, Pearlkeeper
  production), and in the real Battlefield a fallen chief kept down when the battle resumes.
- **Played**: `monkey_probe` 3 minutes per god (ember stage 0, tide LOW stage 1, verdant stage 2, umbra BIG stage 3,
  aurum stage 4): bad 0, no script errors, 200-284 MB on the world map, no orphans. `oldsave_probe` all ten fixtures.
  `ux39_shots` BIG at 2400x1080 in fr, es, it, pt_BR, pl, en: grouping "220 000" / "220.000" right, Mail rows in one
  font, toasts off headers, relief line 1 line.
- **Seen, not changed**: Ember's vow "Ascendant by day 33" shows its progress as a stage number ("0 of 4"); a tiding
  that wakes a wanderer or caravan while one is already on says "find it on the world map" and nothing new comes (as
  the r37 tidings); the follow-up after time away arrives on return and its day to answer starts then; the moneylender
  is dropped with any pending follow-up when the Age ends (the loan is kept).
- **Not checked**: sounds (nobody can listen), a phone, monkey runs longer than 3 minutes, the Champions list in de/fr
  at 1600x720.

## Test round on rounds 36-37 (21 Dec 2026, qa)
- **Android back on cards that move the game on** (fixed, serious): back freed the top card, so on "Your realm is
  yours" the tutorial stayed at DONE for good: no Saga, tidings, raids, story; Mail, Rites and Event buttons hidden. A
  save closed on that card (set_tut saves at once) did the same. Now a card may carry `on_back` (meta on its backdrop):
  the champion card, the first Faith and "Your realm is yours" do what their button does; the Age's results card stays
  (empty Callable). `load_game` turns a saved DONE into -1 (the card's gift was already paid).
- **Tidings of the last Age** (fixed): the clock starts at 0 each Age and the mail is kept, so a letter from day 54-55
  stayed answerable for ~55 days of the next Age (a nest woke a wave on day 1) and its default fell on the new army.
  `Tidings.stale` (until more than a day ahead of the clock): no buttons, no answer, closed without its default.
- **Map tidings on day 54** (fixed): answered a day later they woke a wave, caravan or Behemoth on day 55; now map
  tidings come on days 6-53 only. **The same tiding two days running** (fixed): after a full round all counts are
  equal; `tidings.last` is skipped (old saves: `Saga.fix` adds it).
- **Tidings out of reach in Mail** (fixed): Mail shows 8 rows; in a simulated Age (ember, STEP=20) 12 of 48 tidings had
  8-12 newer letters within their day (all in the war or around day 5). Letters waiting for an answer (a tiding, today's
  truce) now head the list (`world_map.mail_waits`), and a read but unanswered tiding is never pruned by `MAIL_KEEP`.
- **Probes**: `qa38_tidings.gd` (21 checks: old-Age letter, day-54 pick, no repeat over 109 picks, moods across a save,
  a default while away 2.5 days, betrayal after/during the truce and by another alliance's caravan, a truce lifting
  only its own siege, a story across a save, the mailbox keep), `qa38_back.gd` (12 checks, the real world map),
  `qa38_mailbox.gd` (letters after each tiding in a whole Age), `qa38_shots.gd` (xvfb: Mail list, a tiding, its toast,
  a march chip; BIG, 20:9, GODSEED_LANG), `qa38_fixture.gd` wrote `tests/fixtures/saves/r37_day46.dat` (main's
  format: open tiding, mood, truce letter, stories, second saga at step 3, siege, caravan, wave).
- **Seen, not changed**: moods do not stack, the newest replaces the last (a default bane can replace a paid mood in
  the first hour, when two letters are 22 minutes apart); an alliance whose story starts on day 52 gets one letter and
  its end on day 55; a toast shown just before a panel opens stays over the panel's header (Codex toast, 20:9 BIG); in
  the Mail list a tiding's title is in the body font, others in Cinzel capitals; the vault battle's back view shows the
  ruin chapel and a tree above the "underground" floor; the wave/wander ring has a jagged edge where it meets rock.

## More content (21 Dec 2026, design)
Rules and words in `scripts/game/tidings_more.gd` (`TidingsMore`), `saga_more.gd` (`SagaMore`) and `hollow_kin.gd`
(`HollowKin`); state inside `Game.saga` (`age_ev`, `vow_n`, `vows`, `vow_told`, `tidings.later`) and on each champion
(`oath2`, `oath2_n`), so old saves load (`Saga.fix` fills them, `Saga.carry` keeps the kept vows). No new art or sound:
everything rides on the Mail letter, the map events' markers and battle scenery, and the site panels.
- **34 more tidings** (58 in all, `Tidings.all()` reads both pools): 12 for any day (a talking well, a Hollow whelp, a
  failing bridge, a bard, a hermit, dice, wolves, a moneylender, a wandering champion's duel, a drillmaster, a healer, a
  caved-in mine), one written by each god (`god`), one for each Age (`age`), six for the war from day 40 (`war`:
  sellswords, a spy, war widows, a defecting captain, forges at night, a banner for the Gates), and six that come
  back 2-3 days after an answer (`follow`, the answer's `later`: the well remembers, the whelp has grown, the
  moneylender returns and takes 800 Grain a level if unpaid, the miners' vein, Sylvara's grove, the captain's maps
  with a rival caravan to raid). New answer kinds: `later`, `xp` (champion learns n won battles' worth), `heal` (a
  share of the wounded), `spawn: raid`. Age 1 shows 44 of them for a god in 55 days, each once or twice.
- **Two map events of each Age's own** (`SagaMore.AGE_EVENTS`, days 17 and 34; a slot taken waits, a save that slept
  through skips): the Golden Caravan and the Locust Year (Plenty), Ashmaw walks and the Cinder Convoy (Ash), the Thunder
  Brood and a wreck on the strand (Storms), the Iron Convoy and the Black Escort (Iron), the Great Hunt and the Blood
  Brood (Hunt). Each rides on a timed event's slot (`wander`, `caravan`, `wave`; same marker, site panel and battle
  scenery) with its own letter, a bigger host (`host`, `add`), harder or richer lairs (`up`, `loot`) and more loot
  (`loot_k`, `extra`; `SagaMore.battle` / `SagaMore.loot` from `Saga.event_battle` / `event_loot`).
- **Broods and chiefs** (`HollowKin`, read from site, Age and day, nothing saved): 35% of lairs of level 3+ hold a brood
  each day, Frenzied, Stone-shelled, Starving, Gilded, Swift or Dreaming (health, damage, speed, toughness through
  `foe_mods`; loot x0.8-1.3; their mean strength about x1.0, loot about x1.04). 20% of lairs of level 6+ are led by one
  of ten named chiefs (two per Hollow kind, an epithet each): one unit 1.35x the size with the health and damage of 4
  more of its kind, named over its head; 2 Sigils, 4 Relics, 5 Ichor; a Deed for 10 (title Chiefbane, +3% training).
  The lair panel and hold card say what waits; the battle's top line names them; the simulation weighs the chief.
- **Deeper oaths**: a champion who has kept its oath swears another kind (two along `Saga.OATH_ORDER`), 1.5x the count
  (letter in its voice by kind); kept: +3% health and damage for good (`Champions.OATH2_POWER`), 15 Sigils, 15 Relics,
  20 Ichor. A second row per champion in the Oaths tab.
- **Two vows per god** (`SagaMore.VOWS`), sworn in every Age you raise that god until kept, told by letter on day 2
  and shown in the Season panel (progress, kept, or broken past its day): one a keen player keeps, one a stretch.
  Ember: 250 lairs in an Age / Ascendant by day 33. Tide: 22 caravans / 28 sieges broken. Verdant: 220,000 gathered /
  2,000 healed. Umbra: 200 lords / 55 tidings answered. Aurum: Sanctum 25 by day 52 / 180 builds. Kept: a title, a
  gift in every Age after (+2-3% of loot, attack, march, defence, gathering, production, Faith, building or training),
  40 Ichor and 10 Sigils; both kept: the god's vow banner (`SagaMore.BANNERS`, chosen in the Season panel).
- **Measured** (`pacing_sim.gd` STEP=20, all five gods, attentive; it answers each tiding with the first answer it can
  pay for, plays the Age events like the timed ones and weighs the chiefs; the Age is Plenty): before, seeds 1-4,
  Ascendant day 34-35, Sanctum 25 day 52-56 (mean 53.8), 4 of 20 Ages won. After, seeds 1-6: Ascendant 34-36,
  Sanctum 25 day 51-56 (mean 53.0; Ember and Verdant about 1.5 days earlier, Tide, Umbra, Aurum unchanged), 53-58
  tidings answered, 2 Age events, 14-20 chiefs, 1 deeper oath kept, vows kept: Ember 1 of 2 (Ascendant reached day 35,
  not 33), Tide 1-2, Verdant 2, Umbra 1-2, Aurum 1-2 (Sanctum 25 by 52 in half the runs). The win rate was 4 of 20
  before this round, so War Orders pay 3% of the leader's Dominion again (`Saga.ORDER_SHARE`, was 2.5%): 31 of 60
  Ages won (seeds 1-6: 18 of 30, seeds 7-12: 13 of 30; 0.0275 won 9 of 30, 0.029 8 of 30: the seeds' storms and
  sieges decide most of it). By god over the 60: Verdant 9, Umbra 8, Ember 6, Aurum 6, Tide 2 of 12; Tide is the one
  to look at next. NOMORE=tidings,ageev,kin,vows
  leaves parts of this round out of the simulation for measuring.
- **Probes**: `content_probe.gd` (new: every Age event on its day and slot, a busy slot, a missed day; each brood's mods
  and loot, the chiefs' share, strength, loot and Deed; the deeper oath sworn, counted, kept once; every vow counted or
  met by its day, broken after it, title, gift, reward, banner, Season lines, carried, only the god you raise; Saga.fix
  and a save round trip), `tidings_probe.gd` (every answer of all 58, the filters by god, Age and war, the six that
  come back and a default), `content_shots.gd` (xvfb: a follow-up letter, an Age event letter, the vows letter, the
  Season panel with vows and a vow banner, a lair with a brood and a chief, the chief in battle; sheet
  `docs/godot_shots/content_r38_sheet.jpg`). A save of the version
  before this round: `tests/fixtures/saves/main_r37_day44.dat` (`fixture_save.gd`), loaded by `oldsave_probe`.
- **Texts**: about 350 new, six languages machine-made (no native speaker has read them).
- **Not done**: no art or sound of their own (a chief is its kind's model, bigger; no sound for a tiding or a vow);
  the simulation always plays the Age of Plenty, so the other Ages' events were only run by the probe; the vow numbers
  come from the attentive bot (a real player may find Tide's and Umbra's second vows harder or easier); amounts show
  without thousands separators ("220000").

## Look round 39 (22 Dec 2026, technical artist)
Five things seen in the Saga's places and in battle, fixed in scripts and shaders (no new pictures or models, 0 credits).
- **The deep vault reads as underground everywhere**: `Battlefield` dresses a vault battle as `"cave"` (`SagaScene.kind`
  = vault): no grass tufts or flowers, dark grey rocks, grey cave spires round the edge instead of the biome's trees.
  `SagaScene._vault` no longer puts the ruin (chapel, tree, mossy plinth) behind the Hollow: a sealed door (the Godwell
  Gate's arch at 0.62) set in a wall of cave spires, with Hollow crystals at the wall's foot. Front view 268 -> 251
  draws, back view 94 -> 87 (High); Low 169 -> 163, 61 -> 60.
- **Siege camps on flat ground** (`SagaLook.camp_spot`, `rise`, `seat`, `lean`, `trees_of`): the camp is pitched on the
  flattest dry ground 7-20 m outside the banners (72 spots tried), off the roads, clear of other sites and of the map's
  trees (read from the forest MultiMeshes), leaning to the side it stood on before; it sits between the lowest point
  and the middle of its footprint and leans at most 6 degrees with what slope is left. Ground rise under the camp
  (`art39_shots.gd SET=camps`, all 25 sites a siege can fall on): shrines 9.8-12.8 m -> 0.2-0.6 m (they stood on the
  mountain walls), gates up to 3.5 -> 0.5 m, Passes up to 5.4 -> 0.7 m, worst 1.7 m (pass1_3 in its notch, leaned).
- **Rings that lie on the ground** (`SagaLook.ring` / `glow` with `gen`, `_disc`): the siege, wave, wandering-Behemoth,
  caravan and blessing rings are discs whose points follow the terrain 0.3 m over it (a point every ~1.4 m, nine
  circles dense at the band), not flat planes that hills and rock cut into jagged arcs. Same shader, same one draw.
- **Champion skills close up** (`art39_shots.gd SET=skills`, all 25 in the real battlefield, two pictures each): the
  skill's name was a giant word at the camera's closest zoom and ran off the screen; it now shrinks with the camera
  (`SkillFX.label`, full size from 30 m, 55% from 16 m in). A volley's ring opened round the shooter; it now marks
  where the volley falls, 4 m wide as its reach. Skill rings are painted (`SkillFX.ring(..., paint)`): added light was
  near invisible on snow. On the caravan road the units' blue and red rings were under the road (0.03 under 0.03-0.05):
  the road now lies at 0.012 / 0.02. No clipping, missing texture or effect under the ground otherwise.
- **Named chiefs** (`ChiefLook`, `shaders/chief_rim.gdshader`): a violet wash and breathing rim over its kind's model
  (kept between hit flashes as `rest_overlay`), a slowly turning violet circle under it (the Umbra circle, painted), a
  crown of five Hollow crystals that follows its head bone (HeadTop_End, Head, Head_0) or the top of a Rotwing's or
  Dreamweaver's model; all go when it falls. +2 draws in a chief's battle (only there).
- **Measured** (`draw_census.gd`, 1600x900, before -> after): battle 267 -> 267, world (home) 245 -> 245. `saga_look`
  map views at High: near views within +-2; far views that now hold shrine0's moved camp +4 to +9 (wander far 311 ->
  320); battles: vault lower, the rest the same.
- **Pictures**: `docs/godot_shots/art_r39_sheet.jpg` (before left, after right, High and Low).
- **Not done**: the Godwell Gate door keeps its gold runes underground; a Rotwing chief's crown is seen only when the
  camera looks up at it; no phone measured.

## Tide, moods, late stories (22 Dec 2026, design)
- **The simulation now plays the same Age the same way every time** (`pacing_sim.gd`). Two things made a seed play out
  differently from run to run: every sound took random pitch and variant from the shared random numbers, and whether a
  Saga cue sounded went by the wall clock (`Sfx.cue`, 1.2 s gap), so the storms, sieges and gate raids shifted; and
  timers `_reset` leaves alone (`_tide_t`, `_gate_t`, `Saga._t`...) carried over from the Age played before. Tide seed 1
  lost 97k v 145k alone and won 124k v 118k after Ember; two identical 30-day runs ended with 337k and 305k Faith. Now
  the sim silences `Sfx` (`_away`), zeroes those timers, and the weekly events follow the simulated days (`event_clock`,
  from a Wednesday; before, the real clock kept one event window all Age; `EVFREEZE=1` brings that back). `DOMAIN` takes
  a list (`ember,tide`). New lines: `GW` (Godwell turns too weak, Gates and Heart lost), `UP` (how often each power is
  still working when a battle starts), `EVENTS` (milestones claimed: 30 / 27 / 21 / 11 / 6 of 32 windows).
- **Tide on Dominion**: the "2 of 12" was mostly that noise (Tide always ran second, after Ember's leftovers). On the
  repaired sim, before this round (attentive, STEP=20, seeds 1-12, Dominion you / best rival): Ember 9 of 12 (1.06),
  Tide 5 (0.95), Verdant 5 (1.02), Umbra 8 (1.05), Aurum 6 (1.02); 33 of 60. Without the Crown's 15,000 (which decides
  most Ages) Tide still trailed: 0.96 +-0.03 against 0.98-1.01, and it broke the fewest sieges (24.9 against 26.1-26.8).
  Why: Tide's Sapling Aspects were worth nearly nothing to a player who checks in every few hours. March speed only
  brings a march home sooner, before the next visit anyway, and Pearlkeeper's +15% gathering raises what a march can
  carry, while the field is what runs out (Tide with Pearlkeeper played every seed exactly as with Wavecaller). Fogbank
  12 s and Undertow 15% were tried and did not help (4 of 12, 0.91): the bot's battles are decided by strength, and the
  mods only spare troops.
- **The change** (`divine.gd`, `saga.gd`): Wavecaller (Tide, Sapling A) also makes a broken siege pay 20% more Dominion
  (`Saga.siege_prize`, which the siege's site panel shows too), Tide's vow and saga being the siege-breaker's;
  Pearlkeeper (B) adds +5% city production. After (seeds 1-12): Ember 9 (1.06), **Tide 7 (1.00)**, Verdant 5 (1.02),
  Umbra 8 (1.04), Aurum 6 (1.02): 35 of 60 (58%). Tide with Pearlkeeper (`PICKS=1000`): 5 of 12 (0.96), as Tide was.
  Every god wins and loses; Ember is first and Verdant last, both within a 12-Age seed's luck.
- **Pacing** (same runs): before Ascendant day 33.5-34.4, Sanctum 25 day 50.1-52.4 (mean 51.4); after 33.7-34.4,
  50.4-53.2 (mean 51.9; one Umbra Age ended at Sanctum 24). The old sim at the same rules read 51-54: the repaired one
  reads about a day earlier, from the weekly events and the steadier luck, not from these changes. Not retuned. Trimming
  the events' 1 h and 8 h speed-ups was tried and changed nothing (Ember's 12 Ages identical): the Sanctum waits for
  resources, not time.
- **Moods side by side** (`Tidings.set_mood`, `mood`, `mood_line`, `fix_mood`): a mood is a boon or a bane (by the sign
  of each multiplier; "defence" is damage taken, lower is better). One of each lasts 12 h; a new boon replaces only the
  boon, a new bane only the bane, so a letter left unanswered (a default is always a bane) no longer wipes out a mood
  the player paid for. State `tidings.mood = {boon: {mods, until}, bane: {...}}`; a save with the old single mood is
  split by `Saga.fix` (and read as it is until then). The Season panel shows them: "Mood of the realm: Attack +8% (9 h)
  · Fields and camps -15% (12 h)" (`content_shots` in English and German looked at: one line at 1600x900).
- **Late alliance stories** (`Saga.rival_gap`, `rival_parts`): the letters come every 3 days, every 2 or 1 when fewer
  days are left before the end on day 55; with 2 days left only parts 1-2, with 1 day part 1; none from day 55. Start
  on day 40: 40, 43, 46, end 55 (as before); 47: 47, 49, 51; 52: 52, 53, 54 (was 52 and the end); 53: 53, 54; 54: 54.
- **Checked**: `qa38_tidings` (moods: boon replaced by a boon, a default bane 22 minutes later beside the paid boon,
  a bane replacing a bane, both across a save and gone after 12 h, an old save's mood split, the panel line; a story
  from days 40, 47, 52, 53, 54, 55), `content_probe` (siege prize 1,000 / 1,200 with Wavecaller and the panel's number,
  Pearlkeeper +5% production, the Aspect texts), `content_shots` (Season panel with a boon and a bane), `tidings`,
  `save`, `oldsave` (r37 fixture with an old mood), `troops`, `text`, `lang`, `tutorial`, `age`, `saga_text`,
  `saga_edges`, `check_scripts` 0 failed. 12 new or changed texts in six languages, machine-made.
- **Left**: 12 seeds per god is still a wide net (an Age turns on the Crown); real battles were not re-run for the new
  Pearlkeeper (economy only) or Wavecaller (Dominion only), so `gods_probe` is unchanged by them; the sim still ignores
  archer, cavalry and god-body mods in its battles, and never casts targeted powers on Gates.

## Words for round 38-40 content (22 Dec 2026, writer)
Read: all 358 player texts added in rounds 38-40 (`tidings_more.gd`, `saga_more.gd`, `hollow_kin.gd`, the deeper oaths,
the vows, the mood line, the Tide Aspect texts, the Deed and Oaths lines), against the GDD voices (Kharzul proud and
hungry, Merrowen restless and teasing, Sylvara patient, Nocthis quiet and cunning, Solenne stern), the rules and the Saga
story and Codex. 29 English texts changed (28 new strings, one moved to an existing one); their translations redone in
de, fr, es, it, pt_BR, pl (168, machine-made like the rest; `lang.py --check` clean, 2501 of 2501 in each).
- **Rule and number fixes (7)**: Swift broods were "a third faster" (`speed` 1.3): now 30%. The Black Escort letter now
  says six Hollow Knights (`add`) and a hoard half as big again (`loot_k` 1.5); neither was said. Merrowen's still water
  and the moneylender's raid said "your fields" for the `production` mood (fields and camps): now both. Sylvara's mended
  vow gift read "+2% production": now "+2% city production", the words Steward and Pearlkeeper use. The sellswords
  "fight for you until the war ends", but the troops stay: now they march under your banner. The bone horn's answer
  said "a few hours" (the wanderer stays 8): it now points to the Behemoth's own letter, which gives the hours.
- **Story**: Merrowen's siege vow said her court drowned "because nobody held the shore"; the Saga and the Codex say she
  drowned it herself. Now: "I drowned my own court rather than lose a shore, darling."
- **Doubled words**: the three Age waves said "for six hours" and the letter's own line then says "For 6 hours, over
  ..." (the hours left the story; the line reads `Saga.WAVE_SECS`); the Thunder Brood hatched "in the hills" whatever
  sector it fell on. Phrases already in the first 24 tidings: the duel's "Sigils for your champions" (the lost champion's),
  "Your army is larger" (the deserters'), "drives to the next town" (the smith's), "walks on" twice in one letter,
  "Keep the door shut" beside "Keep the gate shut", "the herds grow fat"; and six "for half a day" became "for twelve
  hours" (the same 12 h, `Tidings.MOOD_SECS`), so a page of Mail does not read the same line over.
- **Voice**: Kharzul's cold anvil sulked twice ("I will sulk, and you will hear me sulk"): he is proud, not petulant,
  so a cold anvil shames them both and his smoke chokes the builders. The deeper oaths read "%d victories more", "%d
  ruins more", "%d rival lords more": now "%d more ...". The land oath dropped "and hold them" (taking counts).
- **Left as is, checked**: every other amount against its rule (tiding moods and odds, `later` days, `xp`, `heal`, the
  Age events' `up`, `loot`, `loot_k`, `host`, the vows' goals and gifts, the chiefs' strength and loot, the deeper oath
  +3%). The vow of the Open Forge counts every won battle but Passes and shrines (`note("hunt")`), as "Defeat %d Hollow
  lairs" does everywhere in the game; not changed here. The 25 champions share five deeper-oath letters by kind.
- **Checked**: `check_scripts` 70 scripts 0 failed; `text_probe` 456 checks 0 failed; `lang_probe` 96 checks 0 failed;
  `saga_text_probe`, `tidings_probe`, `content_probe` pass. Not checked: the new lines on screen (no `lang_shots` run);
  besides the Swift brood (+9, lair panel and battle line) and three deeper-oath rows (same length, Oaths tab) all are
  Mail letters or answer buttons; 22 are within 15 letters of the old text, the longest
  growth is the Black Escort letter (+33). No native speaker has read the translations.

## Champions' deeper oaths in their own voices (22 Dec 2026, writer)
The 25 champions shared five deeper-oath letters (one per kind) and one kept letter. Now each has its own pair, in the
voice of its card line and first-oath letters, carrying on from the first oath (Kael's father's sword, Dorran's burning
gate, Pip's hole, Corin's lantern, Iria's goats).
- **Where**: `SagaText.OATH2_LETTERS` (`"start"` with one `%d`, `"kept"`), read by `SagaMore.oath2_letter(id, part)`
  for the sworn and the kept Mail letters; a champion missing there falls back to the shared `OATH2_SWORN[kind]` /
  `OATH2_KEPT`. The Oaths tab row (`OATH2_TEXT`) is unchanged. The count is `SagaMore.oath2_goal` (1.5x `Saga.OATHS`:
  18 victories, 9 lairs of level 8+ or Behemoths, 6 ruins, 6 Passes/shrines/Gates, 6 lords); each letter names its
  champion's deeper kind (`oath2_kind`, two along `OATH_ORDER`), never the first. Same length as before: sworn 108-151
  letters (the shared ones 105-135), kept 81-131 (shared 88).
- **Translations**: 50 texts in de, fr, es, it, pt_BR, pl, machine-made like the rest; in Polish and the Romance
  languages the past tense follows the champion's gender; Polish counts use the genitive plural, right for 6, 9 and
  18 (change the goals and those need plural brackets). `lang.py --check` clean, 2551 of 2551 in each.
- **Checked**: `text_probe` 482 checks 0 failed (26 new: each champion has its own pair, the sworn one names its deeper
  kind with one `%d`, the kept one has no placeholder, neither is the shared text, both within 160/140 letters; the
  fallback); `content_probe` pass (new: Dorran's sworn letter is his own with 6, his kept letter is his own);
  `saga_text_probe`, `lang_probe` (96, 0 failed), `check_scripts` 70 scripts 0 failed. With `GODSEED_LANG=pl` the
  content probe's mail shows Dorran's Polish letter (that probe compares English, so it fails there by design).
- **Not checked**: the letters on screen (no `lang_shots` or Mail screenshot run; they are Mail letters of the same
  length as before). No native speaker has read the translations.

## Sounds for tidings, vows and chiefs (22 Dec 2026, sound designer)

Nobody listened: levels measured, moments counted by probe; a spectrum check only says the bad answer and the broken
vow sit low (centroid 790 / 310 Hz) and the letter and the good answer high (4,090 / 910 Hz).
- **Moments, all through `Sfx.cue`** (`Sfx.CUES`, a new `CUE_TONE` gives a cue its own pitch and dB for a shared file):
  a tiding letter arrives `tiding` (Tidings.tick, the daily letter); one comes back `tiding_return` (a knock, then the
  letter 1.1 s later, higher and 5 dB softer); answered `tiding_good` / `tiding_bad` (world_map Mail, in place of the
  claim chime; `SfxBus.tiding_tone` decides: troops lost, goods taken, a mood that hurts, or the odds' failure text is
  bad, everything else good); left to lapse `tiding_lapsed` (the bad answer at x0.86, -2 dB). Vows: told `vow_told`
  (the day-2 letter), kept `vow_kept` (its own choir, the Deed horn 2.2 s later at -6 dB, as it gives a title; was
  the Deed sound alone), broken `vow_broken` on the day after its last day (Ember's Ascendant by 33, Aurum's Sanctum
  by 52; once a session, nothing saved). Named chief: `SfxBus.chief(u)` from `Battlefield._make_chief`: its call
  1.8 s in (after the opening drums), its fall when it dies. The Age's own events (round 38) `age_event_wave /
  _wander / _caravan`: the Age gong at x0.9 with the Hollow horn, the roar or the caravan 1.2-1.4 s behind (the timed
  Age events keep the gong alone). Sagas: each step claimed `saga_step` (both sagas), the second saga's end
  `saga2_end` (its own close with the god's `aspect` line; the first saga's end keeps the Deed).
- **New files** (ElevenLabs sound v3, one take each, 44 credits by the account counter, 45.8 by listed price; ids
  and prompts in `tools/audio/source/elevenlabs.json` `sfx_22dec`): at -19 (loudest 400 ms) `tiding`, `tiding_return`,
  `tiding_good`, `tiding_bad`, `saga_step`; at -17 `vow_sworn`, `vow_kept`, `vow_broken`, `chief_call`, `chief_fall`,
  `saga_told` (-18.8: its peak cap holds it 1.2 dB under). Peaks after gain -1.0 to -7.8 dB. **Reused**: `age_gong`,
  `hollow_horn`, `roar`, `caravan`, `deed`.
- **`levels.py`** wrote `sound_levels.gd` through `audio/..`, which in a worktree whose `audio/` is a link lands in the
  other checkout; the path is now normalised first.
- **Checked**: `saga_sound_probe` 0 failed (new: a first Age sends tiding 45-47, tiding_lapsed 7, vow_told 1,
  vow_broken 1, age_event_caravan 1, age_event_wave 1; a tiding with `later` comes back with its cue; 11 answers sound
  good or bad as meant, the bandits' odds both ways; vow kept, broken once; every Age's own event by slot (wave 3,
  wander 3, caravan 4); the second saga 7 steps and its own end; a lair battle with a chief (Battlefield scene): its
  call and its fall heard). `silence_probe` silent 0, 39 cues sent and 39 in the table. `sound_probe` 2.9-3.8 sounds a
  second, at most 16 voices (the same as the base commit without these changes; too low, the machine was busy: the
  battle of 40 makes 6.4 a second with 13 voices, see "Sound re-check, round 43").
  `check_scripts` 0 failed; save, oldsave, troops, tidings, content, qa38_tidings pass.
- **Not checked**: how any of it sounds (nobody can listen here), the chief's call over a Behemoth's horn and roar (a
  chief stands only at lairs), the cues on a phone speaker.

## Missions (22 Dec 2026, design)
Saba: "a mission tab: touched, it takes you to the next mission; done, it rewards you; then, if you have the
requirements, the next one starts". Rules, content and API in `scripts/game/missions.gd` (`Missions`, takes the game
state as `g`); state `Game.missions` (saved). The tab and its Go button are the interface's job (not built yet).
- **The chain**: 86 missions in 10 chapters, one open at a time, from the end of the tutorial to the end of the Age:
  The First Root (first hour: Sanctum 2-3, collect, train, hunt, Farm, gather, Academy, research), A Sapling Stirs
  (Lumber Camp, a tiding, Hospital, War Camp, Sanctum 5, Sapling, its Aspect, a power, 3 Rites), The Hunt Widens
  (Temple 4, lairs Lv 3+, Quarry, 50 troops, champion Lv 5, healing, an Outer Pass from day 5, a lord, Sanctum 8,
  champion wins), A Body for the God (Sanctum 10, Awakened, the body, Mine, Forge, gear, a ruin, a caravan from day 6,
  a star), The Keeper's Roads (Barracks 8, research, lairs Lv 5+, Walls 8, Storehouse 5, 3 lords, a twentieth of the
  god's counted vow, Sanctum 12, 10,000 gathered), The Shrine Wars (a shrine from day 15, an Inner Pass, Sanctum 14-15,
  tidings, champion Lv 15, Exalted, its Aspect, 3 champions), Deep Places (a deep vault, 3 stars, lairs Lv 8+, Academy
  12, 4 saga steps, a Behemoth, 2 ruins, Sanctum 18, 6 gear tiers), The Hollow Tide (from day 36: Walls 14, lairs Lv 9+,
  100 healed, Sanctum 19-20, Ascendant, its Aspect, 4 stars), Ascension (a power at rank 2, a siege from day 40, lords,
  a Gate from day 43, 2 Gates held at once, champion wins, Sanctum 22, 3 Gates, lairs Lv 10+), The Godwell's Choice
  (Sanctum 23, 2 sieges, 2 Gates from day 50, 2 lords, the Age's end on day 55). Each chapter has a title and a line in
  the god's voice (one line for all gods: "Keeper", no name).
- **Goals**: a state (building level, stage, Aspect, body, champion level / stars / gear, champions owned, power rank,
  Gates held, Passes or shrines held, saga steps, the Age over) or a count of `Game.note` events made after the mission
  started (`Missions.note`, called by `Game.note`; lairs "of level N or more" read the battle being settled). A met goal
  stays met until claimed (`ok`). Passes and shrines are "held" goals, so a realm that holds them all already is not
  stuck. Defences, named chiefs and "train N" were tried and taken out: a defence fought while away counts only
  against the Hollow Tide, a chief is luck, and a full army trains nothing (the bot sat on them for 10-20 days).
- **Needs**: some missions need a day of the Age (`req`: day 5, 6, 15, 36, 40, 43, 50, 55); stages and Sanctum levels
  come in as goals instead. A mission that waits says so ("Opens on day 15 of the Age.", "Finish the first lessons."
  during the tutorial) and `Missions.tick` (Game, once a game second) starts it when the need is met.
- **Rewards** (`Missions.reward`, `chapter_reward`): each mission its chapter's Grain (200 .. 1,000), Faith 15 x
  chapter, 5 Ichor and a 5-minute speed-up. A chapter's last mission also pays twice that Grain and Faith, Sigils 5-25,
  Relics 5-25, Ichor 25-100 and 1-3 one-hour speed-ups; chapter 4 a Rare champion of your god's domain, chapter 8 an
  Epic one (20 Sigils when you have them all), chapter 10 an 8-hour speed-up and the **Keeper's road** banner (violet;
  kept in every Age, chosen in the Season panel with the others). Over the chain: about 66,000 Grain, 8,400 Faith,
  915 Ichor, 86 five-minute and 15 one-hour speed-ups, one of 8 hours, 134 Sigils, 150 Relics.
- **Why only Grain** (pacing_sim STEP=20, all five gods, "Sanctum 25 after N days", a new finer line in `MISSIONS`):
  without missions 49.80 / 50.65 / 49.33 / 54.66 / 50.96 (Ember, Tide, Verdant, Umbra, Aurum). Missions paying
  Grain, Timber (equal), Stone (40%) and Ore, claimed by a bot that plays as before: 49.80 / 50.49 / 48.80 / 54.34 /
  50.65, up to half a day early (Verdant's summary day 50 -> 49); with Timber, Stone and Ore taken back (`MISSBACK=res`)
  it was on time again, and taking the speed-ups back instead changed nothing (the Sanctum waits for Timber and Stone,
  not for time). A first version with twice the resources made Verdant and Umbra a day early. So missions pay Grain,
  which the Sanctum does not use. Now: 49.96 / 50.80 / 49.33 / 54.66 / 50.96 (none earlier), Ascendant day 34 / 34 /
  34 / 35 / 34 (was 34 / 34 / 34 / 35 / 33). That bot claims 58 missions (27 for Umbra, whose bot never casts Veilstep).
  `MISSIONS=follow` (builds the mission's building first, casts Veilstep for a power mission) claims all 86, the
  chapters ending on days 3, 5, 8-10, 9-11, 22-25, 23-27, 29-39, 38-41, 46-48 and 55; it reaches Sanctum 25 after
  52.33 / 52.96 / 50.96 / 55.49 / 53.33 days (0.8-2.5 later: Barracks 8, Walls 8 and 14, Storehouse 5 and Academy 12
  take Timber and Stone from the Sanctum), Ascendant day 35 / 35 / 34 / 35 / 34.
- **Checked**: `missions_probe` (each god plays the chain to its end: waits during the tutorial and starts by itself
  after it, waits for its day and starts on it, an event before the start does not count, one short is not done, a lower
  lair does not count, the claim pays Grain and Ichor once, champions join, chapter and chain sounds, every Go points at a
  real building, kind of place or panel, a save in the middle keeps the count, the end and the banner, the next Age starts
  again; the ten fixtures load and get a chapter; every mission's title filled in six languages). `check_scripts` 0
  failed; save, oldsave, troops, text, lang, tutorial (Ember, 16 shots, 1651 s on this machine), tidings, content pass.
  97 new texts in six languages, machine-made (no native speaker has read them).
- **Left**: the tab, the Go button and a claim sound (interface; `claim` returns "mission" / "chapter" / "chain" for
  it). (The chapter lines are in each god's own voice since 23 Dec, see the end.) Nothing tells the player when a mission starts by itself
  (a toast or the badge is the interface's choice). In the next Age the chain starts again at chapter 1 with the same
  rewards; a player who finished it early in an Age has nothing more until the next. The bot's `MISSIONS=follow` is a
  stand-in for a player who taps Go; nobody has played the chain by hand.
- **Next Age**: the chain starts again at chapter 1 (the city starts again too, so every goal is true again); the banner
  and the count of Ages (`ages`) stay (`Missions.carry` in `Game.new_season`).
- **Old saves** (`Missions.fix`): a save without missions starts at the last chapter whose Sanctum level (`old`) and
  first need it meets, with nothing paid for the ones before (day 3 fixture -> chapter 5, day 16 -> 7, day 44 -> 8-10).
- **API** (head of missions.gd): `Missions.current(g)` -> {id, index, count, chapter, chapters, chapter_title,
  chapter_text, chapter_end, title, text (how to do it), have, need, done, reward, reward_text, waiting, go};
  `go` is {"to": "city", "building": id} | {"to": "site", "site": "lair" / "node" / "pass" / "shrine" / "ruin" /
  "behemoth" / "gate" / "city" (a rival lord) / "caravan" / "siege" / "vault", "level": lowest that counts} |
  {"to": "panel", "panel": "powers" / "heroes" / "mail" / "season" / "rites", "tab": "saga" / "rites"} | {"to": "world"}.
  `Missions.claim(g)` -> [message, "mission" / "chapter" / "chain"] (["", ""] when nothing is done); `Missions.ready(g)`
  for the badge; `Missions.tick(g)`. Only hookups outside missions.gd: Game (state, save, note, tick, next Age, banner
  colour), `Saga.banner_won`, the Season panel's banner list.

## Missions tab (22 Dec 2026, ux)
Saba: "a mission tab: touched, it takes you to the next mission; done, it rewards you; then, if you have the
requirements, the next one starts". `scripts/ui/mission_card.gd` (`MissionCard`, names Game: scenes only, like Details)
on the rules of `Missions`.
- **The button**: "Missions" in the world map's right-hand column (second, under My city) and in the city's (under
  Research), the column's skin, the banner icon. A thin gold progress bar along its foot (have / need), a red badge
  with "!" that pulses when a mission waits to be claimed, and the need in a word or two when the chain waits ("Day
  15", "Sanctum 12", "All done"). Hidden during the tutorial, like Rites and Mail. Its hold card: chapter, mission
  n of 86, done / need or when it opens, the reward. Column foot measured: world 11 buttons end at y 926 of 1080 (larger text at 16:9:
  926 of 939, the tightest case), city 4 buttons end at 404.
- **The card** (`MissionCard.open(scene)`, a modal over the scene, 900 wide): the chapter strip ("Chapter 3 of 10:
  The Hunt Widens", rites painting, X), the god's line, "Mission 21 of 86", the title (Cinzel, gold), how to do it, a
  progress bar with "have / need" on it, the reward as pictures and numbers (resources, Ichor, Sigils, Relics,
  speed-ups, the champion's portrait, the banner; "Reward and the chapter's gifts" on a chapter's last one) and one
  big button: **Go** while not done, **Claim** when done, **Close** while it waits ("Opens on day 15 of the Age." in amber with the
  lock) or when the Age's chain is over. Android back and the X close it (world: the
  modal's backdrop; city: a new `_modal` / `_modal_parent` like the world map's, back closes the top card first).
- **Go** (`scene.mission_go(go)`; `MissionCard.pending` carries it over a scene change; `MissionCard.went` for probes):
  `city` opens the city with the camera on the building, its card open and a gold glow (the Walls, which have no plot,
  at the wall ring's gate); `site` centres the map on the nearest place of that kind and level that your marches can
  reach (beyond a Pass you hold), not beaten or held yet, opens its panel and glows (`MissionCard.find_site`: lairs at
  the level they fight at now, `Saga.lair_level`; caravans and sieges where `Saga.event_at` puts them; a vault = a
  ruin whose deep vault is open, its panel opens on the vault; a rival lord = a city of another team); none on the
  map: a toast "There is none on the map right now." + the mission's how-to; no lair high enough: the strongest
  there is and a toast that the Tide and Hollow waves raise them; `panel` opens Powers, God & champion, Mail, Season
  or the Rites panel on its tab (rites / saga); `world` the map on the city.
- **Claim**: `Missions.claim`, the claim chime (a chapter: and the Deed cue; the chain: the saga's-end cue), the
  message in a toast and on the card in green, and the card refills at once with the next mission (Go) or its wait.
  A chapter's end gets the victory painting and "Chapter complete!", the next chapter's title over its line, and the
  card glows up once (not with reduced motion).
- **Toasts** (`MissionCard.watch`, once a second in both scenes; the state it last saw is static, so a scene change
  does not repeat one): "Mission done: X. Claim it in Missions." (with the order-done sound) when the running one is
  done, "A new mission: X" when a waiting one starts by itself. A claim that starts the next one says nothing more.
- **Also**: the city's wall ring is tappable (it opens the Walls card: the Walls missions had no way to it);
  `UiKit.BUTTON_ICONS` a two-letter word ("Go") matches only itself, so "God's saga" keeps no icon; the city's toast
  goes to the lane beside a card over the city too.
- **Probe** `tests/probes/missions_ui.gd` (real touches; headless for the sweep, xvfb for shots, BIG=1,
  GODSEED_LANG, SWEEP=0 = shots only): the button in both columns, the columns fit, hold card, hidden in the
  tutorial, the card's title / bar / reward, Go to the Sanctum from the map, the done toast and badge in the city,
  Claim pays 200 Grain and shows the next mission, back closes in both scenes, a chapter's end pays its Sigils and
  shows its strip, the wait (button "Day 5", card text), the toast when it starts, the chain's end; then Go for all
  36 kinds of target in the chain (13 buildings from the city, 23 places and panels from the map, the first across
  the scene change), lairs Lv 9 in the Tide, a caravan that is gone. Sheet `docs/godot_shots/missions_ui_sheet.jpg` (1280x720 en / de, normal and larger;
  2400x1080 en normal and de larger: the 2400x1080 runs take 15-25 min each under lavapipe).
- **Left**: lairs of level 10 exist only in the Tide (days 36-42) or a Hollow wave (the map's lairs go up to 8), so
  "Defeat 3 lairs of level 10 or more" (Ascension, day 40-50) may wait long (design); the 22 new texts (21 + the lair toast) are
  machine-made in six languages; nobody has played the tab on a phone.
- **Producer, 22 Dec:** `a_hunt10` (Ascension, chapter 8) asks for lairs of level 8 or more, not 10: outside the Hollow Tide
  and Hollow waves the map's lairs stop at level 8, so the mission could wait for days. The id is kept for saves.

## Test round 43: the mission chain by hand (22 Dec 2026, qa)
`tests/probes/missions_play.gd` plays the chain as a player does: a real tap on Missions, on Go, on the button that does
the thing, the battle, the march home, Claim (tapped twice), and the app closed at bad moments (about 50 times an Age).
Only what takes days is handed over (resources, Faith, Sigils, XP, a build's time, the days), and battles are won by the
probe. `GODS=ember,umbra FROM=/TO=<mission id> BIG=1 LOW=1 WIDE=1`. `qa43_missions.gd` checks the Age's end.
- **The last mission could not be claimed.** "See the Age to its end" is done the moment the Age ends, and at that moment
  the results card covers the world map with one button, "Begin the next Age", which starts the chain again: the 105
  Ichor, the 8-hour speed-up and the Keeper's road banner were lost, like any mission done and not claimed (a champion of
  chapter 4 or 8). `Missions.settle(g)` pays them: the results card calls it and says it in green, `Game.new_season`
  calls it too. Paid once, also when the app is closed on the card. The card is 1,180 wide so it fits with larger text.
- **Lairs of level 9** (`t_hunt9`) exist only in the Hollow Tide and Hollow waves (the map has one lair of level 8 and none
  above). A player who came to it after day 42, or an old save of day 44, waited for a wave in the right sector. Outside
  the Tide the mission now asks for level 8 (`Missions._lair_lv`: title, count and Go).
- **A besieged Pass shut its own way.** `Saga` tells of a siege's start with the `site_lost` signal, and the open world map
  took it for a loss: "Outer Pass lost. Besieged by: ...", and no march could go through until the map was opened again,
  not even to missions beyond it. Now a place you still hold stays open and the toast says it is besieged (`pass_probe`).
- **Fields that grew back were empty.** A field's harvest was filled only as the world map opened, so one that grew back
  under an open map (2 minutes after it was emptied) stood there with "0 grain left", and gatherers came home with
  nothing; Go for "Bring home 10,000 resources" led to such a field. It is filled as it grows back (`save_probe`).
- **"Take N Gates"** with all six held had nothing left to take until a rival stormed one: it is done then
  (`Missions._have`), and Go also offers the Heart, which counts, once you hold 2 Gates.
- **Go while the map leaves for a battle** ran on a scene already out of the tree (two script errors in a monkey run): dropped.
- **The first mission says so**: "A new mission: ..." as the tutorial ends (`MissionCard.watch`).
- **Siege letters**: each alliance leader's lines take their own turn, so two sieges by one of them on a day no longer read
  word for word the same (`saga_ages` found it).
- **Played**: Ember, Umbra (20:9, larger text, low graphics), Tide, Verdant and Aurum, all 86 missions each by hand and 9
  of the next Age, about 106 checks each, the app closed about 50 times an Age, nothing lost or paid twice;
  `SAVE=day16.dat` and `day44.dat` go on from the chapter they get.
- **Note for probes**: headless runs have a square 1920x1920 screen whatever `--resolution` says; set `root.size`.

## Rules and numbers re-measured, round 43 (23 Dec 2026, design)
- **A chief stood up again every few minutes** (fixed): a lair fills up 150 s after it is beaten, and its named chief was
  back with it all day, each time for 2 Sigils, 4 Relics and 5 Ichor: an hour at one lair paid more Ichor than a day's
  five Rites (50). A chief beaten today stays down until tomorrow (`saga.chief_down` {site: day}, `HollowKin.fallen`; the
  panel, hold card and battle all read it through `HollowKin.chief`). The bot now beats about 9 chiefs an Age (6-10, was 11-19),
  so the Deed for 10 comes early in the second Age for a player who does not look for them.
- **The moneylender** (fixed): a tiding whose answer comes back is only offered while that return can come, wait its day
  and run out before the Age is decided (`Tidings._can`): the loan up to day 50, the 2-day ones up to day 51.
- **A map tiding while its event is on** (fixed): it is not drawn then; if the event has come between the letter and the
  answer, the letter says that nothing new comes (`Tidings.SPAWN_BUSY`) instead of "find it on the world map"; the
  captain's maps wait until the road is free.
- **Ember's day-33 vow** reads "now Exalted", not "3 of 4". **Umbra's tidings vow** asks for 52 (was 55): 26 simulated Ages
  brought 53-57 tidings to answer, 11 of them fewer than 55, so luck and not the player decided it (5 of 5 kept since).
- **`rewards_probe.gd`** (new): five gods at five days of an Age, rich and poor, 300 random steps each (15,000 in all:
  tidings, Rites, events, saga rows, letters, missions, truces, builds, speed-ups, Ichor, stars, gear, powers, battles):
  no stock below zero, nothing paid twice; the four fixes above; what a mission pays against a Rite of its day.
- **Mission rewards**: a mission pays 200-1,000 Grain where a Rite of that day pays 540-3,619, and at most the
  Faith and Ichor of a Rite; a chapter's end about a fifth of the Rite of the Day's Grain. First hour (`FIRST_HOUR=1 CITY=1 WAIT=120`,
  `MISSIONS=0|claim|follow`): 16-17 missions, Sanctum 6 with or without them, longest wait 3:55 with every builder busy
  (as before). A player who spends every Ichor and speed-up at once (`SPEND=1`, new) ends the hour at Sanctum 7 with 11
  more building levels: Faith still holds the next stage.
- **Real battles**, `gods_probe` (3 runs a row, 8 for Ember's and Tide's Aspects; `ONLY=kin` is new):
  - Bodies +0.28 to +0.35 at Awakened (none +0.01), +0.50 to +0.53 at Ascendant (none +0.33). Champions +0.20 (Ysra) to
    +0.44 (Seraphine), none +0.01. Elites +0.30 to +0.37 (none +0.29). Aspects from -0.02 to +0.09 against none, map ones
    +0.00; Tide: Undertow +0.58, Maelstrom +0.53, Deepcrown +0.57, Skyrender +0.60 (none +0.51). Powers with a battle
    effect +0.41 to +0.48 (map ones +0.33). No trap, no only pick; differences under 0.1 are noise.
  - Chiefs and broods, no god or champion: 24 tier 2 troops (a third of a day-6 march) beat a level 7 lair under every
    chief (+0.39 to +0.73) and brood; at level 9 (a Hollow wave on top) they lose to a Hollow Knight chief (-0.19) and are
    even with a Dreamweaver (+0.03). 48 tier 2, 24 and 48 tier 3 win every one, up to level 11 (lowest +0.28).
  - A Gate and the Heart: tier 3 march -0.22 / -0.30, tier 4 +0.63, tier 5 +0.85. `balance_probe`: the triangle and equal
    cost tiers hold from both sides, every lair of levels 1-11 won with 21-30 of 30 left, the Behemoth with 7 of 34.
- **Pacing** (`pacing_sim` STEP=20, five gods, attentive): no drift. Everything merged, bot only claiming missions, seeds 1-3:
  Ascendant day 33-35, Sanctum 25 after 49.3-54.7 days (mean 50.9; seed 1 day for day as in "Missions"), 9 of 15 Ages
  won. Bot following missions, seeds 1 and 3: Ascendant 34-35, Sanctum 25 after 51.0-55.5 days (mean 53.0), all 86 missions
  each time, 7 of 10 won. With this round's fixes, only claiming, seeds 1 and 4-8: Ascendant 33-34, Sanctum 25 after
  48.8-53.0 days (mean 51.0), 18 of 30 won (Ember 3 of 6, Tide 4, Verdant 2, Umbra 5, Aurum 4); 35 of 60 were won on
  22 Dec. The seed decides more than the god: seed 6 lost all five, seed 1 won all five.
- **Seen, not changed** (settled since, see "The Behemoth once a day, lairs and lords"): a rival lord beaten also counts as a "Hollow lair" for Rites, missions and Ember's vow of 250
  lairs (`finish_battle` notes "hunt" for anything but Passes and shrines); the bot beats about 275 lairs and 250 lords an
  Age, so counting right would leave that vow just in reach, and Rites, events and pacing would need measuring again. The Behemoth's lair fills up
  every 7.5 minutes all day: at Ascendant 21 Relics and 17 Sigils a kill, for whoever camps there.

## Interface round 43 (22-23 Dec 2026, ux)
Every screen walked in pictures and by measure (`lang_shots.gd`, `ux43.gd`). What was wrong and is fixed:
- **Android back and cards**: `UiKit.back_closes_card(tree)` closes the topmost modal card, whoever opened it (every
  `UiKit.modal` backdrop is in the group `UiKit.CARDS`). Title, city and world map ask it first. Before, back on the
  title's Settings or "a new realm?" closed the game, and with the speed-up card open it closed the panel under the card.
  Back also skips the opening, lets go of an aimed Fire Burst and leaves a battle that is over (it never retreats).
- **Walls**: `city_view._on_built` returned early for them (they have no plot), so raising the Walls never made the ring
  higher, gave no sound or toast and left the open card on the old level. The ring now also has a name plaque over the
  gatehouse (`_walls_name`, `CityOverlay.walls`), so a player can see it is a building.
- **Siege and tier 5 prices** (four resources) pushed the city panel wider than its place, under the right-hand buttons and
  the toast: `_price` picks letters and pictures that fit the column.
- **Toasts in the lane**: the lane is as wide as the room left of what is open (`UiKit.lane_free`, up to 520), a text of
  more than one line stands on the square panel (the plaque's pointed ends grow with its height and ran through the
  words), a text that would take more than three lines there goes in one line over the top bar, and a toast is placed
  again when something wider opens.
- **Mission card**: "Chapter 1 of 10" stands small over the chapter's title; the title alone fits before the X.
- **Academy** without scrolling at 16:9 with larger text: letters go down a step (to 16 at least) until it fits.
- **Names cut in English** ("Longbo...", "Ember Sa..." in the march list): `UiKit.shrink` / `fit` work in every language.
- The attack line has its plaque and goes under the god's subtitle when they would meet; the Hall of Law's card has the
  gods' painting like the other domain buildings.
- **Probes**: `ux43.gd` (real taps: every building opens, every button of the world's column answers, X and back close every
  panel, toasts, chapter titles, the Academy); `lang_shots.gd` also looks at every mission, the Saga tabs and toasts, and
  reports text out of its panel, words under an X, buttons too small or on one another, and panels that scroll
  (`SIZE=1280x720`). Sheet: `docs/godot_shots/ux_r43_sheet.jpg`.

## Look round 43 (23 Dec 2026, technical artist)
The whole game looked at in pictures on High and Low; what was broken is fixed in scripts and shaders (no new pictures
or models, 0 credits). Sheet: `docs/godot_shots/art_r43_sheet.jpg` (before left, after right).
- **World**: the three river bridges stopped in the water: `WorldMap._bridge_span` goes out from the crossing to both
  banks, turns up to 30 degrees off the road and stretches the bridge; no tree within 11 m of one. River banks showed
  rows of yellow sand teeth (`WorldGen._weights`; not in the terrain cache). The Heart's four loose brown stairs led to
  a bare wall: two flights now carry on the Sanctum model's own two stairs. Snowy pines had bare green tips
  (`tree.gdshader` `top_y`).
- **City**: houses stood in each other's walls and in the yards (`CityView._spread` pushes the 28 apart). The Forge, its
  Grand model and the Grand Great Forge had their smoke modelled as solid grey funnels: `_cut_smoke` (`SOLID_SMOKE`)
  presses it flat onto the chimney and the game's smoke rises there. House smoke rises from the chimney, not the roof.
- **Aspect parts** (`GodLook`): Aurum's sun disc swallowed the head ("z" in `PARTS`), the crown and wings of the
  Leviathan and Tempest hung in the air (`FLOAT_FIT`), the Huntmother's wreath floated over her muzzle, two wing models
  had a loose scrap by the god's feet ("cut").
- **Battle**: the vault and the Last Night were so dark that your own troops were black shapes: more ambient light and
  moon, less fog, the vault's floor, walls and spires in grey rock (`MapProps.spires(..., tex)`), a high light over the
  door. The caravan road has worn, faded edges (`SagaScene._strip`). Unit rings are deep colours on snow
  (`Unit.ring_deep`) and fog no longer greys any ground ring (`UiSkin.decal_mat`).
- **Chiefs' crowns** (`ChiefLook._find_head`): the seat is measured on the mesh (the top of what the head bone carries, or
  of the model's middle between the wings), so it sits on the head of all five kinds.
- **gate3's siege mark was never missing**: the probe took its picture 0.4 s after the siege began and `SagaLook` looks
  twice a second. `art39_shots.gd` now waits 0.8 s.
- **Probes**: new `art43_look.gd` (free camera on the map; `SET=bridges` measures the bridges, headless), `parts_shots.gd`
  `ZOOM=1` (head pieces close).
- **Not done**: a house or oak can still hide part of a yard at the closest zoom; Grand buildings are brighter than their
  neighbours at level 25; no phone measured.

## Motion re-check, round 43 (23 Dec 2026, animator)
Sheet: `docs/godot_shots/anim_r43_sheet.jpg`. New probes: `loop_probe.gd` (headless, pass/fail: every unit stands 40 s
and walks 12 s without stopping, strikes at `hit_time` and is free when its clip ends), `villager_film.gd` (facing,
turning, foot slip; pass/fail), `march_film.gd` (a march close up), `grip_shots.gd` (hand on the staff). `battle_film.gd`
takes `CHIEF=HollowKnight` and `STAGE`.
- **Frozen bodies**: a rigged unit's "Walk" and its preset "walk" are one clip under two names, and the second name
  switched the loop off again: 61 of 77 units stopped after one cycle (2.3 s of walking, 15 s of standing) and glided.
  `Unit._ready` now sets loops last. `loop_probe` on the old code: 120 failed, now 0.
- **Beasts**: Attack and Hit are clips of their own (they end, the walk cycle does not). The Huntmother, Stonegrub and
  Ashmaw (clips that run backwards) stayed locked 2.85 s after a blow instead of 1.16, so they struck less often than
  their stats say. Measured after: Huntmother +0.32 / +0.50 (was +0.28 / +0.50), Stonegrub chiefs' lairs 0 to 0.09
  harder (all still won 3/3). The Drowned Choir's "march" is one slow turn, not a cycle: it plays there and back.
- **Marches** (`Unit.travel`): on the world map (6 m/s, bodies x1.35) those on foot use their run (3.4-4.1 m/s at 1x);
  horses follow the ground up to 3.3x. The Militia and the Slinger have no run: 2.6x, they still slide about half.
  The march buttons' time left now counts the march's own speed (a scout goes 2.5x).
- **Siege Towers and Titan Engines** were built 90 degrees off: they rolled and shot sideways ("turn" in UnitDefs;
  the turn sits inside the model node). The Titan's stone leaves the cannon's mouth.
- **Sizes**: staves, spears and scythes follow the bearer's size every frame (the Ascendant city god held a 2 m scythe).
- **The dead**: engines fall on their side (`_fall_over`, resting on their own points); wide beasts slump
  (`RiggedUnit.SLUMP`); the whole body sinks away, however tall.
- **Staffs**: `GripPose` closes the fingers round it (Benedikt, Toma, Silas, Oona; not Nerys, her sash is skinned to
  her fingers).
- **City and map**: the villagers' model faces +X, they walked sideways; steps match their pace, they turn round in
  0.8 s. Bosses shown on the map with only a walk cycle breathe instead of treading on the spot (`RiggedUnit.stand`).
- **God parts**: the Dawnbringer sun disc sits behind the head (it swallowed it); the Endless Night wings lose a loose
  lump ("z", "cut" in GodLook.PARTS).
- Left: the Titan Engine and engine wheels do not move their legs / turn (one-piece models); Knights' and Outriders'
  horses slide a little on the world map; bodies that used to freeze now animate all the time (not timed on a phone).

## Sound re-check, round 43 (23 Dec 2026, sound designer)
Nobody listened: levels, times and counts are measured, words are checked by speech recognition. No new audio files, no
credits. New probe `sound_moments.gd` (real time, no --fixed-fps; pass/fail: attacks against their sounds, music and beds
per scene, retreat, missions, city works, a new stage, the volume settings on disk).
- **Attacks were heard before they were seen**: the whoosh, twang or throw started with the clip, up to 1.24 s before
  the sword landed or the arrow left. `Sfx.MOMENT` holds where in each file its moment is; `Unit._sound_event` starts the
  sound that long before `hit_time` (or further into the file when the motion is quicker: the catapult's arm is up after
  0.22 s, its file throws after 1 s). 77 fighters now at most 0.01 s off. **A new attack sound needs its MOMENT.** The
  sounds of the hit itself were already right (they come with the damage). Troops on foot have no footsteps; horses
  sound when ordered. (Footsteps since round 45.)
- **After a retreat** the roar of the fight stayed under the world map for the rest of the visit, and a boss's roar,
  horn or the god's win line could still come: `Battlefield._exit_tree` -> `Sfx.leave_battle`; late sounds are methods of
  their scene, not lambdas (a lambda without `self` outlives it). A god's line stops at the title.
- **Silent moments that now sound**: a waiting mission that starts by itself (`saga_step`); in the city, a god who grows
  when the Sanctum is done (chime, toast, his stage line with a subtitle: `SfxBus.stage_line`) and research done; on the
  map, a building or research done (chime and toast); Go with no such place on the map (refusal). Signal
  `Game.researched`. Tapping the Walls sounds of stone.
- **Doubled**: a chapter's and the chain's end played the claim chime and the horn at once; now the horn alone (`soft`,
  which also gives way to `stage_up`).
- **How busy a battle sounds**: 6.4 sounds a second, 13 voices (the notes of 17-18 Dec) is right. The 2.9-3.8 with 16 of
  22 Dec came from a busy machine: with 20 busy processes beside it the same battle gives 5.6 with 15 voices at 13
  frames a second, with 50 it gives 0.6. `sound_probe` now prints the frame rate and the battle's own clock and says when
  the numbers cannot be used. `BIG=1` 7.9 a second, 15 voices. Mix -19.6 / -19.5 LUFS, peak -4.8 / -3.9 dB: no clipping.
- **Voices**: all 185 files transcribed offline (sherpa-onnx, Whisper base.en, free): 178 of 180 lines match their
  subtitle at 0.89 or more (letters), the other two (`ember_march`, `ember_stage1`) are the same words growled; the five
  intro lines are word for word. Every line has a file and every file its text.
- **Levels**: `levels.py` run over all 305 files writes the same table: everything is on its target.
- Left: `music/world.ogg` (title, intro) has a tiny tick at its loop, every 150 s: the last 2 ms are 8 dB louder above
  6 kHz than anything near (a 10 ms crossfade in the file would remove it). The other 16 loops: at the seam no louder than
  their own surroundings, `theme_verdant` a trace at -50 dB. A stage reached in the city still has no card with the
  Aspect hint (the map has one). The end of training makes no sound (it comes troop by troop).

## Words round 43: missions, plurals, instructions against the rules (23 Dec 2026, writer)
Every how-to of the 86 missions, the chapter lines, the card and toasts, building, power, Aspect, talent, event, Rite and
hold-card texts, tutorial, Codex and the 50 deeper-oath letters read against the code (`Game`, `Saga`, `Missions`, `WorldGen`).
- **A mission's how-to is filled from the rules** (`Missions._text`): days, hours, levels and prices come from the constants
  (`Season.OUTER_PASS_DAY`, `Saga.MAP_FROM / CARAVAN_SECS / WAR_DAY / SIEGE_SECS / VAULT_UP`, `Game.CITY_RESPAWN / RANK_COST`), the
  Sanctum's text shows its limit now, a building not built yet says Build, Walls say how to tap them.
- **Instructions that were wrong**: a deep vault "from Exalted" (any stage: champion at home, once a day); "send your champion
  with a march" (there is no switch: the lead goes with any attack while at home); lairs of level 3 "beyond the Passes" (the Outer Wilds
  have them); a shrine is asked for before an Inner Pass, and now says one must be taken first; "their road is marked" (a caravan stands at
  a field for 6 hours); "march on the siege camp" (tap the besieged place); stars and gear are behind Train champion;
  "Take N Gates or the Heart" read as if the Heart alone were enough (it counts as one; War Orders and two saga steps too); the
  Hospital heals while you are away too; the vow mission did not say what the vow is; the last one says where it is paid.
- **Lairs of level 8 and 9**: the text says that rival lords and Behemoths of that level count (they do: `Game.note("hunt")`), and so does the
  toast when none is on the map. The Age of Storms turns the map's only lair of level 8 into a ruin.
- **Other texts against the code**: a Hollow wave's lair panel said "half as much loot again" for an Age's own waves
  (x1.75, x2, x2.5) and did not name the brood or chief that fights there; caravans pay "at least"; the Age of Plenty's, Edict's,
  Wildbloom's and Forager's "gathering speed" is an amount (gatherers carry more, the clock does not change); Hunter's and
  War Rite points (lords, Gates, caravans and sieges score too); Ichor and Faith also come from missions; Market, Rally Hall, Embassy and
  Hall of Law "wait for alliances" while three alliances write to you: "no other Keeper is your ally"; a chapter's
  champion you already have names its 20 Sigils in the reward line.
- **One and many**: `Lang.MANY` beside `Lang.ONE` ("20 Slingers", Outriders, Rams, Ember Saplings, Sunguard Phalanxes), "Pantheon of 1 god", "1 troop at home",
  "within 1 hour", "1 speed-up (8 hours)" (was "1 x 8 hours speed-up"), "Build the Archery Range" (was "Build a").
- **Check**: `text_probe` (each how-to filled, 175 letters at most, for five gods; lairs of the asked level in every Age; a lord counts; plurals of every
  troop and Hollow), `lang_probe`, `missions_probe` (no unfilled value in six languages). 66 texts new or changed, translated in six languages by machine.
- **Seen, not changed**: Go for "lairs of level 8" in the Age of Storms opens a level 7 lair, and Go for "Take a shrine" one behind a closed Inner
  Pass (the mission after it asks for the Pass). At 1280x720 with larger text the English talents panel scrolls by 24 px.
- **Producer, 23 Dec**: `audio/music/world.ogg` had a faint tick at its loop; its last 10 ms are now faded into its first (jump at the seam 0.102 -> 0.022, level unchanged).

## Languages round 43: every text since 18 Dec read as a translator (23 Dec 2026, localization)
All 810 texts that came after 18 Dec read against the English in de, fr, es, it, pt_BR and pl; of the 1,876 older ones the terms
by search in all of them and about 310 read. Still **machine-made: no native speaker has read any of it.**
- **English left over in every language, now fixed**: the tutorial's hint "Open the Barracks and train 5 Militia." (its number was filled in
  before the translation: `Tutorial.line` uses `Lang.f`), and the price in a truce letter ("300 timber": `Saga._cost_k` keeps it with
  `Lang.k`; letters already in a save stay as they are).
- **Names that did not match the Codex and the map**: Ashmaw, Anvilhold, the Iron Covenant ("Eiserner Bund", "Alliance de Fer"), the
  Thornbound, the Husks, the Hollow Knights, the Drowned Moon, Overgrowth, the Age of Plenty / Storms, the Marshal (a woman).
- **One word per thing**: oath and vow kept apart (Eid / Gelübde, serment / vœu; Polish vows are "ślubowanie", they were "ślub", a wedding),
  tiding, alliance, rival lord, deep vault, siege, loot, Behemoth. All in `lang/glossary.md`.
- **Missions**: a button named in a how-to stands in quotation marks with the button's own words, "Claim" is the word on the button.
- **Grammar round names and numbers**: alliances in the tidings take their case or article; the chief line of a lair no longer needs a
  gender or a case; Polish counts stand in the sentence ("przez 3 godziny", was "przez tyle godzin: 3") and prices are genitive
  ("300 drewna"; `%d %s` is a text now, in `words.txt`); land lost needs no gender in fr, es, it, pt_BR.
- **Address**: French said "vous" to the player on the defence and mission cards; Polish guessed that the player is a man in 8 lines.
- **No-break spaces**: `lang.py` ties "5 %" (de, fr, es) and the French " :", " !", " ?", " ;", "« »" when it writes the files: no line starts with a sign.
- **Fit**: the known 7 px in the French lair panel was the god's body ("Marche-fournaise", now "Marche-four"). `lang_shots.gd` also opens
  every tiding with its priced answers, its row in Mail, and each god's vows.
- **Seen, not changed**: tiding answers are infinitives in `tidings_more.gd` and imperatives in `tidings.gd` in the Romance languages and German;
  a long answer with its price falls back to the body font beside the Cinzel one.

## Interface round 43, the leftovers (23 Dec 2026, ux)
Probe `tests/probes/ux2_43.gd` (`GODSEED_LANG`, `BIG=1`, `SIZE=1280x720`, headless too); sheet `docs/godot_shots/ux2_r43_sheet.jpg`.
- **Nothing on a panel's title or X.** While a panel begins above `UiKit.CHIPS_FOOT`, the lines of the left column (powers and
  the Wounded god, the attack, the city's status) keep to the room beside it: `UiKit.chip` breaks them on the square panel.
  With three marches or more the attack says only who and when, and the powers' line waits until the panel closes.
  The god's subtitle asks the scene `subtitle_bar()`: while a panel or card reaches up to it, it stands in the right half of
  the top bar (22 down to 15 px, two lines at most), else under the bar, no wider than the room between the columns.
  `Sfx._process` moves it when a panel opens or closes under it. A time in those lines never breaks ("2 h 30 min":
  `WorldOverlay.clock_nb`). The march list gives its room back when marches come home (it went on taking taps).
- **Chapter 6: the Inner Pass, then the shrine** behind it (day 15 is the need of the Pass now). State is kept by id; saves
  without `old6` are from the old order: a shrine not taken yet asks for the Pass first; a shrine that is done can still be claimed
  and the Pass follows; a realm at the Pass goes on to `w_sanctum14`. Each is paid once (`Missions._next`; `missions_probe`, 7 saves).
- **Lairs asked for are lairs there are**: `Saga.top_lair(age)` (7 in the Age of Storms, 8 elsewhere; +2 in the Tide) caps
  the level in the title, the count and Go.
- **A new stage in the city** shows the map's card (`StageCard`, one script for both), without a second subtitle; the "built" line
  no longer starts just before the stage line.
- **Training ends** with one message for the whole queue: `Game.training_done` when the queue runs dry; troops by name, or how many
  for three kinds and more; the "train" sound. It waits for the message on the screen; not in the first lessons, and what ended
  while you were away is only on the welcome-back card. In a battle nothing is said.
- **Toasts** that would be three lines in a lane under about 370 wide go over the top bar; English talents use 18 px on narrow panels.

## Final gate, round 43 (23 Dec 2026, qa)
The nine roles' changes played together before main. New: `frame_probe.gd` (ms a frame in a big battle, on the map with
four marches and in a full city; marches on the screen must move: pass/fail), `battle_kinds.gd` (a picture of every kind
of battle with its HUD, and a march at three zooms). `missions_play.gd` takes `SEASON=3` (starts in the Age of Storms).
- **What endless animation costs** (against 8cf61b4, headless, the game's own work, best medians of three runs): 48
  bodies in a battle +0.2 to +0.5 ms (about 5-10%), a full city nothing, four marches on the map +0.7 ms (+45%), seen
  from any height. Draw calls and triangles are the same (battle 267-276, map 264-340, city 157-196).
- **Marches nobody sees stand still** (`MarchView._spare`): the squad is not processed while the camera does not see it
  (16 m margin), and from more than 110 m away (a soldier is a few pixels) it is animated every third frame, the marches
  taking turns. Whole map 1.3-1.4 ms a frame, no more than before the round (1.4-1.6); close to one march +0.4 ms.
- **A toast on the god's words**: with a tall panel or a card open both the subtitle and a long toast went to the top bar,
  one over the other (the Age's results: "Outer Pass lost..." half covered). The toast now stands left of the words, in
  smaller letters if it must, whoever came first (`UiKit.bar_subtitle`, checked in `ux2_43`).
- **Saves in the middle of the old "Take a shrine" / "Take an Inner Pass"** (`r42_w_shrine*.dat`, written by 8cf61b4):
  each of the two missions is paid once and the chain goes on, for a shrine open, a shrine done, a Pass open, a Pass done.
- **Larger text**: Polish prices under the champions ("20 Pieczęci") were cut by 5 px, and two god cards of the English
  "Choose your god" ran 4 px over their foot. `lang_shots BIG=1`: 0 do not fit in all seven languages.
- **Probe faults, mended**: `qa38_mailbox` still judged the list of before 21 Dec (letters that wait for an answer stand
  first since); `ux39_shots` and `ux2_43` ran on headless Godot's square screen; `tutorial_probe`, `ruin_probe` and
  `units_probe` tried to save pictures without a screen (script errors that were not the game's).
- `text_hunt` says FAIL as on 8cf61b4: the known leftover after Larger text is turned on (see "Test round on day two").

## The Behemoth once a day, lairs and lords (23 Dec 2026, design)
- **The Behemoth in the Heartlands is beaten once a day** (`Game.behemoth_down`, `to_tomorrow`): its lair filled up again
  every 7.5 minutes, so whoever camped there took 21 Relics and 17 Sigils a time. The site's state keeps the day it fell
  (`down_day`); it stands up when the game's day turns (the day the Rites go by), with the app closed, away for days or in
  the next Age too. A battle won after midnight counts for the new day. A battle closed in the middle and opened on
  another day goes on against the Behemoth it began with (it was missing before, so the fight was half won). A second
  march under way when it falls turns back on arrival, unless the day has turned by then. No rival lord ever attacks it.
- **What says so**: the panel ("Slain for today. The next Behemoth rises here tomorrow, in 5h 12m."), the hold card, the
  map label, a grey dot on the minimap, the mission "Slay a Behemoth", the god's saga step that asks for one, a toast for a
  march that comes too late. The empty lair stays on the map. An open panel turns with the day, and so does the Behemoth
  on the map. Go leads to a wandering Behemoth when there is one, else to the lair, whose panel says when it is back.
- **Apart from it**: wandering Behemoths (every 40 h, and the Age events and tidings that call one) neither wait for it nor
  use it up, and count as Behemoths for every goal; their panel now shows their loot. The one with day 42's horde is a
  defence and counts as no kill.
- **One kill pays three times as much** (`BEHEMOTH_PRIZE` 3: 51 Sigils, 63 Relics, 5,739 Faith for an Ascendant; the weekend's
  Raid half as much again). The attentive bot beat it on 24-28 days of an Age, 3.2 times on each: 80 kills, 1,663 Sigils,
  2,048 Relics, 148k Faith. Now 25 kills, 1,587 Sigils, 1,969 Relics, 141k Faith. The wandering one pays as before.
- **Goals that count Behemoths**, with what a day-by-day player can reach: mission 1 (at most a day's wait), saga steps 1 or 2
  (two days), the Deed 10 over all Ages (25 and 21 wanderers in one), the oaths 6 and 9 "lairs of level 8 or more, or
  Behemoths" (one a day and a level 8 lair every 150 s; in the Age of Storms, whose lairs stop at 7 outside the Tide and
  waves, about 1.5 Behemoths a day: 4-6 days). No Rite, War Order, Labour, vow or weekly goal asks for one, so none can be
  drawn that cannot be done.
- **A Hollow lair is a lair** (`Saga.is_lair`): lairs of the map and Behemoths (in their lair or wandering). Rival lords,
  ruins, Gates, the Heart, caravans, sieges and vaults counted too (event "hunt"). The weekly events' "every battle you win"
  is its own event now, "battle", with the same points. The Deed Hollowbane also counts Behemoths.
- **Goals eased to match**: the Rite asks for 3 to 5 lairs (was 3 to 7), the War Order 5 (8), the Labour 12 to 36 a week (20 to
  60). Ember's vow stays at 250: the bot, which goes for the lairs its Rites ask for, beats 421-468 an Age, and a sloppy one
  434. All Rites, Labours and Orders for lairs met by the attentive bot (56 of 56, 4 of 4, 13 of 13 in every Age); sloppy
  53 of 56, 3 of 4, 13 of 13 (before 53, 4, 13).
- **Old saves**: a Behemoth down on the old clock stands again; what was counted stays; a Rite, Order or Labour drawn under the
  old rules asks for no more than one drawn now (`Saga.ease_hunts`). Two such saves are in `tests/fixtures/saves` (`r43_*`).
- **Pacing** (`pacing_sim` STEP=20, attentive, only claiming missions, five gods). Old rules on seeds 1, 4, 5 (15 Ages): Ascendant
  day 33.7, Sanctum 25 after 50.8 days, 5,145 Sigils and 7,606 Relics an Age, 12 won; with round 43's run of the same rules
  (seeds 1 and 4-8) 18 of 30. New rules, seeds 1 and 4-8 (30 Ages): Ascendant day 34.9 (34-37), Sanctum 25 after 50.5
  days (48.6-55.0), 5,216 Sigils (+1%), 7,902 Relics (+4%), **15 of 30 won**: Ember 3 of 6, Tide 1, Verdant 3, Umbra 5, Aurum 3
  (Dominion against the best rival 1.05, 0.95, 0.94, 1.06, 0.95). Tide won 4 of 6 before, so it was
  played on seeds 1-12: 5 of 12 (0.99 of the best rival's Dominion); on the nine of them run under both rules 5 against 7 won.
  Who wears the Crown (15,000) decides most of them: a small step down at most, to be watched. The bot goes for
  lairs first while a Rite, Order or Labour asks for them: 190 lords an Age (was 248), 375-421 lairs (277). Sloppy
  (`SKILL=0`, one Age each of Ember and Umbra): Ascendant day 38 (37), 3,877 Sigils (4,092), 6,218 Relics (6,209).
- **Tests**: `behemoth_probe.gd` (new, 96 checks: all of the above; `ONLY=shots`, `SHOT_DIR`), `lang_shots` has the panel with
  it down. `pacing_sim` prints `KIND` / `DAYS` (what each kind of battle paid, on which days), `EARNED` (Sigils, Relics, Ichor)
  and `GOALS` (Rites, Labours and Orders for lairs met); its calendar begins on a Saturday, not a Wednesday as it said.

## Chapter lines in each god's voice (23 Dec 2026, writer)
The line that opens each of the 10 mission chapters was one text for all five gods. Now each god has its own: 50 lines in
`Lore.GOD_VOICE`, keys `chapter1`-`chapter10`, for `audio/voice/<domain>_chapter<N>.ogg` (`SfxBus.god(domain, "chapterN")`).
- **To be recorded: 5,171 characters (5,694 with the audio tags)**; Ember 970, Tide 1,044, Verdant 1,071, Umbra 1,050, Aurum 1,036
  (with tags 1,070 / 1,158 / 1,169 / 1,158 / 1,139). 60-130 characters a line, one tag at the start of each. Chapters 1-3 are
  whispered (Seed, Sapling), chapter 4 is soft (Kharzul growls), then the god's full voice; Nocthis whispers when he likes.
- **On the card**: `Missions.current(g)["chapter_text"]` is the running god's line in quotes, translated, without tags
  (`Lore.chapter_line`; "" for a god or chapter without one). The ten shared lines and their translations are gone.
- **True whenever the chapter opens**: a player who is fast stands in chapter 6 before day 15, in chapter 8 before the Tide and in
  chapter 9 before the Gates open, a slow one or an old save after it. So no line says that Gates or shrines "are open" or that the
  Hollow come now (the old ones did), no line names a day, a body, an Aspect or a stage reached, and chapter 10 leaves the Age undecided.
- **Languages**: de, fr, es, it, pt_BR, pl, machine-made like the rest (longest: French, Merrowen's chapter 2, 150 characters).
- **Until the recordings are in** `rites_probe` ("god voices complete") and `text_probe` ("no recording: ...", 50 lines) fail on exactly
  these 50 files; nothing was switched off. Playback is not wired. For it: `Sfx.voice` shows a subtitle, and the mission
  card already shows the words (the stage card has the same case and its lines go without one).
- **Checked**: `missions_probe` (50 different lines, length, no tags, seven languages), new `chapters_shots.gd` (every mission and
  chapter's end for every god: card and button on the screen, the line whole).

## Chapter lines recorded (23 Dec 2026, sound designer)
Nobody has listened: words checked by speech recognition, levels measured, moments counted by probe.
- **44 of the 50 lines are recorded** (ElevenLabs v4, the gods' voices, default settings, one take each, none repeated):
  chapters 1-8 for all five gods and chapter 9 for all but Sylvara. The round's cap was 2,500 credits, all 50 cost about 2,857
  (half a credit a character, tags counted); 2,497 were spent. **Still to record, about 360 credits**: `verdant_chapter9` and
  `chapter10` of every god. Until then those are read on the card, not heard, and `rites_probe` ("god voices complete") and
  `text_probe` ("no recording") fail on exactly these six. Ids in `tools/audio/source/elevenlabs.json` (`chapters_23dec`).
- **To add them**: save the takes as `voice__<domain>_chapter<N>.mp3`, `python3 tools/audio/process_new.py <folder>` (new kind
  `voice__`: silence cut, -16 LUFS, whispers -19, sharp consonants held by at most 4 dB), `levels.py`, import. Nothing in the
  code changes. The `.import` files of audio are ignored by git.
- **Words**: sherpa-onnx, Whisper base.en, on the finished files: 0.967-1.000 letters alike, no line cut or missing words; what
  differs is spelling or a word heard alike ("goal" for coal, "god hours" for guard ours). 6.0-9.8 s long.
- **Levels** after `SoundLevels.GAIN`: 16 whispers -19.0 LUFS (chapters 1-3, Nocthis also 7; `measure.WHISPER`), the 28 others -17.0 to
  -16.0, peaks at most +2 dB before the limiter, like the other lines.
- **When he speaks**: the first time the mission card shows a chapter: 2 s after a chapter's claim (the horn is 1.7 s), 0.6 s after
  the card opens otherwise. Once per chapter per Age: `Game.missions["said"]`, the last chapter spoken, set as the line begins (with
  the sound off too). `Sfx.chapter` waits while another god line sounds; if there is no quiet moment in 20 s, the line is left for
  the card's next opening. Never in the tutorial. Small talk (idle, greeting, built) does not cut it, a raid or a stage line does.
- **Card closed, scene changed**: he goes on, between city and map too, and the subtitle comes (not for the last second); with
  the card open there is none. A battle or the title stops him. Volume, mute and the ducked music as for every line.
- **Old saves** without `said`: in the middle of a chapter that chapter stays silent; on its first mission it is spoken once.
- **On the card**: a small horn stands before the words when there is a recording; a tap on them plays the line again (`LineRow`,
  hold text in six languages). Chapter 1 stays in the base pack (`packs.py`, `Packs.KEEP_GLOBS`): it comes before the extra pack.
- **Checked**: `sound_moments` has a chapter part (`ONLY=chapters` runs it alone); `missions_probe` checks `said` for old saves.
  One early run lost the line on the way from the map to the city; 18 later runs with a check there did not, cause not found.
  `sound_moments` once counted two chimes in one moment on the map (a research sound and a vow letter by chance), not in two reruns.

## Runs for the Militia and the Slinger, footsteps (23 Dec 2026, animator)
Nobody listened to the new sounds: levels, counts and times are measured. No credits spent. Sheet:
`docs/godot_shots/anim_r45_sheet.jpg`.
- **The two runs** (`AN_Militia_Run`, `AN_Slinger_Run`, 0.63 s, one gait cycle): the Tripo preset "run" of the rigged troops
  retargeted to the two hand-made skeletons by `tools/blender/build_runs.py` (bpy 5.3) and added to `Militia_anim.glb` and
  `Slinger_anim.glb` as one more animation; meshes, textures, weights and the other clips are untouched. Leg IK holds each
  ball of the foot on the ground at one speed: 4.18 and 2.70 m/s, measured the same in the game. The Militia carries his
  spear leaning ahead, shield before him; the Slinger pumps his free arm, the sling trails. **After `build_militia.py` or
  `build_slinger.py` run `build_runs.py` again** (they write a GLB without a run; the `.blend` files do not hold it either).
- **In the game**: `Unit.run_speed` (scene, m/s at 1x; 0 = no run) and `Unit.travel`: a march (6 m/s, bodies x1.35) runs at
  1.06x and 1.65x instead of a walk at 2.6x that slid about half. In a battle they walk, like every troop. Into and out of
  a run the blend is 0.3 s (`RUN_BLEND`). Both have one look and one tier.
- **Same gap elsewhere** (filled since, see "Runs for the gods"): the Flameborn (the Ember god on a march) and the Ember Sapling have no run and still
  hurry a 0.93 / 0.75 m/s walk at 2.6x. All other foot troops, champions and gods with legs run. Hollow never march.
- **Footsteps** (`scripts/units/footsteps.gd`, one node in Battlefield and one in WorldMap): of the walkers within 42 m of
  the camera the nearest 5 are listened to, and the 2 nearest heavy ones within 65 m; a step sounds when the clip passes
  the moment a foot comes down. Those moments are measured beforehand: `tests/probes/step_times.gd` writes
  `scripts/units/step_times.gd`. **Run it after changing a walk or run clip** (`CHECK=1` compares).
- **Sounds**: `tools/audio/make_steps.py` calculates 15 files: `step_soft` (earth, grass, snow), `step_hard` (ember rock, the
  vault), `step_armour` (Shieldwardens, Templars, Godguard, Sunguard, Hollow Knights, three champions), `step_heavy` (gods,
  Pass Guardian, Behemoths, Stonegrubs). Riders, engines, the floating and the Drowned Choir have none.
- **Under the fight** (`Sfx.LOW`): levels -28 / -27 / -23 LUFS against -20.5 for a blow, 1 dB less for each blow that sounds
  (at most 6), at most 3 steps at once and one in 110 ms, none while more than 8 voices are busy, and any other sound takes
  a step's voice when none is free. `steps_probe.gd` (real time, pass/fail) holds them to it.
- **Chimes one after the other** (`Sfx.CHIMES`): a Codex page's ping and the god's vows could ring in the same moment (the
  Sanctum's end raises the god). A chime now starts at least 0.45 s after the one before; the pings (`PINGS`) stand behind
  the bigger ones, at most three wait, and what waits when its scene is left is dropped.
  `SfxBus.soft` gives way only to a cue of the same frame; a claim just after one follows it (it was silent), and the horn of a
  claimed chapter or chain is no longer lost when another cue sounded in the 1.2 s before (`cue(n, true)`).
- **Measured**: battle of 40 before / after: 255 / 327 sounds in 40 s (72 more, 77 of them steps), 13 / 13 voices at most,
  blows and impacts 171 / 168, skills 3 / 3, Hollow deaths 3 / 3, mix -19.6 / -19.6 LUFS. Behemoth's host: 345 / 413, 15 / 15 voices.

## Runs for the gods (23 Dec 2026, animator)
Sheet: `docs/godot_shots/anim_r46_sheet.jpg`. No credits spent; nobody listened to the sounds.
- **Flameborn** (`AN_Flameborn_Run`, 0.73 s, 3.73 m/s): the preset "run" retargeted by `tools/blender/build_runs.py flameborn`,
  made heavy (slower cadence, a deeper sink on each foot, arms wide of the plate); the greatsword stays on his back exactly
  where the walk carries it. **Ember Sapling** (`AN_Ember_Sapling_Run`, 0.53 s, 3.00 m/s): `tools/blender/build_sapling_run.py`,
  a scamper on its left and right root, front and back root flicking clear, crown and branches lagging behind. The script
  corrects itself until the mesh that touches the ground goes back at exactly 3.0 m/s. Both are added to the GLBs by
  `tools/blender/glb_clip.py`: mesh, textures, weights and the older clips are byte for byte the same. **Run them again after
  `build_flameborn.py` / `build_sapling.py`.**
- **On a march** (6 m/s, bodies x1.35): Flameborn 1.19x, Exalted 1.04x, Ascendant 0.92x; Sapling 1.48x (walks at 2.6x before).
  In a battle they walk, like everyone. `march_film.gd`: STAGE now really grows and dresses the god, ASPECT=0|1, DIST.
- **Everyone else on a march**, share of the ground their steps cover: all troops on foot, all 25 champions, Kilnwalker,
  Elderwood, Reaper, Wraithlord, Sunknight, Radiant 100%. Short: Huntmother 23% (one slow walk cycle: needs a gallop),
  Knights 48%, Dread Riders 82%, Lancers 85%, Stormriders 90% (their horses only walk), engines 42-70%. Leviathan and Tempest
  float. The other gods' Saplings never march.
- **Blows** (`motion_probe`: 7 were over 0.1 s off, now 0). Really wrong: **every caster** let go at 1.30 s although the arm is
  out at 1.10-1.15 and stops: `CAST_HIT` is 1.15 (Toma, Nerys, Oona, Silas, Edda, Iria, Benedikt, Radiant, also their "Skill"
  calls; damage per second unchanged). **Titan Engine**: it had already kicked back when the shot left; now it kicks as it
  fires, muzzle up (`SiegeUnit._recoil`). **Tempest**: the time was right, the bolt came from its chest; it leaves the
  trident's points. The sounds follow by themselves (`Unit._sound_event` counts back from `hit_time`; `Sfx.MOMENT` belongs to
  the sound file and is unchanged). Only the measure was wrong: Dread Riders (the flail's head hangs in front at rest: reach
  is now looked for within 0.25 s of the fastest moment) and the Slinger (the pouch of the sling is followed, 1.16 against 1.17).
- **Probes** know the Sapling's root tips (`tests/probes/foot_tips.gd`) and take feet by name (the Elderwood read -106% slip on
  its hands).
- Left: the **Ember Sapling's walk treads on the spot** (its roots go back at 0 m/s), so in a battle it slides at 0.75 m/s; it
  needs a new walk (`build_sapling_run.py` could make one). On a march the Ascendant wings brush the one who runs behind.
  Marches faster than 6 m/s (scouts 2.5x) still outrun the 2.6x limit for some.

## Languages: the older texts re-read (23 Dec 2026, localization)
Every text from before 18 Dec (1,871 still in the game, the ~310 of round 43 among them) read beside the English in de, fr, es, it,
pt_BR and pl, file by file; the 50 chapter lines and the 21 Behemoth texts of the same day too. Texts corrected: de 118, fr 92, es 120,
it 109, pt_BR 103, pl 139 of 2,742. Still **machine-made: no native speaker has read any of it.**
- **Wrong meaning**: Polish Ascension was "Wniebowstąpienie" (the feast of the Church), now "Wzniesienie"; the Hollow Tide and a Hollow
  wave were both "Fala", a wave is "Nawała" now; the row "Walls: Stop 31%" read "Stop"; "March home" read as "march to home". Spanish
  "linterna" is a battery torch ("farol"); "Faltan %d de Icor" said what is missing, the number is the whole price. German "Altholz"
  is scrap wood ("Urbaum"), "Schiedsrichter" a football referee ("Schlichterin"), "die Marsch" stood beside "der Marsch" ("das Moor").
  "Shieldwarden" was a squire in es, it, pt; "Gravekeeper" a gravedigger in fr, es, pt.
- **Siege**: "bring siege" was the abstract word ("lleva asedio", "porta assedio", "bring Belagerung mit"); troops are engines now.
- **"Attack"** is one key for a button and a troop's value: es, it, pt showed the verb beside the number. It is a noun now.
- **Goddesses' Aspects** are feminine (Merrowen, Sylvara, Solenne): "Perlenhüterin", "Amie des bêtes", "Portatrice dell'alba".
  The stage card puts the Aspects after a colon ("Das hast du aus mir gemacht: ...").
- **Polish counts** stand in the sentence with three forms (25 goals, Deeds, oaths: "Wylecz 10 rannych żołnierzy", was "Wylecz rannych
  żołnierzy: 10"), and amounts are genitive everywhere ("290 drewna"): `%s %s` and `+%d %s` are texts now (`words.txt`).
- **Tiding answers** are all orders to the player (imperative) in the six languages; `tidings_more.gd` had infinitives. Statements
  ("We have smiths") stay statements. Interface buttons keep the infinitive in de, fr, es and pt.
- **Glossary**: `lang/glossary.md` (there is one file; none was made in `tools/text`) has the new terms and four rules.
- **English source**: no text changed.

## Tide and Umbra measured (23 Dec 2026, design)
- **No rule was changed: Tide's 1 of 6 and Umbra's 5 of 6 were luck.** `pacing_sim` STEP=20, attentive, only claiming missions,
  all five gods on seeds 1-20 (100 Ages, the seeds of "The Behemoth once a day" among them). Won / Crowns worn / Dominion against
  the best rival with nobody's Crown counted (+- standard error):

  | God | Won | 95% range | Crown | Without the Crown |
  |---|---|---|---|---|
  | Ember | 12 of 20 | 39-78% | 9 | 1.05 +-0.04 |
  | Tide | 11 of 20 | 34-74% | 10 | 1.02 +-0.02 |
  | Verdant | 10 of 20 | 30-70% | 5 | 1.02 +-0.04 |
  | Umbra | 11 of 20 | 34-74% | 10 | 1.01 +-0.03 |
  | Aurum | 10 of 20 | 30-70% | 8 | 1.01 +-0.03 |

- **Against the other four on the same seed**: Tide's wins +1 point (+-14), its Dominion ratio without the Crown -0.7% (+-2.3);
  Umbra +1 (+-13) and -1.3% (+-3.9). On the seeds nobody had looked at: Tide won 6 of 8 (13-20), Umbra 6 of 14 (2, 3, 9-20).
- **How sure**: a god who truly won 35% would show 11 or more of 20 one time in 20, and one who truly won 75% 11 or fewer about
  one time in 25. A big fault is ruled out; a lean of about ten points either way is not (that takes some 200 Ages a god).
- **Why six Ages mislead**: the Crown (15,000) goes with who holds the Heart on the Last Night. 41 of the 42 Ages with the Crown
  were won, 13 of the 58 without. Umbra's 5 wins of 6 were its 5 Crowns; without them it was the weakest of the five there.
  Judge a god by the ratio without the Crown, or by 20 seeds, not by the wins of six.
- **Pacing** (the same 100 Ages): Ascendant day 34.8 (34-37), Sanctum 25 after 50.4 days (48.6-55.1), 54 won.
- **Troop card** (`Details.troop`): the kind is one whole text for each class (`KIND`, `KIND_ELITE`, "Godseed infantry") instead of
  "Elite" / "Tier 3" set before the class's name in code: "Elitarni łucznicy", "Archers d'élite", "Elite-Schützen", "Arcieri scelti".
  Found in the same card: the lock line glued "Opens at:", a building or stage and a bracket ("Otwiera się: Koszary: zbuduj.");
  it is now one of three sentences (another god's troop, the stage with its Faith and Sanctum, the building). "They deal 20% more"
  said "they" of a singular ("jazda (zadają ...)"): the translations now speak of damage taken. 12 new texts and that one
  redone, machine-made. `hold_probe` prints and checks every troop's card for every god in seven languages.
- **Checked**: `check_scripts`, `save`, `oldsave`, `troops`, `lang`, `hold`, `missions`, `rewards`, `content` pass; `text_probe` fails on
  the six unrecorded chapter lines only; `lang.py --check` ok; the Veil Archers' card looked at in Polish and German.

## Steps of mounts and engines (23 Dec 2026, animator)
Sheet: `docs/godot_shots/anim_r47_sheet.jpg` (left before, right after). No credits spent; nobody listened to the hooves.
- **The measure was wrong for the horses.** `feet_probe` and `motion_probe` follow joints. The vertices of the hooves
  themselves (`pace_probe.gd`, new: everyone is really moved, in a battle and as on a march; pass/fail) say that the Tripo
  walks never planted a hoof: rigs with a leg hanging on the head, a leg skinned to two chains, a front hoof on a hind chain;
  a hoof of the Lancers' and the Stormriders' horse swept 40-55 cm under the ground. Engines had no measure at all: their
  wheels did not turn, the 42-70% was the rate of their rattle.
- **New gaits** (`tools/blender/build_gaits.py`, numpy only, no Blender): "stand", "trot" (2.05 m/s, Stormriders 2.7) and
  "gallop" (4.45 m/s) for the four Tripo horses, "stand" and "gallop" for the Paragons', "stand", "stride" (1.0 m/s) and "gallop"
  for the Huntmother, added to their GLBs; the old clips and everything else are byte for byte the same. Each joint is told which
  part of the animal it carries, so the untidy rigs do not matter; a hoof on the ground goes back at exactly the clip's pace.
  Where one joint holds parts of two hooves (Lancers, Stormriders) they share it by least squares: a Stormrider's right
  hooves still smear a little in the air. **Run it again after a mount is rebuilt**; it writes into `art/` unless `OUT` is set.
- **In the game** (`RiggedUnit.GAITS`): under 3.3 m/s (for a body of size 1) a horse trots, above it gallops, and it stands on
  four feet, breathing, where it used to freeze in mid-step. The Huntmother strides in a battle and gallops on a march; her blow
  still uses the old walk. The Outrider is unchanged (its trot plants at 2.54x on a march).
- **Ember Sapling**: a waddle on its left and right root (`KIND=walk` for `build_sapling_run.py`), 0.93 s, 0.75 m/s.
- **Engines** (`SiegeUnit.GEAR`): the wheels of Catapult, Trebuchet and Siege Tower are cut out like the throwing arm and turn
  by the way the engine really covers; the frame rattles above them. The Titan Engine has legs, not tracks: four legs cut at the
  knee's height that lean (a shear, the cut stays closed), walk in a battle, run on a march. The Ram only had to be let past
  2.6x (`Unit.travel_max`). An engine costs 2-4 more draw calls.
- **Steps cover** (share of the ground, battle / march, before -> after): Lancers 33 / 26 -> 100 / 100%, Knights 72 / 34 -> 100 / 99,
  Dread Riders -56 / -51 (hooves went forward) -> 100 / 99, Stormriders 10 / 9 -> 100 / 99, Paragons 100 / 100 (a trot at 2.9x)
  -> 100 / 100 (a gallop), Huntmother 0 / 0 -> 100 / 100, Ember Sapling 0 / 99 -> 99 / 99, Ram 105 / 74 -> 105 / 105, the four other
  engines 0 / 0 -> 100 / 100. Leviathan and Tempest swim and float.
- **Room on a march** (`MarchView._make_room`): the wings were half of it. Every runner on a Tripo rig ran 0.9-1.7 m ahead of
  his own shadow (the preset starts a stride out), into whoever led: `RiggedUnit._centre` puts him back (`centre_probe.gd`,
  50 failed -> 0). Rows now keep clear of what is ahead of them, measured once in the poses of the march, wings and discs too;
  two broad engines go further apart. `march_room.gd`: 18 of 25 columns ran into each other, now 0.
- **Hooves are heard** (`Footsteps`): riders sound at their hooves' beats (`StepTimes`, by the horse's clip), step_soft or
  step_hard 2 dB louder than boots. Two beats of a gallop's four: Sfx starts no two steps closer than 0.11 s.
- **Probes**: `gait_film.gd` (side on over half-metre stripes, the camera still); `motion_probe`, `feet_probe`, `step_times`,
  `steps_probe` know the horses' clips.

## Test round on rounds 44-46 (23 Dec 2026, qa)
New probes: `qa47_play.gd` (real time; rules, open cards, voice, `ONLY=cross CROSS=20`), `qa47_marches.gd` (every body on a
march, `GODSEED_NO_PACK=1` for the stand-ins). `balance_probe` takes `REPEAT=40 MATCH="Outrider v Slinger"`. No credits spent.
- **Fixed, a march lost its fight** (older than round 44): a wandering Behemoth at a lair just cleared, or a caravan at a field just emptied,
  stood there on the map, but the march sent for it turned back without a word (`Game._arrive` looked at the lair only).
- **Fixed, open cards and panels stood still**: the mission card kept "slain" after midnight, "Go" on a mission done meanwhile and
  "Close" on one whose day had come (`MissionCard._follow`, once a second, never under a finger); a site's panel kept
  offering a wanderer, caravan or lair that was gone (`WorldMap._site_key`: day, alive, held, event, wave). A panel made anew picks the troops anew.
- **Fixed, the subtitle went out after a second** when a god line began while the words before still faded.
- **Fixed, the old chapter's words over the new card**: a chapter claimed within 0.6 s of opening the card, the next one without a
  recording: he said the old line. Chapters without a recording are silent, no horn, no error, for all five gods.
- **Fixed, small**: "march" is small talk now and does not cut a chapter's line (Go, then Attack at once, lost it for good); a chime waiting
  as the phone put the app away rang on return; an eased old Rite could read "6 / 5"; "the Drowned Choir, wandering" began small; `UiKit.on_subtitle`
  wrote an engine error every frame a toast stood beside a panel.
- **The line lost between map and city: cause not found.** 36 crossings, left at any moment, 16 of them with three busy processes beside: heard to the
  end each time. The one way to miss it found: the city takes longer to open than the line lasts (7 s; forced with a 12 s stall);
  the sound goes on meanwhile, only the check comes too late. It may be what that run saw, not proven.
- **Balance**: no drift. "Outrider v Slinger [A]" is a coin toss: with places jittered 26 of 40 won, margin +0.015 (sd 0.092); from the
  other side 40 of 40, +0.267. The scripts of 2612440 give the same numbers to the last digit. Without jitter `balance_probe` plays one
  same fight each time, so a single row near 0 says nothing. The other five pairs hold from both sides, 10 of 10. Champions (3 runs each): +0.17 (Ysra)
  to +0.41 (Seraphine), none -0.03; round 43 had +0.20 to +0.44, none +0.01.
- **Speed** against 2612440 (headless, quietest of 5 runs): battle standing 6.80 / 6.63 ms, fighting 3.45 / 3.45; the map with marches within the
  noise of the machine (another role worked beside).
- **Played**: the mission chain of a whole Age by real taps for Tide and Aurum and into the next Age (212 checks); `age_probe` Tide and Umbra;
  the tutorial for Umbra (Polish, 20:9) and Aurum (English, 16:9) with pictures; 55 game minutes of random taps on three seeds (low graphics with
  larger text; the extra pack landing midway): no script error, nothing lost. 30 minutes on the map with marches 164 -> 170 MB, mixed play
  245-260 MB: level. `lang_shots` English and Polish at 16:9 and 20:9: 0 do not fit. All 16 fixture saves: one Behemoth, counted once.
- **Probe fault, mended**: `ux2_43` counted the training chime before the chime queue (by the clock) had let it out in a fast headless run.
- **Not looked at**: a phone; nobody listened. Marches of Saplings other than Ember's (they never march).
- **Known, not new**: "!is_inside_tree" in the log after a scene change (a tween left behind; the same on 2612440).

## Look round 48: characters, battles, the phone's textures (24 Dec 2026)
Asked for because the installed game looked bad on a phone. Three causes, none visible in the pictures judged before:
- **The models' pictures were cut into scraps.** Tripo's low-poly models had 1,000-5,600 loose UV pieces covering 3-20% of
  the map, each a few texels wide: every ASTC block and every mipmap mixed neighbours that have nothing to do with each
  other, so steel, cloth and skin turned to the same clay. `tools/textures/reatlas.py` lays each model out again (xatlas,
  a few hundred charts, 45-60% covered), same mesh, rig and clips; colour, normal, ORM and glow carried over texel by
  texel, normals turned into the new tangent space. `--paint` adds cavity shade, worn edges, light from above and more
  value between materials; `--hollow [--mix]` is the Hollow's look (ash body, bone ridges, cold glowing cracks). A model
  whose own unwrap is better keeps it. **Run it on every new Tripo model** (`pip install xatlas numba opencv-python scipy`).
- **Normal maps were ASTC 8x8** (flat squares). They are EAC RG11 now. `tools/slim_import.gd` has a format column:
  "fine" ASTC 4x4 (gods, the Hollow, the battle's ground), "good" ETC2 (troops, champions, bosses), "plain" ASTC 8x8.
- **Godot turns quality down on Android by itself** (`*.mobile` settings: shadow map 2048, unfiltered shadows).
  `project.godot` now sets those `.mobile` keys. Look in a phone copy before believing a picture:
  `tools/phone_view.sh <dir> [part of a path]` makes one (the phone's textures and settings; ETC2 / EAC shown by their
  twins BC1 / BC5, since the software Vulkan cannot unpack them), then run any picture probe in `<dir>`.

**In the game**
- `shaders/unit.gdshader` through `Look.unit(node, hollow)` on every `Unit` (body, mount, weapons): steel mirrors a painted
  sky, horizon and earth (`Look.unit_air`), a clear light and dark side, rim, shade toward the feet, breathing Hollow light.
  Instance uniforms: `cloth` (the painted red becomes the side's colour, `Look.CLOTH`, set in `Battlefield._cloth_of`),
  `vary` (each man's tone), `flash` (a hit; no overlay pass any more). `#define LOW` drops normal map, mirror and rim.
- `BattleGround` (`scripts/fx/battle_ground.gd`) is the land: `battle_ground.gdshader` (tiles of 3-7 m instead of 20, bare
  earth with a turf lip, a winding track, marsh pools, ember's hot cracks), blades (`battle_grass`), cut stones and spires
  (`battle_rock`), pebbles, old spears and shields, crossed stakes, standards, low banks, and `scar()` marks where blows
  and fire land. Looks per land: `LANDS` there and `GroundMat.FIELDS`. `BattleGround.bare()` repeats the shader's masks on
  the CPU: change both. `GroundMat.make` (city, plots) is untouched.
- Light: `Look.battle_sun`, `battle_grade`, `BATTLE_LIGHT` per land: a low side key, cool shades, split toning by a
  gradient, haze that starts behind the army at every zoom. One tight shadow pass that follows the zoom instead of two splits.
- `unit_ring.gdshader`: team mark and contact shadow in one quad. Yours is a whole line, an enemy's four arcs. Health bars
  (`HPOverlay`) are thin, a hairline while whole; an enemy's lean.
- High: MSAA 4x, mipmap bias -0.35. Low: MSAA 2x at 75%.
- **Pictures**: `tests/probes/look48.gd` (`SET=units|battle`, see its head; `CENSUS=1` prices each part). Sheet:
  `docs/godot_shots/look48_battle.jpg`. Grass clumps next to an OmniLight3D crash this machine's stock lavapipe:
  `export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json VK_DRIVER_FILES=/opt/lavapipe/lvp_icd.json`.
**Measured** (`tests/probes/perf_battle.gd`, 1600x900, the sandbox battle at the play view, before -> after): High 273 -> 305 draws,
432k -> 538k triangles, texture memory 131 -> 233 MB (the second with the phone's textures; the
before copy was only partly slimmed, so its figures, 131 and Low 90, are not exactly the phone's); Low 174 -> 160 draws, 205k -> 179k, 90 -> 137 MB. Download,
worked out from the deflated files, not from a built APK: app 109 -> about 164 MB, extra pack 71 -> about 120 MB. `battle_probe`
gives the same numbers as before to the frame.
**Pictures of the models to make again** (the shape, not the texture): Elderwood and Rootbreaker (a tangle without a face),
Rotroot, the Bone Bell (legs), the Drowned Choir (no readable head), Tempest (hair like wax), the Longbows' bow, the Militia's
shield boss (a hole), Titan Engine (solid smoke spirals). The Sunknight shows a dark patch in his cape in some
poses; the mesh has no hole there and the picture is clean, so probably a leg through the cloth (not proven).
**Not checked**: a phone; frame times.

## Look round 48: the world and the city (24 Dec 2026)
The map and the city composed and painted anew; no generator, no credits, no third-party assets: everything is made by
code from the textures already in the project. Sheet: `docs/godot_shots/look48_world.jpg` (before left, after right).
- **Composed offline, loaded ready** (`tools/world/`, Python with numpy, scipy, Pillow): `make_textures.py` paints the
  leaf atlas, the prop tiles, the water ripples and the ground array (now with heights in its alpha); `make_kit.py` builds
  the low-poly kit (trees, crags, boulders, cottages, windmill, fences, stalls, carts, boats...); `paint_world.py` places
  everything on the island and paints its maps; `paint_city.py` does the same for the city; `pack_world.gd` packs the
  result into `art/world/nature/Nature.res` and `City.res`. Order: `dump_world.gd` (only when `WorldGen.VERSION`
  moves) -> `make_textures.py <project>` -> `make_kit.py <out>` -> `paint_world.py <project> <dump.json> x <out>` ->
  `paint_city.py <project> <out>` -> `IN=<out> pack_world.gd` -> import. Keep the dump outside `<out>` (it writes `world.json`).
- **Painted maps** (`T_IslandTint`, `T_IslandForm`, 2048 px, 19 cm a pixel): roads with ruts and verges, yards, ploughland,
  colour drift, wet sand, blight round lairs; relief slopes, shade at the foot of things, and the sun's long shadows, which
  take over where the live shadow map ends (on Low: everywhere). `WorldMap.SUN` and the angles in `paint_world.py` belong
  together. Roads are no longer a vertex layer.
- **Drawn heights** (`WorldGen.drawn_heights`): the mesh has bluffs at the coast and ribs on the mountains where nobody
  walks; walking, sites, saves and the terrain cache use `heights` as before (`VERSION` did not move). Rock just south of
  a place stays low, so nothing hides it from the camera.
- **Drawing** (`MapProps.plant`): one MultiMesh per kind and chunk, made straight from half floats; near and far meshes for
  trees and crags, the light far mesh throws the shadow; zoomed out past 235 m the woods and crags of the island are six
  draws ("Whole"). `MapProps.kit(name)`, `nat_mat(kind)` and `kit_group(...)` give any scene the kit. `forest` and
  `dressing` keep their signatures and now use the kit's trees and tufts (battle too).
- **Shaders**: `terrain` (height-blended layers, painted maps), `tree` (leaf cards that turn to the camera), `tuft` (cards
  in the colour of the ground under them), `rock`, `prop`, `water` (shore distance map: shallows, surf, glints; the marsh
  pools are its `pool` variant), `city_ground`, `building` (lays real roof tiles, stone and wood over the generated
  buildings' soft bakes, by colour and the way a face looks).
- **City**: streets, 23 cottages, gardens, stalls, hedges, trees, fields and woods outside; the villagers walk the new
  streets. A plaza with a sunburst, gilt bands and low walls. Yards hold their trade's things; an empty lot shows a laid-out
  footing, timber and a cart. The orange cast is gone (`_update_mood` no longer uses `Look.stage_mood`).
- **Phone textures**: everything in `art/world/nature/` must keep its size: `tools/slim_import.gd` SIZES needs
  `["art/world/nature/*", 0, 0, 0, 0]` before the `art/world/*` line (which would halve the 2048 px maps).
- **Look at it with** `tests/probes/look48_world.gd` (few frames a view; `VIEWS=`, `SET=city`, `STAGE=`, `HUD=1`, `QUALITY=low`,
  `SPOT=x,z,distance`).
- **Measured** (`perf_probe.gd` with the HUD, 1600x900, High, before -> after): whole island 264 -> 313 draws, 0.32 -> 0.49M
  triangles; home 272 -> 264, 0.39 -> 0.45M; Godwell 339 -> 301, 0.76 -> 0.71M. The probe used to measure each view at the
  distance of the view before it; it is corrected, so older "home" and "whole" figures do not compare. Without the HUD
  (`look48_world.gd`): city far 196 -> 218 draws, 0.75 -> 0.65M; near 139 -> 134, 0.76 -> 0.55M. Low: home 62 -> 63 draws, whole
  186 -> 188, Godwell 43 -> 55, city far 121 -> 129, near 64 -> 55. Video memory on the map 199 -> 275 MB (PC textures).
  Making the woods 396 -> about 70 ms.
- **Not done**: no phone measured, and the slimmed (ASTC) textures were not looked at; Low is not cheaper in every view.

## Look round 49: battles (24 Dec 2026)
Sheet `docs/godot_shots/look49_battle.jpg` (before left, after right; the last two rows: repaired models, Behemoths, Fire Burst). 0 credits, no third-party assets.
- **The land has a drawn plan** (`tools/battle/paint_fields.py` -> `art/textures/T_Field_<land>.png`, lossless, no mipmaps): distances to the
  borders of road, bare ground and water, and the slope of ruts, lips, dunes, drifts. So edges are clean curves at every zoom. Each battle
  mirrors and moves the plan (`BattleGround.plan`); `BattleGround.spot(p)` reads it on the CPU. `GroundMat.FIELDS` says what stands in the hollows:
  `WATER` (brook, marsh pools with reeds and lilies, a cave's glowing pools), `ICE`, `LAVA`; the marsh's mist lies in the ground shader.
  Ember is ash dunes, basalt and lava rivers, the marsh green-gold.
- **A battle kit** (`tools/battle/make_battle_kit.py` -> `art/battle/SM_BattleKit.glb`, 19 pieces: stakes on an earth bank, palisade, mantlet, tents, wagon,
  goods, rack, brazier, tower, trebuchet, ribs, basalt pipes, columns, arch, pole). `BattleGround.props([[piece, position, turn, scale]], cloth)`: all of
  one cloth colour become one draw; world kit names work too. `SagaScene.decor` stages caravan, vault, siege and Last Night, `SagaScene.dress` lairs,
  shrines, Passes, cities and defences; `Battlefield._edges` closes the top edge with woods and crags.
- **Sides**: `Look.foe_cloth` (Covenant black iron, Drowned Moon silver, Thornbound bramble; against Verdant they wear autumn) and signs on the
  standards (`battle_banner.gdshader`, `emblem`; one per god and alliance, chevrons for strangers).
- **Camera**: 48 degrees wide, 22.5 m (26.5 with engines), pitch 27 near to 37 far (`RTSCamera.pitch_range`); it stops before the enemy's walls.
- **Hollow**: `reatlas.py --hollow` makes large quiet shapes; light only where the model itself glows. Run it from the models before round 48.
- **Bodies**: `tools/blender/widen_stance.py` turns upper arms and thighs of all clips out toward the model's own rest pose (the clips were made for a
  slim man: arms and legs sank into broad bodies) and keeps the feet flat on the ground. `repair_models.py`: longbow, spear, Militia boss, Sunknight's
  cape (its two skins crossed: the inner one is gone), Titan Engine's stone smoke (real smoke now), Tempest's hair, faces of Elderwood and
  Rootbreaker. `tools/textures/calm_edges.py` takes back round 48's white edge lines. **All three change the GLB in place and are meant to run once:**
  after rebuilding a model run reatlas, calm_edges, widen_stance (slash, shoot, cast, death keep their arms on men), then its repair.
- **Effects**: `FxLayer` (`puff`, `sparks`, `shock`, `lamp`, `power`, `fire`, `shake`); `ImpactFX.spawn` keeps its kinds and has "fall", "hollow", "great" for
  deaths. Champion and god skills break out in their domain's matter; victory opens the god's circle, defeat drains the colours.
- **Pictures**: `look48.gd` has `SET=fx` and `VIEWS=north`; `perf_battle.gd` with `CENSUS=20` lists the textures and what they weigh on a phone.
**Measured** (`perf_battle.gd`, 1600x900, phone copies, round 48 -> 49): High 303 -> 302 draws, 445k -> 476k triangles; Low 160 -> 162, 149k -> 162k.
Texture memory as Godot counts it here 231 -> 211 MB High, 136 -> 131 Low. This computer unpacks ASTC to 32 bits; with the sizes of the phone's files
instead, about 155 -> 136 and 59 -> 56 MB (worked out, not read on a phone; at 1600x900: larger screens add buffers). The saving is the shadow map,
2048 px in battle (Godot rounds to powers of two). Staged scenes in `look48.gd`: start views -5% to +5% draws, up to 13% more triangles;
**close views at the same distance 9-31% more draws**, because the wider camera shows more men.
**Still weak**: Bone Bell and Drowned Choir (the shape: need new models), Rotroot better but busy, Elderwood's and Rootbreaker's faces vanish at play
distance, Umbra champions' faces are nearly black, the Tidelord has no readable face. Not checked: a phone, frame times.

## Look round 49: the world and the city (24 Dec 2026)
Every building of the city and every place on the map is new, made by code from the kit; no generator, no credits, no third-party
assets. Sheet: `docs/godot_shots/look49_world.jpg` (round 48 left, now right; the phone's textures).
- **Instead of re-laying the Tripo pictures**: re-atlasing gives cleaner texels, but the shapes stayed soft. So the models were
  built again after the pictures in `docs/reference`: `tools/world/arch.py` (bevelled blocks, roofs in real courses, arches of cut
  stones, columns, battlements, domes, cloth, soft limbs; light baked into the vertices with embree) and
  `tools/world/make_buildings.py <project> [name part ...]` (all `SM_City*` + `Grand`, `Wall`, `Tower`, `Gatehouse`, and the map's places).
  They have **no pictures of their own**: UV2.x is the slice of `T_PropArray` (28 tiles now, with `T_PropArray_N`), colour = paint x light,
  colour alpha = a code (1 plain, .75 cloth in the player's colour, .62 loose cloth, .5 fire, .3 cold light, 0 lava): see `prop.gdshader`.
  The Grove of Beasts keeps its sculpted trees and was re-laid with `reatlas.py`; `detail()` is only for models like it.
- **Far twins**: `arch.LOD = 1` runs the same builder without small parts: `SM_*_far.glb`, about 15% of the triangles, for the city too. The
  far twin also throws the near one's shadow (`_add_far_lod`, `shadow_too`). Always make both: the script does.
- `quickview.py` draws kit meshes without the engine in a second; `kit_sheet.gd` does it with the engine.
- `MapProps.wear(node, foe)` gives a kit model its material; `nat_mat("prop_foe")` has the enemy's red cloth. A building's front turns to the
  player on both sides of the Sanctum (`_make_plot`). `SMOKES` in `city_view.gd` has the chimney tops.
- **Mountains**: `paint_world.py` folds ridges over the walls and lets rain cut them (`erode.py`); drawing only, `WorldGen.VERSION` and walking
  did not move. Snow lies by height (`cap_from` in `terrain`, vertex alpha in `rock`). Fields keep their crop's colour from afar.
- **Life**: `MapProps.road_life` (folk and ox carts on the roads and streets, one draw a kind, moved in `road_life.gdshader` along a texture of
  the ways), herds, `WorldAir` (weather of the land under a near camera, birds, clearer air from high up, the tone of the Hollow Tide, the war and
  the Last Night: `MOODS`). All still or absent with "reduce motion"; none on Low.
- **Low**: woods and crags in five draws at every distance (`one_wood`), a map city in one, city buildings as far twins folded by `Batch`.
- **Rebuild**: `make_textures.py` -> `make_buildings.py <project>` -> `make_kit.py <out>` -> `paint_world.py` -> `paint_city.py` -> `pack_world.gd` -> import.
  Needs `pip install embreex numba scipy pillow`. `paint_world.py` takes 3 minutes and 3 GB.
- `slim_import.gd` needs no new line (`T_PropArray_N` is under `art/world/nature/*`). Not used by the game any more: `art/world/cottage`,
  `townhouse`, `tree_oak`, `tree_pine` (only `artdir_mock.gd` loads them).
- **Measured** (`perf_probe.gd` with the HUD, 1600x900, High, the phone's textures; round 48's "after" -> now): whole island 313 -> 291 draws,
  0.49 -> 0.42M triangles; home 264 -> 225, 0.45 -> 0.39M; Godwell 301 -> 264, 0.71 -> 0.60M; city overview 171 draws, 0.43M; close 134, 0.43M.
  Without the HUD: city far 218 -> 199, near 134 -> 142 (0.55 -> 0.48M). Texture memory on the map 275 -> 168 MB (buffers 36 -> 70 MB),
  city 173. Low, no HUD (before round 48 -> now): home 62 -> 37, whole 186 -> 146, Godwell 43 -> 41, city far 121 -> 108, near 64 -> 51.
  The models' GLBs: 286 -> 63 MB in the repository.
- **Checked**: check_scripts, world, city, tour, hold, saga_look, missions_ui, oldsave, world_props_shots, perf_probe. `world_props_shots` covers most
  of its pictures with the Age's first card: use `look48_world.gd` for places. **Not checked**: a phone, frame times.

## Interface round 50 (25 Dec 2026)
Asked for because the interface had become the weakest part beside the new world. No credits: everything new is painted by
code, rendered from the game's own models or cut from art/ui.
- **Hud** (`scripts/ui/hud.gd`, names Game; world map and city). Upper left the god's plate (`GodPlate`: his portrait as he stands
  now in a ring that fills toward the next stage; tap: his page). The stocks are one control (`Hud.Row`, chips with pictures, all
  drawn in about 10 calls, a chip glows when its number changes; hold = income and stock). Upper right the day's plate
  (tap: Season) and the cog (`GameMenu`: Weekly event, Season, Codex, Godwell, Whole map; in the city Rites, Mail, Event,
  Powers, God & champion; then Resume, Settings, Save, Save and exit). Under the right thumb a column of medals (`Hud.medal`: a
  Button whose text is still the English name, so the pointer and the probes find it): the city or the world map in the corner,
  God & champion, Powers, Rites, Mail, and the week's event only while it pays. `Hud.badge`: red number = new, green = to claim.
  Under the left thumb the round small map with Whole map and Godwell beside it. My city, tapped at home, opens the city's panel.
- **Mission tracker** (`MissionCard.tracker`, 326x88 under the god's plate): name, bar, and Go or Claim at once; a tap opens the
  card. It took the place of `MissionCard.dress`. Building and research times stand under it in the city, one a line.
- **Panels** open between the columns (`Hud.SIDE_L` 340, `Hud.SIDE_R` 160; the panel's `shift` meta) and stay under the top row
  (`UiKit.panel_room`). `_tight` (a screen lower than 1000 units: larger text at 16:9) sets rows closer and letters a step smaller.
  `Gallery.tray` is a list row, `Gallery.fact` a picture and a number, `Gallery.section` a part's name over a rule, `Gallery.loot` and
  `Gallery.host` a prize and an army in pictures, `_claim_row` one row for rites, orders, deeds and the event. The one thing to do
  wears the bright plate (`UiKit.PRIMARY` by its English words, or `set_meta("primary", true)`).
- **People at full size** (`scripts/ui/gallery.gd`, `portrait_card.gd`): the champions' gallery (the figure of the chosen one at the side;
  a tap on one of yours leads, as before; another shows its price and Recruit), a champion's page, the god's page (road of
  stages, domain at stage 0, bodies, powers), troops to train as five cards.
- **Pictures** `tools/ui/portraits.sh [ids]` renders today's models with portrait light (`render_subjects.gd`) and frames them
  (`compose_portraits.py`): `portraits/` heads 192 px, `cards/` in the domain's hall 288x360, `figures/` whole bodies, `buildings/`.
  **Run it again after a model or material changes.** Gods in later stages are `<Body>_3`, `<Body>_4`; seeds `seed_<domain>`.
- **Skin** `tools/ui/paint_skin.py` paints metal, wood and enamel from distance fields (art/ui/skin). The middle piece of every plate is
  small on purpose: a long one squeezed onto a short button took a blurred mipmap. Canvas textures use mipmaps now
  (`default_texture_filter=2`): icons drawn at a third of their size shimmered.
- **Letters**: `GodseedSans.ttf` is the body font (project setting `gui/theme/custom_font`): Alegreya Sans Medium (SIL OFL 1.1,
  github.com/huertatipografica/Alegreya-Sans, licence beside it), Latin, lining figures of one width, 14% larger on its size
  number (`tools/ui/make_font.py`), so it is about 7% narrower than Open Sans was.
- **Small map**: the island rendered from above without its places (`tools/ui/render_minimap.gd`, `paint_minimap.py`); run both after the
  world changes. **Tags** (`map_tags.gd`): names over map and city are laid out by worth; where two would meet, one shows only its
  picture and level, or nothing; none stands under the HUD.
- **Battle** (`battle_hud.gd`): both hosts' strength, a card for each kind of troop (tap: all of them), the power's recharge ring; the
  end shows the leader on the band, the spoils (`Game.spoils`, the same numbers as `finish_battle`, changes nothing) and who fell.
- **Veil** (`veil.gd`): every change of scene closes and opens behind the god's sign; from the title over a painting with a word of
  advice. A second call while one runs is dropped. Panels and cards come up with `UiKit.appear`; Less motion: neither.
- **Languages**: a word built by code or used by a medal is not seen by the scan: it goes into `tools/text/words.txt` (Season, Godwell and
  Retreat had silently lost their translations when their old buttons went; put back from git).
- Pictures of every screen: `tests/probes/ui50_shots.gd` (ONLY, BIG, EARLY, DOMAIN, GODSEED_LANG).

## Look round 50 (25 Dec 2026)
Third pass: everything alive, up close, and what a phone pays for it. Sheet `docs/godot_shots/look50.jpg`. 0 credits, no third-party assets: all made in code.
- **People and beasts** (`tools/world/make_folk.py` -> `art/world/folk/SM_Folk.glb`, 440-1,390 triangles each): peasant, trader, guard, woman, child, priest; horse, cow,
  ox, sheep, chicken, dog. No pictures and no skeletons: paint in the vertices, a bone number in UV2, clothes, hair, skin and coats from palettes in `folk.gdshader`,
  so two of a kind seldom look alike. `MapProps.folk(parent, ways, walkers, placed)`: one draw a kind, plus one for all their shadows (`folk_shade`). INSTANCE_CUSTOM.r below 0 = he
  stands and does something (0 stands, 1 talks, 2 works, 3 grazes, 4 bows, 5 paws). Who works where in the city: `STAFF` in `city_view.gd`; the island's herds come from
  `paint_world.py`. The old villager model and script are gone from the game (the model is left out of the export).
- **Faces** (`tools/textures/faces.py`): eyes, lids, lips and living skin painted on 24 champions (Pip had them), the Radiant, the Reaper and the Wraithlord, laid back from a
  front view onto the texels; `lift` makes Umbra's cloth readable. It paints from the originals it keeps, so it can run again. The other half was light: the sun stands behind
  the enemy, so `unit.gdshader` has `fill`, a soft light from the camera's side (champions most, gods, men, the Hollow least).
- **Four bosses sculpted** (`tools/blender/sculpt.py`, a bench of soft forms: mesh, weights, clips and all pictures come from one list; `sculpt_bosses.py`): the Bone Bell (a bronze
  bell with a skull's face, bone teeth and a glowing tongue), the Drowned Choir (a serpent of singing masks under a shell), Rotroot (a bark giant with a face), the Tidelord (a drowned
  king under three crowns). **The two rigged ones have new rigs and clips** under the old names (`walk`, `march`): the old beasts faced +x and walked sideways. Rotroot and the Tidelord
  stay unrigged, as before.
- **City**: Grand Great Forge, Hall of Law and Siege Workshop are buildings of their own (9.6-9.9k triangles near, 1.1-2.7k far); borders behind the yards in five kinds
  instead of one hedge; paler crags in the north.
- **Lairs**: four kinds (crown of slabs, ribs over a pit, drowned temple, nest of thorns), by the site's id; the battle stands before the same one.
- **The god's place** (`scripts/fx/god_stage.gd`): a ring of his element, a shaft of light behind him, embers / drops / leaves / night / motes, and `GodStage.live`, a
  SkeletonModifier3D that opens the stance, breathes, shifts his weight and looks round. Leviathan, Tempest and Huntmother have other rigs: they keep their own idle.
- **Battle**: bare ground thins out through worn turf instead of one clean line; crystals have a core, flaws and bright edges.
- **Graphics choice** (`GameSettings`, `QualityGuard`): Automatic (default), High, Medium, Low. The first start guesses by chip and memory (`guess()`; Adreno 610-619, Mali-G57 /
  G68 and the like start on Medium). While automatic, three windows of 5 s in a row slower than 40 pictures a second take a step down: 3D resolution twice, then the next level.
  Never up again by itself, never when the player picked. Scripts still ask `quality == "high"`; what Medium thins asks `GameSettings.mid` / `thin()`. Settings from before: "low" stays
  the player's pick, "high" counts as automatic. `tests/probes/quality_probe.gd`.
  Medium: 3D at 77%, MSAA 2x, shadow map 2048, 60% of the crowd and battle grass, half the ground cover, no shaft, no vignette, no second ground copy.
- **Rebuild**: `make_folk.py <project>`, `make_buildings.py <project> [names]`, `make_kit.py` -> `paint_world.py` -> `paint_city.py` -> `pack_world.gd`, `sculpt_bosses.py bell|choir|rotroot|tidelord`, then import.
**Measured on this computer** (phone copies of round 49 and 50, the same probes, 1600x900, round 49 -> 50): `perf_probe` High draws: whole island 289 -> 283, home 223 -> 221, Godwell
262 -> **265**, city overview 167 -> 152, city close 138 -> 137; triangles on the map +1.4 to +2.7%, in the city 0 to -4%; textures on the map 164-168 -> **168-171 MB**, buffers 66 -> 69, city 173 -> 171. Battle:
302 draws, 476k triangles, 210 MB, as documented for round 49. `look48_world` High city views -9 to +1, Low city far 107 -> 102, near 52 -> 52, home 37 -> **38**.
**What a picture costs** (`tests/probes/gpu_cost.gd`, software Vulkan at 1600x720: times are not a phone's; only shares and ratios say something, and small ones are noise): on High the largest shares are pixels: the ground (26-38%), the
buildings (17-40%), men in battle (39%), leaf cards (24% on the map; overdraw up to 3 layers in the city, 2.5 on the map, an upper bound); 4x instead of 2x MSAA took 30-41% here (a tile-based phone pays
much less), full instead of 77% resolution 22-31%, live shadows 9-16%, glow 0-8%. High : Medium : Low = about 1 : 0.35-0.45 : 0.15-0.28. Cut for it: relief only near the camera
(`prop`, `city_ground`, one map a pixel instead of three), thin ground layers far off, no glow map read for men without one, one shadow quad a person instead of a second draw.
Load (`load_probe`): world 5.1 s first and 2.8 s again, city 3.1 / 2.3, battle 2.9 / 2.0 on two shared cores; the process peaks at 1.35 GB here, with the renderer's own memory in it.
**Checked**: check_scripts, quality, units, motion, loop, pace, steps, silence, battle, troops, world, city, tour, saga_look (with pictures), oldsave, save, lang, hold; `leak_probe` 20 minutes of `mix` and of `battles`: level.
**Not checked**: a phone. Whether Medium is smooth on a 2022 middle-class one is reasoning (about 1.5 million pixels, 220-310 draws, 0.35-0.43M triangles), not a measurement. The guess by chip name knows
the names it lists; the six languages of the new texts are machine-made.
**Still weak**: the Drowned Choir's body is a plain ring, and the bosses' surfaces look modelled beside Tripo's; Rotroot and the Tidelord have no limbs that move; from the play distance champions' faces are a few pixels; Elderwood's
face; Leviathan, Tempest and Huntmother stand as before; people are small and mostly seen from above, as the city camera is steep.

## Round 51: bosses with skeletons, test round on round 50 (25 Dec 2026)
- **Rotroot, the Tidelord** (`tools/blender/sculpt_bosses.py`): `SK_BehemothRotroot.glb` (16 bones, legs by IK, stride 1.46 m in 62% of 2.2 s) and `SK_HollowTidelord.glb` (14 bones: the wave and its foam
  turn under him, the trident's shaft is told its own angle whatever the arm does, two bones of cloak). Clips `idle walk slash hurt cheer death`; the blow lands at 45% of `slash`, where RiggedUnit looks for it
  (motion_probe: -0.01 and +0.04 s). They are plain RiggedUnits now (no `float`, no `beast`): pace in `RiggedUnit.STRIDE`, Rotroot's steps in `StepTimes`. The Tidelord sinks into the ground in his death: `_settle` leaves him alone.
- **sculpt.py**: `clip` may be a list of (name, seconds, function[, True = keep him above the ground]); `--view out/%s.jpg` also writes `<name>_poses.jpg`, every clip in seven moments without an engine, and prints the lowest point of each.
  `tests/probes/moves_film.gd` films the clips of any characters side by side for a preview; `battle_film.gd` takes `BOSS=1` and draws only the frames it keeps (about eight times faster).
- **Panels draw themselves in** (`UiKit._draw_in`, both scenes): up to 170 units too tall, rows close up, letters lose a unit and plates go down to 56, six steps at most; anything taller is a list and scrolls.
- **Mission tracker**: the letters are chosen before the words are set (the label had grown to three lines and stayed so), and two lines are compared with two rounded lines.
- **Pictures**: all of `art/ui` but the skin is WebP (compress/mode 1). An import cut short had left R to W of cards and figures on the editor's default (ETC2). `grep -L "compress/mode=1" art/ui/{cards,figures,portraits,icons}/*.import` must list nothing.
  Figures and cards at quality 0.8. The extra pack also carries the figures except the starters', the first bodies' and the seeds' (`Gallery.figure` asks `Packs.has`).
- **Checked**: check_scripts, quality, units, motion, loop, pace, steps, silence, battle, troops, behemoth, world, city, hold, save, oldsave, missions, content, tidings, lang, centre, tour, monkey, pack (without the pack); every screen by eye. `rites_probe` (1) and `text_probe` (6) fail only on the six recordings of item 44.

## Round 52: the shop (25 Dec 2026)

Rules: the GDD's "Monetization and fair play". Money buys time, convenience and looks; `shop_probe` buys every product and fails if one gives troops, resources, Faith, Sigils or Relics.

- **`Store`** (autoload, `scripts/game/store.gd`): products, prices, what is owned, `user://purchases.dat` (apart from the realm: a new realm or Age keeps it). `mode()`: *real* when Google Play knows the products, *test* in a debug build without them (nothing is charged, the shop says so), *closed* in a release build without Google Play. A purchase is granted once by its token, written down, then consumed (Ichor, Tithe) or acknowledged (looks, Starter Pact, Season Pass; the pass is consumed when its Age ends). Paid Ichor left over goes with the player into a new realm (`bought_ichor`; earned Ichor is spent first).
- **Products** (one-time products in the Play Console, exactly these ids; prices in EUR): `ichor_80` 0.99, `ichor_450` 4.99, `ichor_1000` 9.99, `ichor_2200` 19.99, `ichor_6000` 49.99, `ichor_13000` 99.99, `starter_pact` 1.99, `temple_tithe` 4.99, `season_pass` 9.99, `look_ember` / `look_tide` / `look_verdant` / `look_umbra` / `look_aurum` 4.99 each, `looks_all` 14.99. The shop shows Google's own price text once it answers.
- **`SeasonPass`**: 30 steps of 100 points (a Daily Rite 10, all five of a day 30, a milestone of the weekly event 20), a free and a bought side, paid late for steps already climbed; open gifts are paid out when the Age ends (`Game.new_season`).
- **`Skins`**: a god's look is a turn of his colours in `unit.gdshader` (`#ifdef SKIN`, through `Look.skinned`), of his lights, flames (`GPUParticles3D`: ramp, material and a small repainted sprite) and pictures (`skin_ui.gdshader`, `round.gdshader`). No new textures. `Skins.dress(node, domain)` after `GodLook.dress`. **`Trails`**: one `CPUParticles3D` a march, only while it walks near the camera.
- **`ShopScreen`** (`scripts/ui/shop_screen.gd`): `open(host, tab)`; ways in: the Shop medal, the Ichor in the top row, the menu; not before the tutorial ends; never opens by itself. Asks the age once; under 18 it closes at 50 euros a month.
- **`addons/play_store`**: own small Android library (Billing Library 8.0.0; the official Godot plugin's version-8 releases want a newer Android SDK and Kotlin than Godot 4.3's template). Built by `tools/build_android_plugins.sh` in the workflow only.
- **Not there yet**: purchases are checked on the phone only (the online server must validate every token), rewarded ads (need an ad account and a consent form), city themes. Never tried against the real Google Play: that needs the app and its products in a Play Console test track.
- **Pictures**: `tests/probes/shop_shots.gd` (every tab, `OWN=1` with things bought, `ONLY=trail|god|battle` for looks in the game; prints cut, tight or wide texts).

## Round 53: the last two bosses (25 Dec 2026)
- **The Drowned Choir, the Bone Bell** (`tools/blender/sculpt_bosses.py choir|bell`) have skeletons and clips `idle walk slash hurt cheer death` like Rotroot and the Tidelord: plain RiggedUnits, no `beast`,
  no lunge by code; `SLUMP` and `PACE` keep only the old ones, the pace is in `STRIDE`, the steps in `StepTimes`. The blow lands at 45% of `slash`. Their death ends where it should: `RiggedUnit.SINKS` keeps `_settle` off them.
- **How they move.** The Bell (22 bones): six feet stand on their points (IK from hip to claw, a claw leans over its point), three carry and three reach; the bell hangs in the cage and answers late, the tongue later still and
  stops at the rim. Blow: up on its hind legs, both front scythes come down and the bell is flung out before the ribs. Roar: tolls three times. Death: legs give, the cage breaks on the ground, the bell falls off its hook onto it and its
  light (a bone of its own) goes into the ground. The Choir (45 bones): twelve points down its middle are posed (`pose()` in `choir()`), everybody on it goes along; on the move a wave of lifting goes round the ring, a coil on the ground
  stays where it lies (`tread`). Blow: faces draw breath, the neck goes back, the great face comes down over its own coils with the jaw open. Every singer (10), nine arms, hair, beard and jaw have bones.
- **The Choir's body**: each singer has shoulders, ribs and arms pressed into the serpent, a wet winding sheet in bands with faces under it, chain, weed, glaze cracks and tears on the masks. 14,101 triangles (was 14,085), one 1024 px set.
- **sculpt.py**: relief 10 wet cloth, 11 chain, 12 crazed china; `P.paint` a brush over the weights (the jaw); `P.keep` parts that stay whole: what lies inside another part is thrown away, which left holes when the two moved apart.
  `keys(t, rows)` takes "in" / "out" at the end of a row. Mind the loop variables in a clip function: a channel that never changes is not written, so a mistake there is silent.
- `foot_tips.gd` knows the claws' points and the undersides of two coils (the joints are far above them). `battle_film.gd` takes `EVERY=1 COUNT=240` for a video. Portraits and cards of the two rendered again (`render_subjects.gd`,
  `compose_portraits.py`, not `portraits.sh`, which would set the figures back to quality 0.9).
- **Checked**: motion_probe (blow off by -0.09 s Choir, -0.01 s Bell; the ground slips 0% under both walks), check_scripts, units, loop, pace, steps, silence, battle, behemoth, content, troops, quality, blend (no pop from either);
  every clip and both bosses' battles by eye. Not checked: a phone, and nobody has listened to the Choir's new footfalls (`step_heavy`, twice a cycle).

## Round 53: Godot 4.7.2 (25 Dec 2026)
Why: Google Play takes new apps only with target Android 16 (API 36) and libraries for 16 KB memory pages; Godot 4.3's
library is not built for those. Engine: 4.7.2 stable, templates from the same release. Everything below is what the move needed.

**What looked wrong and why** (read this before the next engine move)
- **Models**: from 4.5 on Godot keeps nodes between the bones of a GLB as nodes of their own. Our GLBs are imported fresh on every
  clone (their `.import` files are not committed), so they got that new behaviour: riders vanished, horses, Husks and Ashmaw grew to ten
  times their size. `project.godot`, `[importer_defaults]`: `scene={"gltf/naming_version": 1}` keeps the old way. Do not remove it.
- **Colours**: `uniform vec3 x : source_color = vec3(...)`. 4.3 forgot to turn such a **default** from sRGB into linear, 4.7 does it: every
  colour nobody sets from a script became darker (the sea navy, turf on the cliffs). The defaults in 19 spatial shaders are now written as the
  sRGB value of the old number, so the picture is the same. From now on write defaults as you would pick them in a colour picker.
- **Text**: 4.7 gathers letters into one draw call by itself and sizes them for the window's scale; `FastText`'s copy of Label and Button
  was not sharper or cheaper any more (map 213 draws against 211, city panel 353 against 390, gallery 409 against 407) and drew blurred letters in a
  scaled window. It draws only plaque lines now (`FastText.line`), in the size they have on the screen.
- Glow, tone mapping, fog and shadows needed nothing: everything about them is set in `Look`, none of the changed defaults is used.

**Android**
- One action for all workflows: `.github/actions/godot-android` (engine, templates, keystore, plugins, `SLIM=1` import). **The engine's version is
  there and nowhere else in the workflows.** The versions of the plugins follow Godot's template (`config.gradle` in `android_source.zip`): AGP 8.6.1,
  Gradle 8.11.1, JDK 17, compileSdk 36, build tools 36.1.0, `org.godotengine:godot:4.7.2.stable`. Target 36 and minimum 29 (Android 10, Godot's
  minimum for Vulkan; it was 24) come from Godot's defaults: the presets leave them empty.
- **`android-apk.yml`**: every push as before (arm64 test APK, plugins checked, extra pack, release `test-apk`), and now it fails when the target is
  not 36 or a library does not suit 16 KB pages (`tools/check_pages.py`, `zipalign -P 16`).
- **The bundle for Google Play**: run the same workflow by hand with `release` on, a version code higher than the last one uploaded, and a version name.
  Preset "Android release" (written by `tools/packs.py`): the whole game in Godot's install-time asset pack, nothing to fetch. Signed with the upload key
  when the repository has the secrets `ANDROID_UPLOAD_KEYSTORE` (the file as base64), `ANDROID_UPLOAD_ALIAS`, `ANDROID_UPLOAD_PASSWORD`; then the .aab lies in
  the draft release `play-bundle`. Without them it is signed with a throwaway key, checked (bundletool, target, pages, everything inside, the size a
  phone downloads) and thrown away. No key is ever committed.
- **`android-run.yml`**: the game for x86_64 on an emulator, played by touch (`tools/android_run.sh`): title, new realm, opening left with Android's back
  button, a god's card, the first city, home and back; then a realm of day 20 (island, city) and a raid (the battle starts by itself). Fails on a crash, "not
  answering", a script or shader error or an empty picture. Pictures and log: prerelease `android-run`, look at `00_sheet.jpg`. The realms and the places to
  tap come from `tests/probes/android_run_files.gd`, so they move with the interface. It takes Google's image with 16 KB pages where there is one.
  The debug build prints `SCENE res://...` for it (`GameSettings`).
- **Android 15 and 16**: an app for them is always drawn to the edges, under the camera hole too, where our buttons stand; up to 4.3 there was a black strip
  beside it. The small plugin `ScreenEdges` (in the notifications library) keeps that strip: the game's window ends at the hole. Bars stay hidden (immersive mode).
  Back: Godot answers the new back gesture itself and still sends `NOTIFICATION_WM_GO_BACK_REQUEST`. Landscape stays fixed on tablets too: games are
  exempt from Android 16's rule (`package/app_category` = Game). Exact alarms: as before, not asked for on Android 14 and later; attack alerts come a little early instead.
- **Billing Library stays 8.0.0** (Google takes it until 31 Aug 2027). 8.1 and later would fit the new template.

**Measured, 4.3 -> 4.7.2**
- Pictures: 21 screens side by side, `docs/godot_shots/engine47.jpg` (4.3 left). 3D scenes are 1-1.5 of 255 lighter in green and blue (not the glow, tried
  without; the cause was not found), nothing else moved but lines of text that are a hair narrower. With the phone's textures (`tools/phone_view.sh`) the same.
- Draw calls: map 217 -> 213, whole island 298 -> 299, city 188 -> 181, battle 408 -> 406, city panel 434 -> 392, gallery 516 -> 409. Texture memory within 3 MB.
- First GitHub build: APK 178 -> 186 MB (engine library 24 -> 28 MB, the rest support code), extra pack 113 -> 112 MB, 11 minutes as before. `SLIM=1` works unchanged
  (981 files, 432 -> 263 MB, about 3 minutes).
- Probes: all of the Round 51 list, shop, tour, monkey, age, oldsave, pack without the pack: green; `rites_probe` (1) and `text_probe` (6) fail only on the
  recordings that were missing on this branch. New in 4.7: a `-s` script is compiled whole before the autoloads exist, so a probe must not name a class that
  names `Game` (MapProps, GodLook, MarchView, Gallery...): use `load("res://...gd")`. `monkey_probe` may print "Lambda capture ... was freed": every such lambda
  checks its object first.
- **The black title of the first emulator run was Swappy**, the frame pacing Godot uses on Android since 4.4: its present call failed (`VkResult error 5`) and the
  game stood still; without it the game plays. `project.godot` now has `window/frame_pacing/android/enable_frame_pacing=false` for **every** APK: nobody
  here can try a phone, a black screen at the start is the worst fault there is, and without Swappy frames go out as they did up to 4.3, which ran on a real phone. What
  it costs: frames may come a little less evenly, most at 30 a second (battery saver). Switch it on again only with a phone at hand.
- **The washed-out scenes on the emulator are the emulator's fault, not a phone's.** Colour textures came out as if they were not sRGB: with `source_color` taken off the
  textures here, twelve sampled points match the emulator within 3 of 255 (without: up to 85 off), and what uses no colour texture (the sea) was right all along.
  Light, tone mapping, adjustment, quality and the phone's sky settings change nothing. Cause: Godot stores a texture as plain ETC2 and looks at it through an sRGB view;
  the emulator's software GPU (SwiftShader, `ImageView::getFormat`) unpacks ETC2 into a copy and reads that copy in its own, plain format. A phone's GPU reads ETC2 itself, through
  the view. So nothing changes in the game; `android-run.yml` builds its APK with ASTC in place of ETC2 (`SLIM_FORMAT=astc`), which takes another way through the emulator.
- **Colour chart**: `tests/probes/android_chart.gd` prints what a renderer makes of known colours, formats and lights (`CHART` lines, also at the head of the emulator's
  `result.txt`, with a verdict for each texture format). When a device's picture looks wrong, compare those lines first. Here: `godot --path . res://tests/probes/AndroidChart.tscn`.
  A debug build on Android opens the scene named in `user://open.txt` once.
- The emulator run switches the camera hole on before the start (switched on later, Android restarts the app) and keeps a picture and the stacks of all threads when a tap does nothing.

## Online client (25 Dec 2026)
The first half of the online world on the phone: the connection, the player's own state and every screen that is not the map. The one-player game is untouched and needs no network. `server/PROTOCOL.md` is
the contract with the server, `scripts/net/online.gd` the one between this half and the map view (`scripts/world/online_map.gd`, scene `res://scenes/world/OnlineMap.tscn`).

- **`Online`** (autoload, `scripts/net/online.gd`) stands still until a screen calls `start()` (this phone has an account) or `found(name, domain, answer)` (first visit: makes one, then `join`). It keeps `me`, `chunks`, `others`, `season`, `land`,
  `lines` (chat) and says what changed by signals. `ask(command, d, answer, quiet)`: an order gets a key by itself. No answer in 10 s: asked again under the same key; again none: the line counts as dead. After a lost line it comes back
  (0.5 s to 15 s, `resume`), and every order without an answer is asked again under its old key, so nothing is paid twice. An order given while the line is down waits 20 s for it, then is refused with words. What comes faster than the
  server allows waits here (`PACE`). `now()` is the world's time from `ts` only and never runs backwards.
- **The account** is a secret in `user://online_key.cfg` (`OnlineAccount`), one for each world's address. Never print it. Deleting the app's data loses the city: signing in with Google (Nakama) is a later step.
- **The address** is the project setting `godseed/online/url`, empty by default: then the title shows nothing in a player's build, and in a debug build a closed door with an "Address" button beside it (`user://online.cfg`;
  `GODSEED_ONLINE_URL` in front of a probe wins). A player's build only speaks `wss://`.
- **`OnlineLand`** (the land, kept as a file by its hash), **`OnlineRules`** (the game's own tables read against `me`: costs, times, why something is closed; for showing only), **`OnlineWords`** (a text for every error code, marches, letters,
  the rules of a name). None of them names an autoload.
- **`scripts/ui/online/`**: `online_gate` (the door: sign in, or name and god), `online_hud` (`OnlineHud`, the layer over map and city), `online_page` (the big card with tabs; it is built again when a section of `me` it `cares` about
  changes, never while somebody writes), `online_kit` (rows, buttons that fit, writing lines, `clock` and `timer` that follow the world), `online_cards` (site, player card, march, incoming attack), `online_army` (composer, training,
  marches, guests and wounded), `online_god`, `online_mail`, `online_alliance`, `online_chat`, `online_menu` (menu, season, find a player, hold cards), `online_account_card` (save my data, blocked players, delete).
- **Your city online** (`online_city.gd`, `scenes/city/OnlineCity.tscn`) extends `city_view.gd`: the same scene, plots, building cards and Academy. `city_view.gd` asks everything about its city through the small functions under "whose city"
  (`_lv`, `_stage`, `_have`, `_why_not`, `_try_build` ...): `Game` answers them in the one-player city, `Online.me` here. A new building card in `city_view.gd` must ask the same way.
- **For the map view.** Add `OnlineHud.new()` to the scene. Call `OnlineHud.open_site(id)`, `open_city(id)`, `open_march(id)`, `compose(kind, {"site": id} | {"city": id})`; listen to `home`, `whole_world`, `show_tile(q, r)`; ask
  `hud.over(point)` before a touch is the map's, `hud.back()` for Android's back; take `OnlineHud.pending` ({"q", "r"} or empty) when the scene opens. `OnlineHud.arrive(tree)` stops the one-player clock, `leave_world(tree)` starts it.
  A small map beside the two medals must hide while a panel is open (`panel_opened`, `panel_closed`): with larger text the panel begins 357 from the left edge, and
  notices then stand over the medals. The class of the cards is `OnlineCards`; `OnlinePlaces` is the map's.
- **Test world**: `server/tools/local_world.sh start [-bots n]` (own PostgreSQL in /tmp as an unprivileged user, the world service, bots), `restart [-kill]`, `admin 'speed?x=100'`, `stop`.
