# GODSEED in Godot 4.3

Open the repository root in Godot 4.3+ (Project Manager → Import → `project.godot`). Press F5 to run the
**Unit Showcase** (`res://scenes/test/UnitShowcase.tscn`).

## Layout
| Path | What |
|---|---|
| `art/<unit>/*_anim.glb` | game assets: mesh + skeleton + all `AN_` clips (Godot imports them on first open) |
| `scenes/units/*.tscn` | one scene per unit: Militia, Slinger, Outrider, Ram, EmberSapling, EmberSeed (with its altar), Flameborn |
| `scripts/units/unit.gd` | `Unit`: instances the GLB, finds the AnimationPlayer, `play("Walk")` etc. |
| `scripts/units/hero_flameborn.gd` | Flameborn: fire crown on the head and flare during Cast; `sword_drawn()` |
| `scripts/fx/fire_crown.gd` | `FireCrown`: GPU particles + flickering light, built in code |
| `scripts/test/unit_showcase.gd` | test bench (controls below) |

Excluded from import (`.gdignore`): `tools/`, `docs/`, and every `art/*/blend`, `renders`, `source` and `textures`
folder. The textures are embedded in the GLBs. Blender and FBX import are off in the project settings.

## Using a unit
```gdscript
var u: Unit = preload("res://scenes/units/Militia.tscn").instantiate()
add_child(u)
u.play("Walk")                  # states: u.states()
u.position += -u.global_basis.z * u.move_speed * delta   # all clips are in place; move the node at move_speed
u.state_finished.connect(func(s): if s == "Attack": u.play("Idle"))
```
- **Facing:** every unit faces −Z (Godot forward).
- **Looping clips:** Idle, Walk, Move and CombatIdle. The other clips play once and then emit `state_finished`.
- **Cross-fade:** 0.15 s by default (`blend_time`).

## Clips and ground speeds
| Unit | States | Walk / Move speed |
|---|---|---|
| Militia | Idle, Walk, Attack, Death | 0.94 m/s |
| Slinger | Idle, Walk, Attack (throws a stone), Death | 1.13 m/s |
| Outrider | Idle, Move (trot), Attack, Death | 1.75 m/s |
| Ram | Idle, Move, Attack, Death (falls apart) | 1.2 m/s |
| Ember Sapling | Idle, Walk, Attack, Cast, Death | ~0.75 m/s (root shuffle, tune by eye) |
| Ember Seed | Idle, Hit, Death | static (sits on its altar) |
| Flameborn | Idle, Walk, Draw, CombatIdle, Attack, Sheathe, Cast, Death | 0.93 m/s |

Flameborn flow: Idle/Walk (sword on back) → Draw → CombatIdle ↔ Attack → Sheathe → Idle. Death can play from any state.

## Showcase controls
- **← / →:** select a unit.
- **↑ / ↓:** step through that unit's states.
- **1–8:** play state N on every unit.
- **Space:** replay the selected unit's current state.
- **W:** walk test. Every unit walks or moves forward at its authored speed, which is the in-game foot-sliding check.
- **R:** reset positions.
- **Mouse wheel:** zoom.

## Not yet verified in the editor
These files were written without running Godot: the build machine was not allowed to run the downloaded Godot binary.
The scripts pass the `gdtoolkit` parser. On first open, check the Output panel for warnings and tell Claude about any.
