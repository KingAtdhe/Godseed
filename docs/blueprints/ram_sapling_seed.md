# Ram, Ember Sapling, Ember Seed and altar: notes and QA

## Ram (hard-surface vehicle)
- **Mesh:** 8,000 tris. It is kept triangulated because it is a rigid, non-deforming hard-surface asset (retopology skill, triangle policy).
- **Rigid parts:** the wheels and the ram head + chains are cut out and split along their borders, so moving parts never stretch the frame.
- **Rig:** root > body > 4 wheels (centres measured from the outer wheel verts) + `ram` (pivot on the front roof beam).
- **Clips:**
  - AN_Ram_Idle;
  - AN_Ram_Move: 1 wheel turn per 64 f = 1.2 m/s, in place;
  - AN_Ram_Attack: haul back, fast slam, recoil;
  - AN_Ram_Death: collapses, one wheel comes off.
- **QA:** stretch 0, no flips. **SHIP.**

## Ember Sapling (creature)
- **Mesh:** QuadriFlow, 8,382 tris, 100 % quads, with emissive cracks and buds.
- **Rig:** 13 bones: trunk ×3, crown, branch arms ×2 per side, 4 root feet.
- **Weights:** distance weights (exponent 3) with region masks, smoothed, seams unified (0 cm).
- **Clips:**
  - AN_Ember_Sapling_Idle (90 f);
  - AN_Ember_Sapling_Walk (root waddle, 32 f);
  - AN_Ember_Sapling_Attack (raise → slam, anticipation and overshoot);
  - AN_Ember_Sapling_Cast;
  - AN_Ember_Sapling_Death (wilts).
- **QA:** ≤ 19 edges over 2× stretch at the deepest bend, seams 0. **SHIP WITH NOTES** (the flame buds are modelled geometry; add Godot fire FX on top).

## Ember Seed and altar
- **Seed:** 5,000 tris, rigid, with emissive lava cracks.
- **Seed clips:**
  - AN_Ember_Seed_Idle: bob and sway, 180 f; there is no spin, so the loop does not pop;
  - AN_Ember_Seed_Hit;
  - AN_Ember_Seed_Death: sinks into the cup.
- **Placement:** the seed origin goes 12 cm below the altar top (z = 0.528), so the claws grip the cup rim.
- **Altar:** 4,000 tris, static.
- **QA:** **SHIP.**
