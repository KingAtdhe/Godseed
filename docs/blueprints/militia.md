# Militia: reference analysis, stance blueprint, QA

## Reference analysis (blender-skills `reference-analysis-template`)
- **Reference:** Saba's Tripo mesh `medieval peasant militia 3d model.glb`, about 2M triangles with 4K PBR textures, generated from the "Militia: body" prompt. The source image was not uploaded.
- **Target:** GODSEED T1 troop, a crowd/background-tier character on mobile.
- **Type and style:** humanoid, stylized semi-real; the head and hands are slightly oversized.
- **Pose and axes:** T-pose, Z up, facing -Y (exported +Y up, facing +Z).
- **Scale:** 1.75 m tall.
- **Silhouette and primary masses:**
  - kettle helmet;
  - padded red gambeson to mid-thigh, with shoulder pauldrons;
  - belt;
  - baggy trousers;
  - boots.
- **Palette:**
  - gambeson red #8E2F2A;
  - linen #D9CDB4;
  - leather browns #5A3A26 / #3B2618;
  - steel #9AA0A6.
- **Materials:** cloth and leather (rough 0.7–0.9), steel helmet (metal 1, rough 0.35).
- **Hero features (must keep):**
  - [x] kettle hat
  - [x] riveted red gambeson with pauldrons
  - [x] belt and buckle
  - [x] boot cuffs
- **Props (separate meshes):**
  - spear: 1.9 m in game; leaf head, leather grip wrap, butt cap;
  - round shield: 0.7 m; brass rim, square boss.

## Mesh (retopology skill: troop tier, "Quad Remesh + cleanup")
- **Body:** voxel shell, then QuadriFlow, then shrinkwrap to the high-poly. The result is 4,395 quads (8,790 tris), **100 % quads**, manifold.
- **Spear:** quads, 3,098 tris.
  - The flattened generator shaft is rounded.
  - The shaft and grip wrap are repainted as clean wood/leather. The generator had painted them as two strands with a groove, which read as a "double shaft".
- **Shield:** quads, 2,242 tris.
- **Maps:** BC/ORM/N at 2048 (body) and 1024 (props). The margin is 16 px, extended.

## Rig
- **Bones:** 25. That is the Flameborn layout plus `weapon` (on the R fist centre) and `shield` (on the L fist centre).
- **Weights:**
  - bone heat on a voxel proxy, transferred to the game mesh;
  - clavicle bleed removed;
  - crotch/tunic follows the pelvis;
  - seam-unified (0 cm seam gaps in every clip).

## STANCE blueprint (pose-quality brief, phase 2)
Identity: a peasant levy. Defensive and shield-led, not a trained duellist; he stands square and braced.

| Item | Value |
|---|---|
| Left foot (shield side) | 14 cm forward, 3 cm out, toes 8° out, flat |
| Right foot (spear side) | 12 cm back, 3 cm in, toes 22° out, flat |
| Feet distance | ≈ 30 cm across, 26 cm front-to-back |
| Knees | soft, ≈ 12° flexion (pelvis 3.5 cm down) |
| Pelvis | turned 8° (left hip forward), 1 cm forward, 0.8 cm toward the front foot |
| Spine / chest | 4° forward lean, chest turned 3° back toward the front |
| Shoulders | dropped, slightly forward |
| Left arm | elbow ≈ 90°, fist at chest height holding the shield grip; shield faces forward-left |
| Right arm | elbow ≈ 70°, fist at hip height in front; spear upright, tip 5° forward |
| Head / neck | level, eyes forward, chin slightly down |
| Weight | ≈ 55 % front foot; centre of gravity between the feet, over the front half of the base |
| Readiness | the front foot can step for the thrust; the shield covers the left flank |
| Silhouette | shield disc + vertical spear line; asymmetric, not a generic boxing stance |

**Biomechanical check (phase 3), from front, side and 3/4 renders:**
- the pelvis projects inside the support base;
- no knee twist;
- no hyper-extension;
- the wrist is neutral on the spear;
- the left fist sits behind the shield board (no clipping);
- feet on the floor (−0.2…0.0 cm).

## Clips (phase 5)
All clips are in place with no root motion, at 30 fps, with feet planted by leg IK.

- **AN_Militia_Idle** (90 f loop):
  - two breaths;
  - a 1 cm weight shift over the front foot;
  - a head glance;
  - feet fixed (0.0 cm/f slide).
- **AN_Militia_Walk** (32 f loop):
  - 0.5 m steps; the engine moves the unit at **0.94 m/s**;
  - contact / down / passing / up;
  - heel strike rolls on the heel, toe-off rolls over the ball;
  - pelvis bob, sway and hip turn with chest counter-turn;
  - small gear-arm swing;
  - the stance foot moves at exactly the ground speed (≤ 0.5 cm/f deviation, apart from one toe-off frame).
- **AN_Militia_Attack** (44 f):
  - guard (6);
  - wind-up with weight back and torso coiled (13);
  - the front foot lifts and steps 22 cm (15);
  - **thrust** (17, a 4-frame action) with the back leg driving and heel lifting over the ball;
  - overshoot (20) and hold (26);
  - foot lifts (28), steps back (31) and sets down (33);
  - guard (35);
  - stance (44).
  - The spear butt angles outward so it clears the torso.
- **AN_Militia_Death** (60 f): hit and stagger with the back foot stepping back (8), knees buckle (26), falls onto his back (44). The spear lands clear of the head and the shield lies flat.

## QA verdict (qa-review)
**Result: SHIP WITH NOTES.**

- **Budgets:**
  - body 8,790 tris (crowd 5–10k);
  - spear 3,098 + shield 2,242;
  - 2048/1024 maps.
- **Checks:**
  - seam gaps: 0 cm;
  - feet: on the floor in Idle/Attack (±0.4 cm);
  - planted slide: Idle 0, Attack ≤ 1 cm/f (back-heel roll), Walk at ground speed;
  - props inside body: only the spear grip and shield grip inside the fists.
- **Minors:**
  - the crotch web of the tunic stretches 2–3× (≈ 5 cm) in the deepest lunge and kneel;
  - Death has feet/knees touching the floor while falling, and toes dip up to 7 cm for a few frames as the knees buckle.
