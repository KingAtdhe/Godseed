# Outrider: reference analysis, stance blueprints, QA

## Reference analysis
- **References:** Saba's Tripo meshes "horse", "cavalry scout rider" and "wooden cavalry lance" (2nd batch). There was also an optional full reference image (not uploaded).
- **Target:** GODSEED T1 light cavalry.
- **Horse:** bay, black hooves, charcoal mane and tail; red saddle blanket, saddle, stirrups and bridle. 2.4 m long.
- **Rider:** leather jerkin, pauldrons, closed helm (the prompt asked for open), riding boots. Modelled seated with legs spread; 1.45 m in that pose.
- **Lance:** 3.0 m, with a red pennant. It was cut out of a bundle of 2–3 lances.

## Mesh and rig
- **Horse:** QuadriFlow, 10,058 tris, 100 % quads.
- **Rider:** QuadriFlow, 7,926 tris, 100 % quads.
- **Lance:** 3,198 tris (rigid). **v3:** re-centred on its fitted shaft axis. The source pivot was ~21 cm off the shaft,
  which is why the lance floated beside the fist. The grip point sits 0.40 m from the butt on the carved grip, exactly in
  the right fist centre (QC: fist-to-grip 0.0 cm in every clip). The stiff pennant points outward, away from the leg and flank.
- **Reins (new, v3):** a leather rein mesh, 8 mm round, skinned to the horse. Each rein runs from a bit ring at the mouth
  corner along its side of the neck (always ≥ 1.6 cm off the surface, smooth curve, light slack) into the rider's left fist.
  Weights run head → neck_02 → neck_01 → spine_02 → `rein_hand`. The new `rein_hand` bone (child of `saddle`) is baked every
  frame onto the left fist (QC 0.0 cm).
- **Horse rig:** 27 bones (spine, neck ×2, head, tail ×3, 4 legs × 4, `saddle`). Distance weights with region masks (the chest midline stays on the spine; legs never take the barrel).
- **Rider rig:** 24 bones, parented to `saddle`; the lance is on `weapon`.
- **Seams:** gaps are 0 cm.

## STANCE blueprints
**Horse:** an alert war-pony, standing square.
- All four hooves are flat and planted (IK).
- Hips 1.5 cm down, weight slightly forward.
- Neck raised 4°, head forward; tail relaxed.

**Rider:** seated deep in the saddle.
- Thighs open around the barrel, heels down in the stirrups.
- Left hand on the reins in front of the saddle horn (IK).
- Right hand holding the lance upright at his right side (IK).
- Back upright, head forward.

## Clips (combined GLB; tracks merge both skeletons)
In place, at 30 fps.

- **AN_Outrider_Idle** (90 f loop):
  - horse: breathing, slow head look, tail swish; hooves planted (0 slide);
  - rider: slight breathing.
- **AN_Outrider_Move** (24 f loop):
  - horse: **trot**, with diagonal pairs (LF+RB / RF+LB), hoof IK, stance hooves moving at ground speed **1.75 m/s** (≤ 0.2 cm/f, one hind ≤ 1.5), hooves fold and arc in the swing, 2 bounces per cycle;
  - rider: rises with each diagonal push.
- **AN_Outrider_Attack** (40 f), v3 couched-lance charge:
  - the horse gathers onto its hind legs with the forelegs lifted (10–14), drives forward (17), plants (20), then steps back one foreleg at a time, lifting each hoof before it moves;
  - hind hooves stay planted (≤ 2.4 cm/f during the push-off roll);
  - the rider lowers the lance (7), couches it at the right hip with the butt under the arm (12), draws the shoulder back (15),
    **drives** it forward with the horse's lunge (18), reaches full extension (21), withdraws (26) and raises it upright (33–40);
  - the lance runs parallel to the right side of the neck, ≥ 7 cm clear of the horse in every frame, and the fist never leaves the grip.
- **AN_Outrider_Death** (60 f), v3:
  - **horse:**
    - hit, head flung up (5);
    - stagger (10);
    - drops onto both front knees, with the cannons tucked back under (16);
    - hindquarters fold, so it lies on its belly, and it starts rolling (23);
    - rolls onto its +X flank (29) and hits the ground (35);
    - rebound (38), settles (43), head lowered (50–60);
    - legs loose and bent, with the top legs drooping.

    Every key is grounded, and a grounded in-between is added between neighbours, so the body never sinks or floats.
  - **rider:**
    - jolted back at the hit (5), and the lance is released (6);
    - pitched onto the neck as the forelegs fold (10);
    - thrown forward out of the saddle (13) and dives past the lowered head (17);
    - lands chest first 2.1 m ahead (21);
    - rolls onto his side (26) and onto his back (31), then lies limp (36–60).

    From f10 his root is driven in world space, independent of the horse, and every frame is grounded once he lands. QC:
    nothing passes through the horse in any frame of the throw.
  - **lance:** leaves the hand, tips outward and lands flat on the ground at f19, bounces slightly, then lies ≥ 46 cm from the horse.
  - **reins:** slip out of the fist and drop onto the withers (7–14).

## QA verdict
**SHIP WITH NOTES.**

- **Passes:** hooves planted in Idle/Move/Attack, seams 0, the rider's hands on target, the lance clears the rider in Idle/Move.
- **v3 fixes (Saba's review):** the lance floated (it now sits in the fist, 0.0 cm), there were no reins (now modelled), and
  the death was a stiff side-slide (now a thrown rider, a horse falling with grounded per-frame contact, a falling lance and
  dropped reins).
- **Minors:**
  - when couched, the lance butt tucks under the right upper arm, so a few vertices touch, as intended for a couched lance;
  - the reins and pennant are rigid (no cloth or rope simulation).


## v4 horse legs + rider (Saba: "Outrider and his horse aren't fully fixed")
- **Root cause of the "deformed, glitched" legs:** the foreleg IK pole was placed behind the leg, the same as for the
  hind leg. A horse's front knee (carpus) points forward and only the hock points back. The near-straight forelegs were
  twisted 140–160° about their own axis even while standing, and the forearm skin wrapped around the leg. The pole now
  comes from each leg's modelled bend direction (`horse_gait.leg_spec`), so a hoof at its rest spot gives exactly the
  modelled leg. Twist is ≤ 6° in every clip, and horse stretched edges dropped from about 360 to under 20 in Idle and Move.
- **Leg-to-body weights:** soft 10–20 cm blends instead of hard masks; leg segments rigid with a 3 cm joint blend.
- **Stirrups:** the stirrups and leathers are cut free from the skin (separate tack), so the swinging forelegs slide
  under them.
- **Rider:** sits upright, facing forward, with an assert in the build.
