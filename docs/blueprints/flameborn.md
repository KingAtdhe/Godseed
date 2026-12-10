# Flameborn (v2): stance blueprints, clips, QA

## Reference and mesh
- **Concept:** Saba's turnaround sheet. A towering ember god-knight in cracked black lava armour with gold trim, a horned great-helm with a fire crown, and a greatsword carried on the back with the handle over the right shoulder.
- **Mesh (unchanged design):**
  - body 23,599 tris;
  - helm 4,200 (rigid on `head`);
  - greatsword 2,200 (on `weapon`).
- **Textures:** BC/ORM/N/E. Small black bake misses were patched; the deep normal-map cracks are real sculpt detail and were kept.
- **Size:** 2.12 m to the top of the helm.

## Rig
- **Layout:** the shared humanoid layout (24 bones plus `weapon`). The landmarks are the v1 measurements; the knee sits 4 cm forward of the hip-ankle line, so it bends the real way.
- **Weights:** bone heat cannot solve this layered armour, so v2 starts from the v1 weights (same mesh, same bones), then runs:
  - the clavicle and crotch clean-up (`crotch_w` 0.8, so the tabard follows the pelvis);
  - knee sharpening;
  - seam unification.
- **`FX_FireCrown`:** an empty on the head bone, 3 cm under the top of the helm, where the Godot fire-crown effect attaches.
- **Sword, two states blended per frame:**
  - **back:** rides on `spine_03`, snug against the armour (1.6 cm closer than v1);
  - **hand:** right fist 24.5 cm from the pommel, just under the guard; left fist 12 cm below it on the handle. Both arms are IK-solved to the sword, and the fists are turned (40° max at the wrist) so the handle runs through them;
  - **elbows:** always aim outward from their own shoulder, so they never flip at any height.

## STANCE blueprints
| | Idle (sword on back) | Combat guard (sword in hand) |
|---|---|---|
| Feet | under the hips, left 4 cm ahead, toes out 6° / 10° | wide: left 20 cm forward pointing at the enemy, right 18 cm back, turned out 32° |
| Knees | 6° past the modelled bend (soft, never locked) | 24° (braced) |
| Pelvis | turned 4° right, 1 cm down | turned 12° right, about 6 cm down |
| Spine / chest | chest up, shoulders back (spine −1 / −2 / −2°) | leaning in slightly (4 / 3 / 2°), chest squared to the front |
| Head | chin slightly down (+3°), slow look around ±8° | level, eyes on the enemy |
| Arms | relaxed, fists beside the thighs | two-handed grip on the centreline in front of the belly, 40 cm forward, tip up at the enemy's head height |
| Weight | 50/50 | 55 % front foot |
| Read | calm, dominant, unhurried | coiled, heavy, ready to cleave |

## Clips (30 fps, in place)
- **AN_Flameborn_Idle** (96 f loop): slow heavy breathing, shoulders rising, a slow look around.
- **AN_Flameborn_Walk** (36 f loop): heavy deliberate steps of 0.56 m (**0.93 m/s**), small arm swing, sword on the back.
- **AN_Flameborn_Draw** (34 f):
  - reaches over the right shoulder, the shoulder rolling back as anticipation (9);
  - grips (11);
  - pulls the blade straight up out of the strap (16);
  - brings it horizontal behind the head (21), then up (25);
  - brings it overhead to the front as the left hand joins (29);
  - settles into the guard (34).
- **AN_Flameborn_CombatIdle** (60 f loop): breathing in the guard while the tip draws a small slow circle.
- **AN_Flameborn_Attack** (48 f):
  - weight shifts back and the sword is raised behind the head (anticipation, 14 f);
  - holds (18);
  - the front foot drives in, then hips, chest and arms: a two-handed overhead chop down to knee height (4-frame action, impact at 22);
  - overshoot (25), hold (31);
  - recovers to the guard while the front foot steps back.
- **AN_Flameborn_Sheathe** (34 f): the draw in reverse.
- **AN_Flameborn_Cast** (52 f, sword on back):
  - gathers fire into both fists at the chest, crouched with chin down (12–16);
  - throws both arms up and wide, chest open and head back as the crown flares (21–34);
  - settles.
- **AN_Flameborn_Death** (72 f, sword on back):
  - the blow staggers him back with his head snapped back (6);
  - his knees give and he drops onto both knees (20), then sways (28);
  - he topples forward (36) and lands flat on his front (42), with a small bounce (45);
  - lies still. Every frame from 36 on is exactly on the floor.

Game flow: Idle / Walk → Draw → CombatIdle ↔ Attack → Sheathe → Idle. Death can play from any state; its first frame is the idle pose.

## QA (audit_anim + renders, front / side / 3/4)
- **Floor:** never below 0 cm in any clip; the death lies at 0.0 cm.
- **Grip:** the right fist is on the grip at 0.0 cm, the left fist on the handle within 0.4 cm in the guard and attack (1.5 cm at one recovery frame).
- **Wrists:** at most 39° when turned to the handle. Twist elsewhere: ankles up to 21°, shins up to 27° on the knees.
- **Jumps:** none, apart from the sword itself sweeping fast during the draw swing and the chop (the motion is the point).
- **Known:**
  - with both arms overhead, the pauldrons compress (the armour is skinned, not separate plates);
  - the fists are modelled closed, so the Cast reads as clenched fists rather than open palms.
