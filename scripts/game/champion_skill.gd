class_name ChampionSkill
extends RefCounted
## Active skills of champions and god bodies (GDD: they fire on round 5, then every 10 rounds; a round = 1 s).
## Five kinds cover the 25 champions:
##   strike = a heavy blow (x3) on the target and half of that on enemies within 2.5 m of it
##   volley = hits up to 3 enemies near the target for x1.6
##   heal   = heals every ally within 8 m by 12% of their health
##   guard  = allies within 8 m take 34% less damage for 6 s
##   rally  = allies within 8 m deal 28% more damage for 6 s
## Heal, guard and rally x the champion's rarity (Unit.skill_power); it is in the damage of the other two already.

const STRIKE := 3.0
const SPLASH := 0.5
const VOLLEY := 1.6
const HEAL := 0.12
const GUARD := 0.34
const RALLY := 0.28
const BUFF_SECS := 6.0


static func fire(u: Unit, target: Unit) -> void:
	if not is_instance_valid(u) or not u.alive:
		return
	if u.skill in ["strike", "volley"] and (not is_instance_valid(target) or not target.alive):   # it fell during the swing
		target = u.find_enemy(u.attack_range + 2.0)
		if target == null:
			return
	var parent := u.get_parent()
	var col := Color(1.0, 0.75, 0.3)
	var pw := u.skill_power
	var at := u.global_position   # where the ring opens: a blow where it lands, a call round the caller
	match u.skill:
		"strike":
			var dmg := u.damage * STRIKE
			at = target.global_position
			target.take_damage(dmg, u)
			for e in _near(u, at, 2.5, true):
				if e != target:
					e.take_damage(dmg * SPLASH, u)
			ImpactFX.spawn(parent, at + Vector3.UP * 0.8, "hit", 2.2)
			col = Color(1.0, 0.45, 0.2)
		"volley":
			at = target.global_position   # the ring marks where the volley falls, as wide as it reaches
			var hit := 0
			for e in _near(u, target.global_position, 4.0, true):
				if u.ranged:   # a missile for each of them, and it hurts when it arrives
					Projectile.launch(parent, u._muzzle(), e, u.damage * VOLLEY, u, u.projectile_kind)
				else:
					e.take_damage(u.damage * VOLLEY, u)
					ImpactFX.spawn(parent, e.global_position + Vector3.UP * 0.9, "hit", 1.3)
				hit += 1
				if hit >= 3:
					break
			col = Color(0.55, 0.85, 1.0)
		"heal":
			for a in _near(u, u.global_position, 8.0, false):
				a.heal(a.max_hp * HEAL * pw)
			col = Color(0.5, 1.0, 0.55)
		"guard":
			for a in _near(u, u.global_position, 8.0, false):
				a.buff(1.0, 1.0 - GUARD * pw, BUFF_SECS)
			col = Color(0.95, 0.85, 0.4)
		"rally":
			for a in _near(u, u.global_position, 8.0, false):
				a.buff(1.0 + RALLY * pw, 1.0, BUFF_SECS)
			col = Color(1.0, 0.6, 0.85)
	var reach: float = {"heal": 8.0, "guard": 8.0, "rally": 8.0, "volley": 4.0}.get(u.skill, 3.0)
	var dm := UnitDefs.domain_of(String(u.get_meta("type", "")))
	FxLayer.power(parent, at, dm, reach, u.skill in ["strike", "volley"])
	if u.skill in ["heal", "guard", "rally"]:
		SkillFX.ring(parent, at, col, reach, 1.1, SkillFX.circle_of(dm) if dm != "" else "ring_shock", true)
		for a in _near(u, u.global_position, 8.0, false):      # who has it shows it
			FxLayer.puff(parent, a.global_position + Vector3.UP * 0.3, {"sprite": "sparkle", "n": 5, "life": 1.1, "size": 0.42, "r": 0.45, "up": 1.5, "add": true, "erode": 0.3, "boost": 1.4,
					"burst": 0.4, "grow": [0.5, 1.0], "cols": [Color(col, 0.0), Color(col, 0.95), Color(col, 0.0)], "offs": [0.0, 0.2, 1.0]})
	elif u.skill == "strike" and UnitDefs.GODS.has(String(u.get_meta("type", ""))):
		FxLayer.shake(parent, 0.18)
	SkillFX.label(parent, u, u.skill_name, col)
	SfxBus.play_at("skill_" + u.skill, u.global_position)


## Living units of the other side (enemies = true) or the same side within r of p, nearest first.
static func _near(u: Unit, p: Vector3, r: float, enemies: bool) -> Array[Unit]:
	var out: Array[Unit] = []
	for n in u.get_tree().get_nodes_in_group("units"):
		var o := n as Unit
		if o == null or not o.alive or o.is_structure:
			continue
		if (o.team != u.team) != enemies:
			continue
		if Vector2(o.global_position.x - p.x, o.global_position.z - p.z).length() <= r + o.radius:
			out.append(o)
	out.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.global_position.distance_squared_to(p) < b.global_position.distance_squared_to(p))
	return out
