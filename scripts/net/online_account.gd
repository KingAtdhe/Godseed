class_name OnlineAccount
extends RefCounted
## The key to the online account: a secret of 43 characters the server gave this phone once. It IS the account, so it has a file
## of its own (user://online_key.cfg, readable by the app alone), is never printed, never shown and never sent anywhere but to the
## world it came from. One section for each world's address, so a test world does not overwrite another one's account.

const PATH := "user://online_key.cfg"
const NET := "user://online.cfg"      # what is no secret: the address typed into a debug build


## The world's address as a socket: "" when there is none. Players' builds only speak encrypted (wss); a debug build may
## name any world: in the title's row, or by GODSEED_ONLINE_URL.
static func url() -> String:
	var u := String(ProjectSettings.get_setting("godseed/online/url", ""))
	if OS.is_debug_build():
		var c := ConfigFile.new()
		if OS.has_environment("GODSEED_ONLINE_URL"):
			u = OS.get_environment("GODSEED_ONLINE_URL")
		elif c.load(NET) == OK:
			u = String(c.get_value("world", "url", u))
	return whole(u)


## "host", "host:7400", "wss://host" ... as a whole address; "" for one that may not be used.
static func whole(u: String) -> String:
	u = u.strip_edges()
	if u == "":
		return ""
	if u.begins_with("https://") or u.begins_with("http://"):
		u = "ws" + u.substr(4)
	if not u.contains("://"):
		u = ("ws://" if OS.is_debug_build() else "wss://") + u
	if not (u.begins_with("wss://") or (OS.is_debug_build() and u.begins_with("ws://"))):
		return ""
	if not u.trim_prefix("wss://").trim_prefix("ws://").contains("/"):
		u += "/v1/ws"
	return u


static func set_debug_url(u: String) -> void:
	var c := ConfigFile.new()
	c.load(NET)
	c.set_value("world", "url", u.strip_edges())
	c.save(NET)


## The web address of a path of the same world ("/v1/land").
static func web(u: String, path: String) -> String:
	var at := u.find("/v1/ws")
	return "http" + u.substr(2, (at if at >= 0 else u.length()) - 2) + path


static func secret(u: String) -> String:
	var c := ConfigFile.new()
	return String(c.get_value(_part(u), "device", "")) if c.load(PATH) == OK else ""


## Kept before anything else happens with the account. False when the phone could not write it.
static func keep(u: String, device: String) -> bool:
	var c := ConfigFile.new()
	c.load(PATH)
	c.set_value(_part(u), "device", device)
	return c.save(PATH) == OK and secret(u) == device


static func forget(u: String) -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	if c.has_section(_part(u)):
		c.erase_section(_part(u))
	c.save(PATH)


static func _part(u: String) -> String:
	return "world " + u.sha256_text().left(16)
