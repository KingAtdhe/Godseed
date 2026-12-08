# Slinger: reference analysis, stance blueprint, QA

## Reference analysis
- **Reference:** Saba's Tripo mesh "villager" (3rd batch), about 2M triangles with 4K PBR, generated from the Slinger body prompt. The source image was not uploaded.
- **Target:** GODSEED T1 ranged troop, crowd tier.
- **Pose and scale:** A-pose, 1.70 m tall.
- **Silhouette:**
  - red hood and short ragged cape;
  - ochre tunic, belt;
  - stone satchel on the left hip;
  - wrapped shins, soft shoes;
  - empty fists.
- **Palette:**
  - hood/cape red #A2322C;
  - tunic ochre #C98B3A;
  - linen #E2D6BF;
  - leather #6B4428.
- **Prop:** a separate sling (two cords, a stone pouch, a finger loop), 0.9 m.

## Mesh and rig
- **Body:** QuadriFlow retopology, 8,367 tris, 100 % quads. Maps BC/ORM/N at 2048.
- **Sling:** 2,000 tris. It stays triangulated, because QuadriFlow erased the 1 cm cords and a rigid prop does not deform.
- **Rig:** 24 bones (Flameborn layout); `weapon` (the sling) sits on the measured right-fist centre.
- **Landmarks:** measured from the A-pose mesh. Ankle depth comes from the shin, so the knees and shins line up with the mesh.
  - **v3 (Saba: "legs look weird"):** knee joint raised to 0.35 m (the anatomical midpoint; it was 0.32, which bent the shin
    in its middle). The foot/toe bones now lie along the real heel→toe axis of the shoes, which point ~12° outward in the
    mesh; before, the clips added their toe-out on top of the mesh's own (duck feet, up to 52°).
- **Weights:**
  - the cape stays on the spine, blending off toward the sleeves;
  - the soles belong to the feet only;
  - **knees sharpened (v3):** the thigh/shin split is a 6 cm band around the knee joint (`HR.sharpen_knees`), so a bent
    knee reads as a knee instead of a soft rubber-hose curve;
  - seams unified (0 cm gaps).

## STANCE blueprint
Identity: a light skirmisher. Side-on to the target, springy, the sling arm loose, the off hand up to aim.

| Item | Value |
|---|---|
| Left foot | 15 cm forward, 2 cm in (under the hip), toes ~6° out (mesh 12° − 6°), pointing at the target |
| Right foot | 12 cm back, under the hip, toes ~34° out (mesh 12° + 22°) (side-on base) |
| Knee tracking | IK pole follows the foot direction, so each knee bends over its own toes (no knock-knee/bow-leg) |
| Knees | soft ≈ 15°, pelvis 2.5 cm down |
| Pelvis | turned 22° to the right (side-on), 1 cm over the front foot |
| Spine / chest | upright, 3° forward, chest turned back 6° toward the target |
| Head / neck | turned to face the target (neck 12°, head 14°) |
| Left arm | forward, elbow ≈ 100°, hand at chest height pointing the throw |
| Right arm | hanging relaxed, sling hanging from the fist |
| Weight | 50/50, light; centre of gravity between the feet |
| Silhouette | side-on wedge, hood point, hanging sling; clearly different from the shield-square Militia |

**Check:** front, side and 3/4 renders. Knees bend forward over the toes, feet on the floor (0.0…0.1 cm), no clipping.

## Clips (in place, 30 fps, feet planted by IK)
- **AN_Slinger_Idle** (60 f loop): two small bounces on the balls of the feet, sling sway, eye scan. Slide 0.0.
- **AN_Slinger_Walk** (24 f loop): 0.45 m steps, **1.13 m/s**, heel/ball roll, free arm swing, sling trailing. Feet ~8° out
  (mesh 12° − 4°), knees over the toes, feet tracking under the hips (no crossing).
- **AN_Slinger_Attack** (52 f):
  - the hand goes overhead and the sling whirls 2 turns, the cone tilted up and steeper over the head so it clears the hood, knees pumping (4–26);
  - the front foot steps in (28);
  - overarm **release** (31, a 3-frame action) with the hips opening;
  - follow-through across the body (36);
  - recover and step back (40–46).
- **AN_Slinger_Death** (60 f): the hit spins him, the legs fold, he drops onto his left side. The top (right) leg falls
  forward over the bottom one with the knee bent, as a body really settles. Every frame (not just the keys) is put on the
  floor once he goes down: 0.0 cm, no float or sink between keys.

## QA verdict
**SHIP WITH NOTES.**

- **Passes:**
  - feet planted (Idle 0, Walk ≤ 0.3 cm/f, Attack front foot 0, back foot ≤ 1.7 cm/f during the heel roll);
  - seam gaps 0;
  - Death keys on the floor.
- **Minors:**
  - the sling is a rigid cord (no rope sim) and there is no separate stone;
  - the clipping metric reports sling verts "inside" the raised fist region, but renders show the sling clear of the body (the metric is fooled by the fist's thin geometry).
