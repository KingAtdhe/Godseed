# GODSEED — Handoff (state as of 8 Dec 2026, evening)

Everything a new chat needs to continue GODSEED. Assets live on branch `claude/godseed-assets` of `KingAtdhe/Godseed`.
Work happens on `claude/godseed-assets`; `main` is updated only when Saba says yes for that round. Last update of `main`: 13 Dec 2026 (everything up to divine powers and Aspects).

## 1. The game
- **GODSEED**: 4X mobile strategy, mythic fantasy, real-time persistent shared server map (Rise of Kingdoms-style), 3D stylized.
- **Engine**: Godot 4 (mobile renderer), Android first. Art in Blender.
- **Game Design Document**: Claude Docs, "GODSEED — Game Design Document": https://claude.ai/artifact/Trz2iedDziSNTMErZKM4qt (doc id `d9883215-aa19-4c9b-b7a0-055b7acf1b7f`). Tabs: Design, Content, Balance.
- **GDD questions decided (14 Dec 2026):** server Nakama (the world simulation as its own Go service beside it), seasons of 8 weeks, Ember the first domain. Also decided: landscape orientation; champions keep their progress across seasons. Still open in the doc (need Saba): publisher account, name check.
- **Phase 1 content**:
  - Ember god: Flameborn (Awakened), Ember Seed, Ember Sapling.
  - T1 troops: Militia, Outriders, Slingers, Rams.

## 2. How models are made now (agreed workflow)
1. Claude writes an image prompt for the asset.
   - Single subject, plain white background, no shadow.
   - Characters in an A-pose.
   - Weapons and props as separate images.
2. Saba generates the image, then makes the 3D mesh herself with an image-to-3D tool (she has used Tripo, Hunyuan-style Spaces and paint-3d.dev).
3. She sends the mesh, textured or untextured, plus the image it came from.
4. Claude finishes it in Blender:
   - **Inspect first:** normals, duplicates, non-manifold edges, scale, orientation, origin. Fix only what's needed.
   - **Polycount:** reduce to the mobile budget. The whole character is ≤ 30k tris; props are 2–5k.
   - **Textures, if the mesh is untextured:** UV, then project the concept image onto the mesh and bake 2048 (props 1024) BC / ORM / N / E maps (`tools/blender/projtex.py`). Symmetric parts use a mirrored projection. Unseen sides get a matching procedural fill.
   - **Rig:** bone-heat weights on a voxel proxy, transferred to the game mesh. Props are rigid on their own bone.
   - **Animate:** IK control rig, baked to FK keys, exported as named clips.
   - **Export:** GLB, +Y up. Re-import to validate.
   - **Deliver:** renders, turntable and preview videos.
5. Rules Saba set:
   - She doesn't run tests or recordings herself; Claude checks with its own renders.
   - Claude acts without asking for permission on requested work.
   - Animation previews go out as videos.
   - Claude says honestly when something isn't achievable in the headless setup.
   - Sculpt brushes are not available headless.
   - Claude's own scripted modelling fell far short of her concept, which is why meshes now come from her.

## 3. Status
### Flameborn: v2 (10 Dec 2026), redone by the pose/animation rules
- **Game asset:** `art/flameborn/Flameborn_anim.glb`.
  - **Meshes:** `SM_Flameborn` (23,599 tris), `SM_Flameborn_Helm` (4,200, rigid on the head), `SM_Flameborn_Greatsword` (2,200).
  - **Nodes:** rig `ARM_Flameborn`, plus the `FX_FireCrown` empty on the head for the fire effect.
- **Clips (8):** AN_Flameborn_Idle / Walk (0.93 m/s) / Draw / CombatIdle / Attack / Sheathe / Cast / Death.
  - The sword rides on the back in Idle, Walk, Cast and Death, and is in both hands in CombatIdle and Attack.
  - Draw and Sheathe switch between the two.
- **Build:** `tools/blender/build_flameborn.py`, which writes `art/flameborn/blend/flameborn_anim.blend`. The v1 `flameborn_game_anim.blend` is kept only as the source of the skin weights.
- **Docs:** stance blueprints, clip breakdown and QA numbers are in `docs/blueprints/flameborn.md`.
- **Godot TODO:** the fire crown (GPUParticles3D and an emissive flame material on `FX_FireCrown`).

### Phase 1 troops and Ember assets: v2, redone by Saba's rules (8 Dec 2026, late)
- **Rules followed:**
  - the blender-skills pipeline;
  - the "Advanced Blender modelling requirement";
  - the pose/animation brief (`/topics/pose-quality-prompt` in memory): blueprint first, biomech check from front/side/3/4 renders, IK-planted feet, anticipation/action/recovery, and QC on every clip.
- **Per-unit docs:** `docs/blueprints/` holds each unit's reference analysis, stance blueprint and QA verdict (militia.md, slinger.md, outrider.md, ram_sapling_seed.md).
- **Sources:** Tripo GLBs in the draft GitHub releases ("Godseed models" and the 3rd-batch release), not in git.

| Asset | Game file | Mesh | Clips (AN_ naming) |
|---|---|---|---|
| Militia | `art/militia/Militia_anim.glb` | body 8,790 tris (100 % quads), spear 3,098, shield 2,242 | AN_Militia_Idle/Walk (0.94 m/s)/Attack/Death |
| Slinger | `art/slinger/Slinger_anim.glb` | body 9,000 (decimated, keeps the tunic slit), sling 2,000 | AN_Slinger_Idle/Walk (1.13 m/s)/Attack/Death |
| Outrider | `art/outrider/Outrider_anim.glb` | horse 10,058 (quads), rider 7,926 (quads), lance 3,198, reins (new) | AN_Outrider_Idle/Move (trot 1.75 m/s)/Attack/Death (60 f) |
| Ram | `art/ram/Ram_anim.glb` | 8,000 (rigid hard-surface, split parts) | AN_Ram_Idle/Move (1.2 m/s)/Attack/Death |
| Ember Sapling | `art/ember_sapling/Ember_Sapling_anim.glb` | 8,382 (quads) | AN_Ember_Sapling_Idle/Walk/Attack/Cast/Death |
| Ember Seed | `art/ember_seed/Ember_Seed_anim.glb` | 5,000 (rigid) | AN_Ember_Seed_Idle/Hit/Death |
| Ember altar | `art/ember_seed/SM_Ember_Altar.glb` | 4,000 | static |

- **Conventions:** 30 fps, GLB +Y up, characters face glTF +Z.
- **Root motion:** none; every clip is in place and the engine moves the unit at the speed listed.
- **Seed on the altar:** seed origin at z = 0.528 (12 cm below the altar top).
- **New tools:**
  - `bake_asset.py`:
    - `method: quadriflow` = voxel shell → QuadriFlow → shrinkwrap → bake;
    - `clean_shaft` / `clean_wraps` repaint generator "double strand" shafts;
    - margin 16 px, extended.
  - `locomotion.py`:
    - leg IK targets and rolled feet (heel/ball pivots);
    - `walk_keys` (contact/down/passing/up, stance foot at ground speed).
  - `horse_gait.py`: hoof IK and the in-place trot.
  - `troop_anim.py`:
    - `make_clip_baked` (interpolates the spec per frame and solves IK per frame);
    - `legs`/`chains`/`flat`/`align` specs;
    - `grounded()` and `blend_specs()` for falls;
    - a robust IK pole calibration.
  - `humanoid_rig.py`:
    - ankle depth taken from the shin;
    - sole verts belong to the foot;
    - `unify_seam_weights`.
  - QC tools:
    - `qc_anim.py`: feet height and sliding, prop clipping, stretch;
    - `qc_deform.py`.

### v3 fixes from Saba's review (8 Dec 2026, night)
- **Slinger legs:**
  - the shoes already point 12° out in the mesh and the clips added more on top (duck feet);
  - the knee joint was too low, with a soft rubber-hose bend;
  - the knees did not track the toes.

  Fixed with the foot bones along the real shoe axis, the knee at 0.35 m, `HR.sharpen_knees`, and the IK pole following the
  foot direction (`locomotion.leg`, shared by every unit). The death's top leg now falls forward, and every frame is on the floor.
- **Outrider:**
  - reins modelled (horse-skinned, `rein_hand` bone baked onto the left fist);
  - lance re-centred on its shaft and held in the fist (it was 21 cm off);
  - couched-lance charge;
  - new death: the horse kneels, folds and rolls; the rider is thrown forward over the neck, lands and rolls onto his back; the lance falls separately; the reins drop onto the withers.

  Details: `docs/blueprints/outrider.md`.

### v4 Slinger legs (8 Dec 2026, night)
The posed legs were twisted, not the mesh. The rest knee sat behind the hip-ankle line, so the IK rolled each leg
50–100° and the ankles pinched. The knee landmark is fixed, the crotch zone narrowed, and knee bends are limited by
solving the pelvis height. Idle legs are now exactly the modelled legs. Details and numbers: `docs/blueprints/slinger.md`.

**Shared tools:**
- `troop_anim.clean()`: no scale on pose bones.
- `locomotion.POLE_MODE`: 'classic' by default, so the Militia is unchanged; the Slinger uses 'forward'.
- `humanoid_rig`: `sharpen_knees`, and `crotch_w` in the landmarks.

**Twist check on the other units:** Militia ankles ≤ 27°, Outrider rider elbow ≤ 29°. Both are moderate and were left as they are.

### v5 Slinger body mesh (9 Dec 2026)
The "one deformed leg" came from the mesh, not the animation. The QuadriFlow retopology had closed the tunic slit over
the left thigh into a dark pocket, which the bake turned black and glossy. Re-baked by decimating the source instead:
9,000 tris, slit preserved. The rig was rebuilt on the new mesh.
- **New tools:** `fix_bake_holes.py` (repairs bake misses from the closest point on the source) and `fix_pockets.py`
  (experimental; it shards on folded geometry, so prefer re-baking).

### Full audit (9 Dec 2026)
Every unit was checked with new tools, then by eye on contact sheets.
- **`audit_bake.py`:** finds bake-miss texels per mesh.
- **`inpaint_bake.py`:** fills bake misses from their neighbours and flattens inward normals.
- **`audit_anim.py`:** per clip, checks the floor, pops, loop seams, stretched edges, joint twist, hyperextension and bone-scale drift.
- **`render_spots.py`:** close-up renders of suspect spots.

**Fixed:**
- **Bake misses on all 12 meshes:** black or glossy texels (0.2–3 % per mesh) and inward normals.
- **Pops:**
  - Militia: the spear swing at the start of the attack, and standing back up mid-fall in the death (new sit-back → roll fall).
  - Outrider: the lance snapping at release, and a too-fast throw.
  - Slinger: the whirl start.
  - Sapling: the slam.
  - `make_clip_baked` now blends poses joint by joint when two keys use different constraints.
- **Sinking:** Ram death (64 cm), Sapling death (28 cm) and the Sapling attack and walk (3–5 cm). All are now grounded, and `TA.clamp_floor` keeps every frame of every clip at or above the floor.
- **Horse:**
  - the stirrups shredded when a foreleg moved, so they are now rigid on the body and leg weights are limited to the leg column;
  - stretched edges dropped from 795 to about 300 (the rest is mane/tack overlap);
  - the rider's feet now rest in the stirrups.

**Intentional:** the Ember Seed sinks into the altar in its death.

### Fixes from review round 2 (9 Dec 2026)
1. **Slinger:**
   - he now slings a real stone (`SM_Slinger_Stone`, bone `stone` under `weapon`). It rides in the pouch, leaves at the release (f35), flies about 5 m and vanishes, then is reloaded when the sling hangs again at the end;
   - his left hand rests on the stone bag in idle, walk and recovery (`ikrel`, a body-relative IK target in `troop_anim`) and comes off for balance during the throw.
2. **Slinger death:** he drops to his knees, topples forward and lies flat on his front, arms out, head turned. The old end pose lay on its side propped on a stiff arm, so the body hung in the air.
3. **Outrider:**
   - the rider was rolled 23° sideways on the saddle since v3, because his rig parent was evaluated after `matrix_world` was set. He now sits upright facing forward, with an assert in the build;
   - the rein hand is centred over the withers.
4. **Horse legs:** each leg segment is rigid, with a 3 cm blend only at each joint. The old distance weights smeared over 10–20 cm and made the legs bend like rubber.
5. **Ram:**
   - the source mesh was tilted with the back wheels 10–12 cm in the air, so the build now levels it on its wheel bottoms;
   - the wheels roll forward (the sign was reversed);
   - the death falls apart: the wheels pop off and lie flat, the ram head drops, the wagon crashes onto its belly and the roof (a new `roof` part) slides off.
6. **Ember Sapling death:** it leans, its roots tear up, and it topples and lies flat on the ground.

### Godot project (10 Dec 2026)
- **Project:** `project.godot` at the repository root (Godot 4.3, Mobile renderer). See `docs/GODOT.md`.
- **Contents:** unit scenes for all seven characters, the `Unit` script, Flameborn's fire crown (GPU particles on `FX_FireCrown`), and the Unit Showcase test scene with a walk test.
- **Status:** written without running Godot (running the downloaded binary was blocked here). It still needs a first open in the editor.

### Waiting on Saba
- **Source images** for the 2nd and 3rd batches were not uploaded (the 3rd batch is the draft release with lava rock, villager and whip = Seed, Slinger, Sling).
- All Phase 1 models are now done.
- **Upload method:** zip the files and attach them to a GitHub release (https://github.com/KingAtdhe/Godseed/releases/new; use desktop view on the phone). Claude downloads release assets with `gh api -H "Accept: application/octet-stream" repos/KingAtdhe/Godseed/releases/assets/<id>`.

### Earlier attempts (superseded, kept only as history)
Claude's own scripted/box-modelled versions of Flameborn, Seed/Sapling and the T1 troops. Don't reuse them.

## 4. Image prompts
The rules for these prompts:
- Saba's generator accepts **300 characters at most**, so keep prompts under 200.
- Anything that moves on its own is a **separate model** (weapons, shields, rider vs horse).
- **No fire in the meshes:** flames are done as FX in Godot.

Used for the last batch (done):
- **Slinger (redo)**
  > One slinger only, full body, front, A-pose, white background. Ochre tunic, red hood and short cape, linen sleeves, wrapped shins. Leather sling cord hanging from right hand, no lantern. Stylized 3D mobile game unit.
- **Sling**
  > One leather sling only, lying flat and straight, top view, white background. Two long thin leather cords joined by a small leather stone pouch in the middle, a finger loop at one end. Stylized 3D game asset.
- **Ember Seed (redo)**
  > One fire seed only, standing upright, 3/4 view, white background. Black obsidian teardrop, pointed tip up, glowing orange lava cracks, four short root claws at base. Not an insect. Stylized 3D game asset.

Tips for the generator:
- Choose HD rather than Smart/low-poly, so the bake has detail to capture.
- Use an A-pose or T-pose.
- No auto-rig, because Claude rigs.
- Export as GLB with PBR textures.

## 5. Tools (`tools/blender/`)
- **Running them:** headless Blender as the Python module `bpy` 5.3 (`pip install bpy --break-system-packages`). Run them as `python3 tools/blender/<script>.py`. Paths point at `/home/claude/godseed`.
- **Pipeline for a new generator mesh:**
  - `inspect_preview.py <glb> <outdir>`:
    - geometry report: non-manifold edges, duplicates, islands, normals, transforms;
    - front, 3/4 and back preview renders.
  - `bake_asset.py '<json>'`, high → game-ready low. Steps:
    - merge the seam splits;
    - optionally cut one part out (`island`, `island_side`, `cut_boxes`);
    - align (`align_long`, `rot_z`), scale and set the origin;
    - decimate;
    - UV;
    - bake BC/ORM/N (+E);
    - export the GLB and re-import it to validate.
  - `compare_sheet.py`: high vs low comparison sheet.
- **Rigging and animation:**
  - `humanoid_rig.py`: Flameborn-layout humanoid rig. Landmarks are measured from the T-pose mesh, or passed in for other poses (see the rider). Weights come from bone heat on a voxel proxy and are then transferred.
  - `troop_anim.py`: pose and keyframe helpers. Rotations are written about the armature axes (X = left, -Y = forward, Z = up); `<bone>@loc` translations; `aim` for prop bones; `make_clip`; `mirror`.
  - `build_militia.py`, `build_horse.py` → `build_outrider.py`, `build_ram.py`, `build_sapling.py`, `build_slinger.py`, `build_seed.py`: one script per asset (rig + clips + export).
  - `qc_deform.py <blend>`: per-clip stretch report.
  - `render_clips.py <blend> <out> sheet|video [clips] [step]`: QC pose sheets and MP4 previews, with multi-rig support.
- **Flameborn-era scripts:** `fb3_mat.py` only. The other scripts from the Flameborn work were never committed.

## 6. Next steps
1. **Done (10 Dec 2026):** battle sandbox in Godot. It has mobile camera, selection, orders, combat with clip-timed hits, sling stones, impact FX, Flameborn's Fire Burst, Sapling bud flames and a win/lose loop. See docs/GODOT.md. Verified by Claude in Godot 4.3 (headless probes and Vulkan screenshots; see GODOT.md). Not yet tried on a phone.
2. Phase 1 art is complete. New units: follow section 2 and the scripts above. Always run the seam/stretch QC and four-side close-ups before sending videos.
3. **Done (10 Dec 2026):** world map v1 (main scene). It has the island, the Sanctum, cities, camps, fields, marches (gather and attack), training, camp battles and loot. See docs/GODOT.md.
4. **Next gameplay:**
   - unit production at the Ember Seed;
   - a resource node;
   - a minimap;
   - Fire Burst targeting (drag to aim);
   - balance pass on the stats table in GODOT.md.
5. **Asset image prompts for the whole launch:** the Claude Doc "GODSEED — Asset image prompts" (https://claude.ai/artifact/5NVQqpxYz547sLJS9fcBiF). It covers the world map, gods, troops T2–T5 and elites, champions, city buildings, the Hollow and icons. Saba is generating the images.
5. **Done (12 Dec 2026, on main since 13 Dec):** world map art. Hand-painted terrain textures, and every site uses its Tripo model (see GODOT.md "World models"). Trees are Tripo pines and oaks. Left: SM_AllianceFortress and SM_StoneBridge wait for alliances and rivers.
6. **Done (13 Dec 2026, on main):** all characters in game (troops T1-T5, elites, champions, gods, Saplings) with weapons and riders; minimap, Seed training in battle, Fire Burst aiming, GDD balance with tier unlocks; music and 24 sound effects; icons and portraits in the UI, skill / capture / stage-up effects; Tempest and Leviathan animated procedurally; rivers with stone bridges. See GODOT.md "Characters in game".
7. **Done (13 Dec 2026):** phone performance pass (compressed textures, far LODs, cheaper shadows) and the Android test APK from GitHub Actions (release `test-apk`). See GODOT.md "Phone performance".
8. **Done (13 Dec 2026, on main):** the Hollow in game. Real Hollow monsters hold lairs, Passes and shrines (Husks, Stonegrubs, Rotwings, Hollow Knights, Dreamweavers, Pass Guardian, Tidelord), each with its trait, plus a Behemoth raid lair in the Heartlands with a different Behemoth each day. 8 Hollow models rigged with Tripo (mixamo, free presets). See GODOT.md "The Hollow".
9. **Done (13 Dec 2026, on main):** game shell. Title screen, saving with time away, welcome and welcome-back cards, in-game menu, settings (volume, graphics, battery saver), Android back button. See GODOT.md "Game shell".
10. **Done (13 Dec 2026, on main):** divine powers and Aspects (15 powers, the Aspect trees, effects in battle and on the map). See GODOT.md "Divine powers and Aspects".
11. **Done (13 Dec 2026, on main):** city screen (buildings, builders, production, research, hospital, march size, the Sanctum stage gate). See GODOT.md "City screen".
12. **Done (13 Dec 2026, on main):** textures for every untextured surface (12 ElevenLabs tiles). See GODOT.md "Surface textures".
13. **Done (13 Dec 2026, on main):** graphics quality pass: blended ground with normal maps, generated normal maps for all 12 tiles, city building textures at 1024 px (and the fresh-clone untextured-city import bug fixed), blob contact shadows, glow, grading and vignette, toned-down grass / snow / lava, dirt-and-stone empty plots, capped city labels. See GODOT.md "Graphics quality pass".
14. **Art direction (13 Dec 2026, on main):** the Claude Doc "GODSEED — Art direction" (https://claude.ai/artifact/7maYnRJUVXmbYTojPs3HCq) sets the look; its plan runs in 7 steps. Step 1 (one hand): city buildings colour-matched, wall / tower / gatehouse models. Step 2 (city layout): fenced yards, curving streets, houses and trees, the Seed before the Sanctum. Step 3 (light): sky ambient, rim light, corner shade, the Seed's divine light pool, stage mood. Step 4 (life): smoke, banners, birds, villagers, cloud shadows, battle weather. Step 5 (battle readability): blue / red rings, hit flash, bigger sparks, dressed field edges, calmer ember ground. Step 6 (UI skin): stone-and-gold theme on every control, press animation. Step 7 (style tail on prompts) is a standing rule. See GODOT.md "Art direction" steps 1-6. Decided: bright start city; you blue / enemies red. All 7 steps of the plan are done (on main since 13 Dec 2026). After that (on main since 14 Dec 2026): lighter empty lots, building level looks (plinth and banners from level 10, braziers and divine light from level 20), UI audit probe.
15. **Done (14 Dec 2026, on main):** balance pass with a measuring probe (`tests/probes/balance_probe.gd`): fixed tier 2-5 melee striking every 6.8 s (a third of their damage), added squad rally. See GODOT.md "Balance pass".
16. **Done (14 Dec 2026, on main):** grand level-20 models for the Sanctum, Farm, Lumber Camp, Temple, Barracks, Archery Range and War Camp; the GDD's open questions settled (Nakama, 8-week seasons, Ember first). See GODOT.md "Art direction, step 6" (grand models).
17. **Done (14 Dec 2026, on main):** grand models for the other 17 buildings, so all 24 have one; GDD: landscape, champions keep progress across seasons.
18. **Done (14 Dec 2026, on main):** city draw batching (`Batch`): a fully grown city 1,076 -> 470 draws. See GODOT.md.
20. **One-player game, the missing parts (Saba, 14 Dec 2026: finish the game first, online later; on main since 15 Dec 2026), in order:** (1) first session: **done**, see GODOT.md "First session"; (2) Daily Rites: **done**; (3) Ichor and speed-ups: **done**; (4) champion growth, gear, ruins, Sigils, Relics: **done** (GODOT.md "Daily Rites, Ichor and speed-ups" and "Champions grow; ruins"); (5) the season calendar against computer players: **done** (GODOT.md "The season against computer rivals"); (6) weekly events and comeback gifts: **done** (GODOT.md "Weekly events and the Return Gift"). Not for one player (need the server): alliances, chat, attacking real players, the shop and Season Pass, late-joiner catch-up. City defence against rival lords: **done** (GODOT.md "City defence"). Champion talents, the Codex and the stage scenes: **done, on main** (15 Dec 2026, GODOT.md "Talents, the Codex..."). The second champion in a march: **done**.
22. **Content, first part (15 Dec 2026, on main):** weekday event cycle and Behemoth Raid, story chapters per Age, mail, notification planning (delivery needs an Android plugin and the Gradle export). Next: power and building sounds, domain music, god growth looks and Aspect parts, god voice sets. See GODOT.md "Story chapters, mail and notifications".
23. **Content, second part (15 Dec 2026):** a sound for each of the 15 god powers, a building-done chime and a mail chime; a 90 s music theme for each domain (world map and city play their god's theme, falling back to the world loop). All ElevenLabs; transcription confirmed the themes have no sung words. Next: god growth looks and Aspect parts, then god voice sets. See GODOT.md "Power sounds and domain music".
24. **Content, third part (15 Dec 2026):** the god grows in the city (Seed, Sapling on the altar, then the body on the plaza at 6 / 12 / 20 m) and in battle (x1.15 / x1.3); Aspect parts: an aura for the Sapling pick, 10 head pieces and 10 back pieces (Tripo, baked with full PBR maps). Next: god voice sets (ElevenLabs, in batches). See GODOT.md "God growth and Aspect parts".
25. **Content, fourth part (16 Dec 2026):** god voice sets, first batch: 12 voiced lines per god (60, plus the 5 intro lines re-voiced in the same voices), played on city entry, stage up, Aspect pick, power cast, march out, battle end. Next batches: per-body and per-Aspect lines toward the GDD's 30-60. See GODOT.md "God voice sets, first batch".
26. **Economy pass (16 Dec 2026, on main):** stocks no longer pile up (lower Timber / Stone / Ore output and lair loot, slower production growth), power ranks 2-5 bought with Faith after Ascendant, a resource ledger in the pacing simulation. Pacing unchanged (Ascendant day 36, Sanctum 25 on day 55). See GODOT.md "Economy pass".
27. **Save fixes, Android notifications, voices batch 2 (16 Dec 2026, on main):** the shell probe is repaired and passes; four real bugs fixed (save times rounded by up to 83 minutes, only 8 h away counted, time in the background lost, the army lost when closing during a city defence). Phone notifications: own `LocalNotification` plugin, Gradle APK in the workflow, not tried on a phone. 60 more god lines (per Aspect and per body), 1,611 ElevenLabs credits, about 5,600 left until 13 Jan 2027. See GODOT.md "Saving and time away, repaired", "Phone notifications on Android", "God voice sets". Next: ask for the notification permission after the first long build (GDD), an app icon (the project has none), voices batch 3.
28. **Notification offer, app icon, voices batch 3 (16 Dec 2026, on main):** the city asks once, after the first build of 15 minutes or more, whether the phone may notify; the Ember Seed is the app icon; 60 more god lines (city chatter, builds, raids, season beats), so every god body has 33 lines. About 3,200 ElevenLabs credits left until 13 Jan 2027. See GODOT.md "Phone notifications on Android" and "App icon".
29. **GDD gap round (16 Dec 2026, on main):** rival attacks that can win, the Wounded god, the Rite of Rebirth, saved marches, subtitles, accessibility settings, scrolling panels. See GODOT.md "Rules and settings the GDD asked for" (its last line lists what is still open). Next: the download size, then languages.
30. **Play-test round (16 Dec 2026, on main):** a random player, pose sheets of every character and battle films; 15 bugs fixed, mostly animation (backwards strikes and bodies, riders off the saddle, siege arms that never moved, weapons the wrong way up). See GODOT.md "Play-test round".
31. **Painted skin (17 Dec 2026, on main):** ElevenLabs textures for everything drawn by code: buttons, panels, bars, icons, gold-leaf text, title and logo, opening paintings, god cards, header strips, effects, ground circles, water, lava, cloth, plaza. About 1,920 ElevenLabs credits left until 13 Jan 2027. See GODOT.md "Painted skin". Next: the download size, then languages.
32. **Team day (17 Dec 2026, on main):** ten agent roles (`.claude/agents`, board in `docs/TEAM.md`) each did a job: APK 546 -> 181 MB; hold anything for details and tidier panels; map, sea, roads and battles repainted; sound mix measured and 36 new sounds; all five gods, champions and the late game balanced; every walk, bow, spear and skill motion checked; texts read their numbers from the rules; German, French, Spanish, Italian and Brazilian Portuguese (machine-made); a test round that fixed five bugs. About 1,470 ElevenLabs credits left until 13 Jan 2027. See the 17 Dec sections of GODOT.md. Next: TEAM.md "Next jobs".
33. **Team day two (18 Dec 2026, on main):** interface draw calls cut about five times; army size counts in battle; Behemoth raid boss; battles go on after closing the app; pacing restored; the download split (APK 109 MB, pack 68 MB fetched after the first start); new voice lines; feet and blends; Polish; riders fall with their horses; a test round that fixed three bugs. About 1,150 ElevenLabs credits left until 13 Jan 2027. See docs/TEAM.md and the 18 Dec sections of GODOT.md.
34. **The Saga and interface round (18 Dec 2026, on main):** the late game and the next Age filled (`Saga`): rival wars, sieges and truces from day 40, War Orders, the Godwell Crown, Age-specific Hollow, events and map changes, an 8-step saga per god, weekly Labours, champion oaths, 13 Deeds with titles and banners, gear sets, wandering Behemoths, Hollow waves, caravans, deep vaults, shrine blessings; Keeper rewards. Then the writer filled it: god sagas that turn halfway, three rival leaders with their own voices and habits, rotating war letters, champion bios and 50 oath letters, 17 Codex pages. The Paragons' horse re-rigged in Blender (no Tripo credits). Interface: city names clear the HUD, whole-sentence march chips, shorter panels, icons instead of missing symbols, hold cards on map sites and units. See GODOT.md "The Saga" and "Interface round on day two".
35. **Saga test round and fair Dominion (18 Dec 2026, on main):** QA fixed three Saga bugs (marches to events that had left, map events only after opening the map, two Behemoth pages out of reach). The simulation bot now fights lords and holds the Heart; an attentive player wins about 40-50% of Ages, a sloppy one rarely, a strong one usually. A third builder in the first hour. Open: memory grows on the world map over 30 minutes, German/Polish grammar in names, five Deed titles untranslated, the march chip too narrow. GitHub Actions stopped building (account billing), so the APK is still from 425edc9. Then: 16 sounds for the Saga's moments and war drums from day 40 (97 credits, about 1,050 left); names take the right grammar in sentences in all six languages, the Deed titles translated, French, Spanish, Italian and Portuguese screens read.
36. **Long sessions and interface (18 Dec 2026, on main):** a memory leak found and fixed (the rim-light material cache kept a copy of every material ever seen; 90 minutes of play now stays level, 321-380 MB instead of climbing to 474), sound connections no longer pile up per visit, Android back closes the top card. Toasts have one fixed place, march chips wrap instead of shrinking, claims that are not ready show a lock, relieving your own siege shows the odds. See GODOT.md "Long sessions: what leaked" and "Toasts, march chips, claims, relief odds".
37. **The Saga's look and more content (19 Dec 2026, on main):** map marks for every Saga event (collapsed Passes, sieges in the alliance colours, wanderers, Hollow waves, caravans on the roads, vault stairs, shrine blessings, the Crown), their own battle scenery (caravan road, dark vault, siege relief, the Last Night) and a greyer sky at war; 24 daily tidings with choices, a second saga per god, a story per rival alliance, free speed-ups in the first hour (no gap over 4 minutes), Ages 4-6 played through by a probe. The content agent stopped at the weekly usage limit (resets 23 Dec 17:00 UTC) after committing all of it. See GODOT.md "The Saga's look" and "Tidings, second sagas...".
38. **Test round and more content (21-22 Dec 2026, on claude/godseed-assets):** QA fixed five bugs in rounds 36-37: Android back on the last tutorial card stopped the whole game for good (no tidings, raids or story; Mail hidden), last Age's tiding letters could be answered in the next Age, a day-54 map tiding woke an event on day 55, the same tiding two days running, unanswered tidings pushed out of Mail's 8 rows. Content: 34 new tidings (58 in all: per Age, per god, war-time, and ones that come back days after your answer), 2 new map events per Age kind, Hollow broods and 10 named chiefs (Deed: Chiefbane), a second champion oath, two vows per god with a lasting title and gift (a reason to replay each god). War Orders pay 3% of the leader's Dominion: the attentive bot won 31 of 60 Ages (was 4 of 20); Ascendant day 34-36, Sanctum 25 about day 53. Open: moods replace each other (a default can overwrite a paid mood), Tide weak on Dominion (2 of 12), big numbers without separators, the Mail tiding title font, the vault battle's back view. See GODOT.md "Test round on rounds 36-37" and "More content".
39. **Interface and look round (22 Dec 2026, on claude/godseed-assets):** UX: the Champions list fits at 16:9 and 20:9 with larger text (English and German); the full-army list still scrolls but Attack, marches, Save and Clear stay on top; the siege relief line takes 2 lines under the Attack row; toasts move off panel headers; every Mail title in Cinzel; numbers from 10,000 grouped per language (220,000 / 220.000 / 220 000). Look: the vault battle is a cave with a sealed gate behind (no grass, chapel or tree), siege camps sit on the flattest ground nearby (height under them from up to 12.8 m to under 1 m), Saga map rings follow the terrain, champion skill names shrink when close and volley rings mark where it lands, unit rings no longer hidden under the caravan road, named chiefs glow violet with a ring and a crystal crown (+2 draws, only in their battle). Draw calls unchanged (battle 267, world 245). Open: the Academy card scrolls slightly at 16:9 with larger text, Benedikt's staff looks detached in one skill frame, a Rotwing chief's crown sits high. See GODOT.md "Interface round 39" and "Look round 39".
40. **Tide, moods, sounds (22 Dec 2026, on claude/godseed-assets):** the pacing simulation was not repeatable (sounds drew from the shared random numbers, timers carried over between Ages), which made Tide look much weaker than it was; fixed. Tide's Wavecaller makes a broken siege pay 20% more Dominion and Pearlkeeper adds +5% city production: attentive-bot wins over seeds 1-12 Ember 9, Tide 7 (was 5), Verdant 5, Umbra 8, Aurum 6, 35 of 60 in all. A boon and a bane now sit side by side, so a letter's default no longer wipes a paid mood (old saves split). Late alliance stories send their letters closer together. Sounds: tiding arrives / comes back / good / bad answer, vow told / kept / broken, a named chief's call and fall, the new Age events, saga steps and the second saga's end (11 new ElevenLabs effects, 44 credits, 48,379 credits left on the account on 22 Dec, reset 13 Jan 2027; the "about 1,050" in earlier notes was a stale count). Open: Sanctum 25 reads day ~52 on the steadier simulation (a day earlier than it used to read); nobody has listened to the new sounds. See GODOT.md "Tide, moods, late stories" and "Sounds for tidings, vows and chiefs".
41. **Test round and words for rounds 38-40 (22 Dec 2026, on claude/godseed-assets):** QA fixed five bugs: closing the app in a chief's battle re-rolled the chief (a killed chief stood up again after midnight), the lair panel could show a different chief than the battle during a Hollow wave, the captain's maps spawned another alliance's caravan (raiding it could count as betrayal), a follow-up tiding could wake a map event on day 55, the Champions list scrolled 5 px at stage 0 in five languages. The writer read all 358 new texts and rewrote 29 (7 wrong numbers or rules, Merrowen's drowned court matching the Codex, repeats, voices), 168 translations redone. Open: Ember's day-33 vow shows progress as a stage number, a tiding that wakes an event already on the map still says "find it", the moneylender's return is lost at the Age's end, the 25 champions share five deeper-oath letters. See GODOT.md "Test round on rounds 38-40" and "Words for round 38-40 content".
42. **Missions (22 Dec 2026, on main since 23 Dec; Saba asked for it):** a Missions button on the world map and in the city opens the current mission: chapter, the god's line, the goal with progress, the reward. Go takes you there (the building in the city with a glow, the nearest matching lair / Pass / shrine / ruin / Behemoth / Gate on the map with its panel open, or the right panel). Claim pays, then the next mission shows at once; if its requirement is not met (a day of the Age), the card says what it waits for and it starts by itself, with a toast. 86 missions in 10 chapters from right after the tutorial to day 55 (`scripts/game/missions.gd`, card `scripts/ui/mission_card.gd`); rewards are Grain, Faith, Ichor and speed-ups, chapter ends add Sigils, Relics, a Rare champion (ch. 4), an Epic (ch. 8), a banner at the end. The chain starts again each Age. Pacing: Sanctum 25 not earlier (a player who follows missions reaches it 1-2 days later because missions ask for Walls and the Academy). The city's wall ring is now tappable (Walls had no way in). The Ascension lair mission asks for level 8 (map lairs stop at 8 outside the Hollow Tide). Also: every champion's deeper oath in its own voice (50 letters). See GODOT.md "Missions", "Missions tab", "Champions' deeper oaths in their own voices".
43. **Everything re-checked by every role (22-23 Dec 2026, on main; Saba asked for it before main):** nine roles, then a final gate. Serious faults fixed: the Age's last mission could never be claimed; a besieged Pass counted as lost; regrown fields held 0; 61 of 77 units froze after one animation cycle; siege engines and villagers faced sideways; marches glided frozen; attack sounds came up to 1.24 s before the blow; Android back on the title's cards quit the game; raising the Walls showed nothing; panels grew over the right-hand buttons and chips covered titles; own troops near-black in the vault; a named chief could be farmed every 150 s; two texts English in every language; several mission how-tos untrue. The phone could never fetch the 68 MB pack because the repository is private (404): the workflow now builds one full APK (~177 MB, estimate) while it is private and splits again when it is public. Order changed: Inner Pass before the shrine mission. All 810 texts since 18 Dec read in six languages (still machine-made). Final gate: full Ages by real taps, monkey runs, ~50 probes, speed against the build before (map with marches +0.4 ms close up). 0 credits. Open: a rival lord also counts as a Hollow lair; the Behemoth's lair refills every 7.5 minutes; no footsteps; Militia and Slinger have no run; ~1,560 older translations not re-read; no phone, no listening. See the "round 43" sections of GODOT.md.
44. **The Behemoth once a day, the gods open the chapters (23 Dec 2026, on claude/godseed-assets):** the Behemoth in the Heartlands is beaten once a day; panel, hold card, map label, minimap, mission, saga step and Go say when it is back, and its one kill pays three times as much, so only camping stopped paying (80 -> 25 kills an Age, Sigils +1%, Relics +4%). Wandering Behemoths are apart from it and count for goals. "Hollow lairs" are now only lairs and Behemoths, not rival lords; Rites ask 3-5, War Orders 5, Labours 12-36, Ember's vow stays 250 (the bot beats 421+). 30 simulated Ages: Ascendant day 34.9, Sanctum 25 after 50.5 days, 15 won (Tide 1 of 6, 5 of 12 on more seeds: to watch). Each god has his own ten chapter lines (50, six languages); 44 are recorded and spoken when a chapter opens. **Not recorded: `verdant_chapter9` and `<domain>_chapter10` of all five gods** (about 360 credits; the recording came out dearer than the 1,400-2,000 told to Saba: 2,497 spent, 41,187 left on 23 Dec); until then `text_probe` (6) and `rites_probe` (1) fail on exactly these files. `sound_moments` sometimes hears a research chime and a vow letter at once on the map. See the last three sections of GODOT.md.
45. **Runs, footsteps, the older translations (23 Dec 2026, on claude/godseed-assets):** the Militia and the Slinger run on the map (retargeted from the Spearmen, feet at the pace of the ground; `tools/blender/build_runs.py`, to be run again after either is rebuilt). Troops, gods and Behemoths have footsteps: 15 synthesised sounds (no credits), only the nearest few walkers, under every blow. Chimes follow each other at least 0.45 s apart; two claim sounds that could go missing fixed. All 1,871 texts from before 18 Dec re-read in six languages, about 680 corrections (Polish Ascension was the Church feast, German Elderwood was scrap wood), tiding answers all in the imperative. 0 credits. Open: the Flameborn and the Ember Sapling have no run; Polish "Elita łucznicy" and French "Élite archers" are glued by code; the six chapter recordings of item 44. See the round 45 sections of GODOT.md.
46. **Runs for the gods, Tide measured (23 Dec 2026, on claude/godseed-assets):** the Flameborn and the Ember Sapling run on the map (new clips added to their GLBs, everything else byte-identical). Eight casters, the Titan Engine and the Tempest let go at the right moment; `motion_probe` lists no blow more than 0.1 s off (was 7, two of them wrong measures). 100 simulated Ages (seeds 1-20): Ember 12, Tide 11, Verdant 10, Umbra 11, Aurum 10 of 20 won: the weak Tide and the strong Umbra of item 44 were luck, nothing changed. The Godwell Crown decides most Ages (41 of 42 won with it, 13 of 58 without): judge a god by 20 seeds. The troop card's "Elite ..." is one whole text per troop in six languages. 0 credits. Open: the Ember Sapling's battle walk treads on the spot; mounts and engines cover too little ground per step (Huntmother 23%, Knights 48%, engines 42-70%). For the team: never `ln -s` onto an existing art/ or audio/ link (it lands inside the main checkout and the import loops); use `ln -sfn`. See GODOT.md "Runs for the gods", "Tide and Umbra measured".
47. **Test round on rounds 44-46, hooves and wheels (24 Dec 2026, on claude/godseed-assets):** QA fixed nine faults: a march to a wandering Behemoth at a just-cleared lair, or to a caravan at an emptied field, turned back without a word (older than round 44); an open mission card or site panel did not follow the day or an event that left; a god's subtitle could vanish after a second; a quick claim played the old chapter's line; a waiting chime rang on coming back to the app. "Outrider v Slinger" is noise (cavalry wins 26 of 40 and 40 of 40). Motion: the old measure followed joints, not hooves, and every mount and most engines slid; now horses trot in battle and gallop on marches with planted hooves, the Huntmother strides, wheels turn by the ground covered, the Titan Engine walks on its legs, marches leave room for wings (`tools/blender/build_gaits.py`, to be run again after rebuilding a mount; `pace_probe`, `march_room`). 0 credits. Run `qa47_play`, `steps_probe` and `sound_moments` without --fixed-fps. Open: the six recordings of item 44; the weekend Raid and a held card over midnight only read in code; the Huntmother's blow uses her old walk; draw calls of the cut engines not measured in a siege. See the last two sections of GODOT.md. Test APK: built again on 24 Dec from b8e8d14 (the repository has been public since 24 Dec 09:28 UTC, seen on GitHub; not changed by an agent), so it is split: APK 110.8 MB and the extra pack 70.8 MB, which a phone can fetch without a login (checked, 206). If the repository is made private again, this APK can no longer fetch its pack: push a new build then; the agent's GitHub access may not re-run a job (403), a push with changes outside docs/, tools/ and tests/ starts a new one. A site panel that opens anew by itself keeps the troops you picked (`world_map._keep`).
48. **The look, first pass (24 Dec 2026, on claude/godseed-assets; Saba: "the graphics and textures still look bad ... don't stop until top tier"):** the cause on the phone: Tripo models had their textures cut into thousands of scraps that compression turned to mud, normal maps broken by ASTC 8x8, and Godot lowers shadows on Android by itself. 167 character, god, Hollow, champion and engine models re-laid (`tools/textures/reatlas.py`, to run on every new Tripo model), new unit shader (steel, cloth, rim), dark Hollow with cold cracks, battlefields at human scale, thin rings. The map and the city composed anew (`tools/world/`): woods, cliffs, farms, painted roads and shadows, new water and light, 23 cottages. `tools/phone_view.sh` shows what a phone gets: judge pictures there. 0 credits. Texture memory in battle 131 -> 233 MB, on the map 199 -> 275 MB (PC textures). Open: city and map models not re-laid yet; poor models listed in the two "Look round 48" sections of GODOT.md; no phone measured.
49. **The look, second pass (24 Dec 2026, on claude/godseed-assets):** every city building, wall and map place modelled new in code (`tools/world/arch.py`, `make_buildings.py`; the Tripo buildings are gone except the Grove of Beasts), new mountains, trees and life on the map; every battle has its own staged place (`art/battle/`), alliances their own colours, new effects, lower and closer battle camera. Map textures 275 -> 168 MB, fewer draws than before round 48. 0 credits. Open: Bone Bell, Drowned Choir, Rotroot and the Tidelord need new generated models (Tripo credits: ask Saba), Umbra's champions' faces nearly black, folk and horses plain close up, phone frame times unknown. See the "Look round 49" sections of GODOT.md.
50. **The interface made anew, people and faces (25 Dec 2026, on claude/godseed-assets):** the eleven stacked buttons became medals with badges, a mission tracker, god and day plates and one menu; a champions' gallery and champion / god pages with full figures, troop cards, new portraits rendered from today's models (`tools/ui/portraits.sh`, to run again when a model changes), a round minimap from the painted island, battle bars, a victory band with spoils, text font Alegreya Sans (OFL). Twelve clothed people and beasts, 24 champions' faces painted, four bosses sculpted anew (Bone Bell, Drowned Choir, Rotroot, Tidelord), four kinds of lair, Grand buildings of their own, a living plaza. Graphics setting Automatic / High / Medium / Low: steps down by itself when frames stay slow, never against the player's choice. 0 credits. Open: no phone measured; the Drowned Choir's body plain, Rotroot and Tidelord have no moving limbs; Powers, Season and Ruins scroll a little with larger text at 16:9; lang_shots not run for every language and size after the last fixes. See the round 50 sections of GODOT.md.
51. **Test round on round 50, two bosses that move (25 Dec 2026, on claude/godseed-assets):** Rotroot and the Tidelord have skeletons and six clips each (idle, walk, blow, flinch, roar, death), made by `sculpt_bosses.py`; they were stiff bodies pushed about by code. Interface faults fixed: after one long mission name every later one stood 12 px low in the tracker; a name of two lines was measured as three and shrank to the smallest letters; Powers, Season and Ruins no longer scroll for a few lines with larger text (`UiKit._draw_in`; Powers in Spanish at full rank still by a line). `lang_shots` run for all seven languages, both text sizes, 16:9 and 20:9: nothing else. The phone's pictures: every card and figure from Radiant to Wraithlord (and two icons) had been imported as ETC2 instead of WebP, blocky and several times heavier; put right. Figures of the later champions and god stages moved to the extra pack (stand-in: the card's picture fills the window). 0 credits. Open: the APK is still over 150 MB (sharper ground 18 MB, world 32 MB, gods 12 MB); no phone measured; the six recordings of item 44; the Drowned Choir and the Bone Bell still have one cycle each and lunge by code (they could get blows of their own the same way). See "Round 51" in GODOT.md.
52. **The shop (25 Dec 2026, on claude/godseed-assets; Saba: "create a profit system in the game in which i can earn money"):** Ichor packs, Starter Pact, Temple Tithe, Season Pass (30 steps, free and bought side), a look for each god, banners and trails, in seven languages, by the GDD's fair-play rules (no power for money, no chance, no pop-ups, age question with a 50-euro monthly cap under 18). Google Play Billing 8 through an own plugin (`addons/play_store`). In the test APK nothing is charged. 0 credits. **To earn money Saba has to**: open a Google Play developer account with a payments profile, create the products with the ids in GODOT.md "Round 52", publish. Open: never tried against the real Google Play; purchases are checked on the phone only until the online server exists; rewarded ads and city themes left out; prices are proposals.
21. **Done (15 Dec 2026, on main):** the remaining one-player rules (upkeep, march slots, scouting, wounds and healing as in the GDD, Keeper level, banners, Ascended look and statues, Aspect-aware god lines) and the switch to real time, checked with a 56-day pacing simulation. See GODOT.md "Rules closer to the GDD, and real time".
19. **Checked (14 Dec 2026): the Flameborn nits are gone.** They were from v1. Measured on the v2 asset in Blender: no clip goes below the floor (worst -0.2 cm, in the Walk), the death lies at 0 cm and the sword touches the back (0.8 cm closest). The troop twists above stay as they are (moderate, by choice).
