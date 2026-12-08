# GODSEED — Handoff (state as of 8 Dec 2026, evening)

Everything a new chat needs to continue GODSEED. Assets live on branch `claude/godseed-assets` of `KingAtdhe/Godseed`.
The `main` branch is reserved for Saba's own Godot project (she is pushing it there). Do not push to `main` before her project lands. Then merge or copy these assets into it on a branch.

## 1. The game
- **GODSEED**: 4X mobile strategy, mythic fantasy, real-time persistent shared server map (Rise of Kingdoms-style), 3D stylized.
- **Engine**: Godot 4 (mobile renderer), Android first. Art in Blender.
- **Game Design Document**: Claude Docs, "GODSEED — Game Design Document": https://claude.ai/artifact/Trz2iedDziSNTMErZKM4qt (doc id `d9883215-aa19-4c9b-b7a0-055b7acf1b7f`). Tabs: Design, Content, Balance.
- **Open GDD questions** (comments in the doc, still unanswered):
  1. Server stack: Nakama vs custom Go.
  2. Season length: 8 weeks?
  3. First domain: Ember?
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
### Flameborn: DONE (model + rig + 5 animations)
- `art/flameborn/Flameborn_anim.glb`: the game asset (13 MB).
  - Body 23,599 tris + helm 4,200 + greatsword 2,200 = 29,999.
  - 24 bones, including `weapon` (sword on its own bone).
  - Empty `FX_FireCrown`, parented to the head bone on top of the helm, is where the fire-crown effect attaches.
  - 5 clips at 30 fps: Idle (72 f, loop), Walk (32 f in-place loop, 0.5 m stride), Attack (66 f: draw from back → two-hand overhead chop → re-sheathe), Cast (48 f), Death (72 f, falls onto the back).
- `art/flameborn/blend/flameborn_game_anim.blend`: rig + baked actions (textures in `../textures`).
- `art/flameborn/textures/`: Flameborn body BC/ORM/N/E (2048); helm and greatsword BC/ORM/N/E.
- `art/flameborn/source/`:
  - Saba's original meshes: the body GLB, 1.4M tris, textured; helm and greatsword OBJs, untextured.
  - The concept images.
  - `helm_cam.json`: the fitted camera for the helm projection.
- `art/flameborn/renders/`: checkpoint, turntable, helm/sword checks, animation previews.
- **Known nits:**
  - At the end of Death, an arm and armour dip about 6 cm into the floor.
  - Hands are modelled as fists, so the Cast can't open the palm.
  - The sword sits a few cm off the back (a chest strap could fix it).
- **TODO:** the fire crown effect in Godot (GPUParticles3D + emissive flame material, attached to `FX_FireCrown`). This waits for Saba's Godot project on GitHub.

### Phase 1 troops and Ember assets: DONE (8 Dec 2026)
Built from Saba's 2nd batch of meshes.
- **Sources:** Tripo GLBs, about 2M triangles each with 4K textures. They are in the draft GitHub release "Godseed models" (`Godseed.models.zip`), not in git.
- **Process:** each mesh was inspected, then baked to the budget with BC/ORM/N (+E for lava) maps by `bake_asset.py`.
- **Previews:** `<asset>/renders/*.mp4`.

| Asset | Folder | Game file | Tris | Rig | Clips |
|---|---|---|---|---|---|
| Militia | `art/militia` | `Militia_anim.glb` | body 9,000 + spear 1,500 + shield 1,500 | 25 bones (Flameborn layout + `weapon` on R_hand + `shield` on L_forearm) | Idle, Walk, Attack, Death |
| Outrider | `art/outrider` | `Outrider_anim.glb` | horse 9,000 + rider 7,000 + lance 1,500 | horse 27 bones (spine, neck, head, tail, 4 legs, `saddle`); rider 24 bones parented to `saddle`, lance on `weapon` | Idle, Move (trot), Attack (lance charge), Death (horse rolls, rider falls off) |
| Ram | `art/ram` | `Ram_anim.glb` | 8,000 | root > body > 4 wheels + `ram` (log/head, pivots on the chains) | Idle, Move (1 wheel rev / 64 f), Attack, Death |
| Ember Sapling | `art/ember_sapling` | `Ember_Sapling_anim.glb` | 9,000 | trunk_01-03, crown, L/R branch_01-02, L/R/F/B roots | Idle, Walk, Attack, Cast, Death |
| Ember altar | `art/ember_seed` | `SM_Ember_Altar.glb` | 4,000 | static | none |
| Slinger | `art/slinger` | `Slinger_anim.glb` | body 9,000 + sling 1,500 | 24 bones (Flameborn layout; `weapon` = the sling, on R_hand) | Idle, Walk, Attack (2 whirls overhead + release), Death |
| Ember Seed | `art/ember_seed` | `Ember_Seed_anim.glb` | 5,000 | root > seed (rigid) | Idle (bob/sway, 180 f), Hit, Death |

- **Conventions:** 30 fps, +Y up GLB, characters face glTF +Z.
- **Clip lengths:**
  - Militia: Idle 60, Walk 32, Attack 44, Death 60.
  - Outrider: Idle 90, Move 24, Attack 40, Death 46.
  - Sapling: Idle 90, Walk 32, Attack 36, Cast 48, Death 60.
- **Scale:**
  - Militia: 1.75 m tall, 1.9 m spear.
  - Horse: 2.4 m long.
  - Ram: 3.6 m long.
  - Sapling: 1.6 m.
  - Altar: 1.4 m across.
- **Seed on the altar:** put the seed origin 12 cm below the altar top (altar top = 0.648 m, so the seed sits at z = 0.528); the claws then grip the cup rim.
- **Model-glitch QC (8 Dec, second pass):**
  - `qc_deform.py` measures stretch/squash per edge per frame.
  - Seam cracks were found and fixed: glTF splits vertices at UV seams, and weight smoothing used to drift the two sides apart (gaps up to 21 cm). `humanoid_rig.unify_seam_weights()` now runs on every skinned mesh; every clip measures 0 cm.
  - Ram: wheels and the ram head are cut out as rigid parts (split edges); the wheel centres were measured again (the back wheels had been wrong).
  - Humanoids: clavicle bleed removed, and the crotch/tunic follows the pelvis.
  - Horse: masks keep the chest midline on the spine.
  - Sapling: smoother weights.
  - Slinger: the cape stays on the spine.
  - Props:
    - spear shaft rounded (`round_shaft`) and 3,200 tris;
    - lance 3,200 tris;
    - spear/shield bones moved to the real fist centres; fist behind the shield;
    - rider hands by IK (reins + lance at the side).
- **Known nits:**
  - Militia Death: toes dip about 10 cm into the floor for a few frames while the knees buckle.
  - The sling is rigid (a stiff cord when whirled), and there is no separate stone; the release reads through the arm and the sling direction.
  - Lance: a small leftover nub where the bundled second lance was cut off.
  - Sapling: Tripo modelled flames on the buds despite "no flames"; they are kept and glow via the E map.
  - Horse mane: not ember-glowing.
  - The rider has a closed helm (the prompt asked for an open one).
  - Weights:
    - Horse and Sapling use distance-to-bone weights with region masks, because bone heat failed on the horse's straps.
    - Militia and the rider use bone heat on a voxel proxy.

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
1. Once Saba's Godot project is on `main`:
   - Add Flameborn plus the fire crown effect, and the Phase 1 troops, on a branch.
   - Make a test scene.
   - Use her existing project structure.
   - Add flame FX for the Sapling buds as well.
2. Phase 1 art is complete. New units: follow section 2 and the scripts above; always run the seam/stretch QC and four-side close-ups before sending videos.
3. Optionally: fix the Flameborn nits (Death floor dip, sword strap) and the troop nits above.
