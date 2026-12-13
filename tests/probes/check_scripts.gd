extends SceneTree
func _initialize():
	for p in ["res://scripts/fx/skill_fx.gd","res://scripts/game/icons.gd","res://scripts/units/unit.gd","res://scripts/units/rigged_unit.gd","res://scripts/units/siege_unit.gd","res://scripts/units/weapon_fit.gd","res://scripts/units/seat_pose.gd","res://scripts/game/unit_defs.gd","res://scripts/game/champion_skill.gd","res://scripts/game/game_state.gd","res://scripts/game/sfx.gd","res://scripts/fx/projectile.gd","res://scripts/units/hero_flameborn.gd","res://scripts/game/battlefield.gd","res://scripts/world/world_map.gd","res://scripts/world/map_props.gd","res://scripts/world/minimap.gd","res://scripts/world/march_view.gd","res://scripts/test/unit_showcase.gd","res://scripts/game/sfx_bus.gd","res://scripts/game/game_settings.gd","res://scripts/ui/ui_kit.gd","res://scripts/ui/title.gd","res://scripts/world/world_overlay.gd","res://scripts/game/divine.gd","res://scripts/game/buildings.gd","res://scripts/city/city_view.gd"]:
		var s = load(p)
		print(p, " ok" if s != null and s.can_instantiate() else " FAIL")
	quit()
