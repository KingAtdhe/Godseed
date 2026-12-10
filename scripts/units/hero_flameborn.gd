extends Unit
## Flameborn: adds the fire crown on the FX_FireCrown socket (an empty on the head bone in the GLB, imported by Godot
## as a BoneAttachment3D child, so it follows every head movement) and flares it during the Cast.
## Sword flow for gameplay code: Idle/Walk (sword on back) -> Draw -> CombatIdle <-> Attack -> Sheathe -> Idle.

var crown: FireCrown


func _ready() -> void:
	super._ready()
	var socket := Unit.find_node_named(self, "FX_FireCrown")
	if socket == null:
		push_warning("Flameborn: FX_FireCrown socket not found, fire crown attached to the unit root")
		socket = self
	crown = FireCrown.new()
	socket.add_child(crown)


func play(s: String, blend: float = -1.0) -> void:
	super.play(s, blend)
	if crown:
		crown.flare(1.8 if s == "Cast" else 1.0)


## True while the greatsword is in his hands (gameplay uses this to pick Attack vs. Draw first).
func sword_drawn() -> bool:
	return state in ["Draw", "CombatIdle", "Attack"]
