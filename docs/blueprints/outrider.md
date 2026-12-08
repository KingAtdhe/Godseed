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
- **Lance:** 3,198 tris (rigid).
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
- **AN_Outrider_Attack** (40 f):
  - the horse gathers onto its hind legs with the forelegs lifted (10–14), drives forward (17), plants (20), then steps back one foreleg at a time, lifting each hoof before it moves;
  - hind hooves stay planted (≤ 2.4 cm/f during the push-off roll);
  - the rider couches the lance (8), draws back (13), **strikes** (17) with an overshoot (20) and recovers.
  - The lance is held low at the right side, angled across the horse's neck.
- **AN_Outrider_Death** (46 f): the horse's head throws up, the forelegs buckle, it rolls onto its +X flank. Every key is grounded on the floor. The rider's root is solved so he lands on his back beside the horse; the lance falls flat.

## QA verdict
**SHIP WITH NOTES.**

- **Passes:** hooves planted in Idle/Move/Attack, seams 0, the rider's hands on target, the lance clears the rider in Idle/Move.
- **Minors:**
  - at the very top of the strike the lance passes close to the helm in a straight side view;
  - during the fall, the horse's legs drag on the floor (FK collapse).
