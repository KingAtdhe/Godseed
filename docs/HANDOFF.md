# GODSEED — Handoff (state as of 8 Dec 2026)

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

### Waiting on Saba (meshes + images)
Ember Seed, Ember Sapling, Militia (body + separate spear), Outrider, Slinger, Ram.

### Earlier attempts (superseded, kept only as history)
Claude's own scripted/box-modelled versions of Flameborn, Seed/Sapling and the T1 troops. Don't reuse them.

## 4. Image prompts for the remaining models
1. **Ember Seed**
   > A single magical fire seed resting on a small stone altar, shown on its own, three-quarter front view from slightly above, centred, plain pure white background, no shadow, soft even studio lighting. Teardrop-shaped seed of black volcanic obsidian with bright glowing orange-yellow lava cracks, held up by four short curled root claws gripping its base. It sits on a low round stepped stone dais with soft rounded edges, dark grey stone with a few faint ember cracks. Stylized 3D game asset, chunky simple readable shapes, mobile strategy game style, high detail, no text, no watermark, no other objects.
2. **Ember Sapling**
   > A single young fire-tree creature, full body, front view, standing upright, centred, plain pure white background, no shadow, soft even studio lighting. Short thick trunk of dark charred bark with glowing orange lava cracks running through it, splayed root toes at the base like feet, two branches curving up and outward like raised arms, a small bright flame burning on the tip of each branch and on top of its head. Two hollow glowing orange eye sockets in the trunk. Cute but mythic, stylized 3D game art, chunky readable shapes, mobile strategy game style, high detail, no text, no watermark, no other objects.
3. **Militia, without spear**
   > A single medieval peasant militia soldier, full body, front view, symmetrical neutral A-pose with arms slightly away from the body, feet shoulder-width apart, centred, plain pure white background, no shadow, soft even studio lighting. Padded deep-red gambeson tunic down to mid-thigh with a brown leather belt, off-white linen sleeves and trousers, brown leather boots, steel kettle hat with a wide round brim. The right hand is empty and closed in a loose fist as if holding a pole, held slightly away from the body. A round wooden shield with a brass rim and square brass boss strapped to the left forearm. No weapons in the hands. Stylized 3D game art, slightly oversized head and hands for readability, mobile strategy game unit, high detail, no text, no watermark.
4. **Militia spear**
   > A single wooden spear shown on its own, lying flat and fully straight, side view showing the full length, centred, plain pure white background, no shadow, soft even studio lighting. Long straight ash-wood shaft, light brown with visible grain, a brown leather grip wrap in the middle, an iron leaf-shaped spearhead with a short socket bound by two iron rings, a small iron butt cap at the bottom end. Simple, sturdy peasant weapon, slightly worn. Stylized 3D game asset, clean readable shapes, high detail, no text, no watermark.
5. **Outrider**
   > A light cavalry scout riding a horse, full body of both, three-quarter front view, horse standing square on all four legs, centred, plain pure white background, no shadow, soft even studio lighting. Dark brown horse with black hooves and a mane and tail of smouldering embers with glowing orange cracks, a red saddle blanket and brown leather saddle. The rider sits upright with arms slightly away from the body, wearing a brown leather jerkin over linen, riding boots and an open iron helmet with cheek guards and a small spike on top. A long wooden lance with an iron tip held upright in the right hand, a small ember-red pennant near the tip. Stylized 3D game art, chunky readable shapes, mobile strategy game unit, high detail, no text, no watermark.
   - Tip: if the rider and horse merge, also make the rider alone in a seated A-pose and the lance separately.
6. **Slinger**
   > A single light skirmisher slinger, full body, front view, symmetrical neutral A-pose with arms slightly away from the body, feet shoulder-width apart, centred, plain pure white background, no shadow, soft even studio lighting. Short ochre-orange tunic with a leather belt, dark ember-red hood with a short cowl over the shoulders, a short ember-red cape on the back, off-white linen sleeves, cloth-wrapped shins and soft leather shoes. A leather sling with a stone pouch hanging from the right hand, a small leather satchel of stones on the left hip. Lean and quick, stylized 3D game art, slightly oversized head and hands for readability, mobile strategy game unit, high detail, no text, no watermark.
7. **Ram**
   > A single wooden siege battering ram wagon, three-quarter front view from slightly above, centred, plain pure white background, no shadow, soft even studio lighting. Rectangular timber frame on four chunky wooden wheels with iron hubs, corner posts holding a peaked roof covered in stretched ember-red hide that sags between wooden ribs. Inside, a thick log ram hangs from iron chains under the ridge beam, its front capped with a black iron ram's head with glowing orange lava cracks and big curled horns, sticking out of the front of the wagon. Stylized 3D game asset, chunky readable shapes, slightly cartoon proportions, mobile strategy game style, high detail, no text, no watermark.

## 5. Tools (`tools/blender/`)
- **Running them:** headless Blender as the Python module `bpy` (5.x).
  - Install with `pip install bpy --break-system-packages` if missing.
  - Run with `python3 -c "import bpy; exec(open('script.py').read())"`.
  - Paths in the scripts point at `/home/claude/godseed/...`; adjust them to the new checkout.
- **Texturing:** `projtex.py` (concept image → mesh projection and bake helpers), `helm_tex.py`, `sword_tex.py`.
- **Animation:** `fb_anim_rig.py` (IK control rig + world-space pose helper), `fb_anims.py` (the five clips), `fb_anim_qc.py` (floor and foot-slide checks, contact sheets, previews), `fb_anim_export.py` (bake → GLB).
- **One-off steps:** `step_*.py`, used on Flameborn: orientation and scale fix, normal bake, rig and weights, prop fitting, budget.
- **Look-dev:** `fb3_mat.py` (studio lights matching the concept sheet; materials).

## 6. Next steps
1. Once Saba's Godot project is on `main`: add Flameborn plus the fire crown effect and a test scene on a branch. Use her existing project structure.
2. Process each new mesh she sends, in the order she sends them, following section 2.
3. Optionally fix the Flameborn nits (Death floor dip, sword strap).
