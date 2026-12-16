class_name SfxBus
extends RefCounted
## Static door to the Sfx autoload, safe to call from any script at any time (also from tools and probes that
## compile scripts before autoloads exist). See scripts/game/sfx.gd.


static func _sfx() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("Sfx") if ml != null else null


static func play(n: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _sfx()
	if s:
		s.play(n, vol_db, pitch)


static func play_at(n: String, pos: Vector3, vol_db: float = 0.0) -> void:
	var s := _sfx()
	if s:
		s.play_at(n, pos, vol_db)


static func music(n: String, fade: float = 1.5) -> void:
	var s := _sfx()
	if s:
		s.music(n, fade)


static func voice(n: String) -> void:
	var s := _sfx()
	if s:
		s.voice(n)


## A line of the domain's god (Lore.GOD_VOICE keys, or "stage1".."stage4"); `variant` is the god's body or the
## Aspect id, for the lines that belong to it.
static func god(domain: String, key: String, variant: String = "") -> void:
	voice("%s_%s" % [domain, Lore.voice_key(domain, key, variant)])
