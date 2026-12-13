class_name Icons
extends RefCounted
## UI pictures: resource, class, domain and power icons (art/ui/icons, cut from the ElevenLabs icon set) and unit
## portraits (art/ui/portraits, head-and-shoulders crops of the reference images; T1 units and Flameborn are
## renders of their models). A missing picture returns null, so UI code can always ask.

static var _cache := {}


static func _tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = t
	return t


static func res(r: String) -> Texture2D:
	return _tex("res://art/ui/icons/%s.png" % r)


static func cls(c: String) -> Texture2D:
	return _tex("res://art/ui/icons/class_%s.png" % c)


static func domain(d: String) -> Texture2D:
	return _tex("res://art/ui/icons/domain_%s.png" % d)


static func power(p: String) -> Texture2D:
	return _tex("res://art/ui/icons/power_%s.png" % p)


## Portrait of a troop, champion or god body; falls back to the troop's class icon.
static func troop(id: String) -> Texture2D:
	var t := _tex("res://art/ui/portraits/%s.png" % id)
	if t == null and UnitDefs.TROOPS.has(id):
		t = cls(UnitDefs.TROOPS[id]["cls"])
	return t


static func portrait(id: String) -> Texture2D:
	return _tex("res://art/ui/portraits/%s.png" % id)
