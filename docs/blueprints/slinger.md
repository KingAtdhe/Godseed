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
- **Body (v5):** 9,000 tris, made by decimating the source surface directly. Maps BC/ORM/N at 2048.
  - **Why it changed:** the QuadriFlow version (8,367 tris, all quads) closed the tunic-hem slit over the left thigh into
    a ~12 cm deep pocket. The bake found no source surface there and left roughness 0 and inward normals. In motion it
    read as a black, broken left leg (Saba: "one of his legs is still deformed").
  - **Trade-off:** triangles instead of quads, but every source detail (the slit and the shorts behind it) is kept, and
    the deformation QC is clean.
  - **Retopology attempts:** a finer QuadriFlow pass (voxel 2.4 mm) fails on this mesh, and patching the pocket by
    projection left shards, so both were rejected.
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

## v4 leg fix (Saba: "legs are still deformed, the model legs look okay")
Root causes, found by rendering the source mesh next to the posed rig and measuring:
1. **Twisted legs (the main one).** The knee landmark was measured as the centre of the leg slice, and the thick calf
   wrapping pulled it ~2 cm behind the hip-ankle line, so the rig's rest knee pointed backward. Every forward knee bend
   then made the IK roll the whole leg about its own axis, twisting the ankle 50–100° against the foot. The result was
   ankles pinched to ~45 % width and shins that looked bulbous and bowed. Fix: the knee sits on the hip-ankle line,
   1.2 cm forward. Leg twist QC is now ≤ 7° in every clip (`leg_twist_max_deg` in the build output).
2. **Thinned thighs.** The crotch blend (inner thigh → pelvis, so the tunic doesn't tear) covered half of each thigh on
   these short legs, so the shorts lost 12–18 % width when posed. Fix: zone narrowed (`LM['crotch_w'] = 0.6`); thigh
   width posed/rest is now 0.99–1.00.
3. **Too much crouch.** These legs are almost straight in the mesh (~5–10°), so 1–2 cm of pelvis drop already bent the
   knees 30°+. Fix: the pelvis height is solved per key/frame from knee-angle limits. Idle = the legs exactly as
   modelled (no leg IK). Walk: the weight-bearing knee is kept ~20°, and no knee is ever straighter than its rest bend.
4. **Bone scale drift** (found on the way, never shipped): IK write-backs could leave non-uniform scale on leg bones.
   `troop_anim.clean()` now strips scale/shear from every pose matrix, and QC asserts 0.

QC after v4:
- stretched edges (> 2×): Walk 67 → 12, Idle 66 → 11;
- foot slide in the Walk: ≤ 0.32 cm/f;
- feet on the floor (Idle 0.0, Walk −0.5…0).

## v6 sling grip (Saba: "he isn't holding the sling correctly")
- **The problem:** the sling was attached by its finger loop only, so it hung (and whirled) as one straight 0.9 m rod,
  with the pouch halfway along and the second cord sticking out beyond it.
- **Now held the real way:** both ends are in the same fist, so the pouch hangs at the bottom of a V. The build folds
  the sling mesh once: the pouch is bent into a U cradle, both cords (~0.33 m) run from the U tips into the fist, and
  the finger loop and release knot are tapered and tucked inside the fist.
- **v8 fist (Saba: "fix the deformation, he still needs to hold the sling"):** a per-digit finger rig
  (`tools/blender/hand_rig.py`).
  - **Digits:** found as the separate mesh pieces beyond the knuckle line. The thumb is the piece that splits off first.
    The decimated hand has 3 finger pieces (two fingers are fused in the mesh) plus the thumb.
  - **Bones:** each digit gets its own measured axis and joints (fingers 3 bones at 0 / 45 / 75 % of their length,
    thumb 2).
  - **Weights:** each separated finger piece belongs only to its own finger. The fused web near the knuckles is shared by
    distance, and the hand keeps the palm.
  - **Fist:** each digit curls about its OWN hinge toward the palm (55° / 75° / 35°), and the splayed fingers are drawn
    in toward the hand axis. The thumb wraps 25° / 35°.
  - **Grip point:** the cords go through the hollow of the closed fist.
  - **v6/v7 history:** v6 bent all four fingers with one bone and one axis, which pinched them and folded them through
    each other. v7 left the hand open.

## STANCE blueprint (v2/v3, superseded for the legs by v4 above)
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
