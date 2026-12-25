extends Node
## The online world as the phone knows it (autoload "Online"): the connection to the world server (server/PROTOCOL.md), the player's own
## state, and what is seen of the others. The server decides everything; this only sends wishes and keeps what it was told.
## CONTRACT between the two halves of the client (producer, 25 Dec 2026). `scripts/net/` and the screens fill it, the map view
## (`scripts/world/online_map.gd`) reads it. Add to it freely; do not rename what stands here.

signal status_changed                      # status
signal me_changed(sections: PackedStringArray)   # which parts of `me` are new
signal chunk_changed(c: int)               # chunks[c] is new or different
signal marches_changed                     # others[] or me.marches
signal march_lost(id: int)
signal pushed(kind: String, d: Dictionary) # done, stage, home, march, relief, mail, chat, alliance, season ... as they come
signal refused(code: String, command: String)    # a command the server did not take, after its text was shown

enum {OFF, CONNECTING, SIGNED_IN, RECONNECTING, REPLACED, UPDATE_NEEDED}

var status := OFF
var account := 0
var has_city := false
var me := {}                 # sections of the push `me`, each replaced whole
var land: OnlineLand         # the unchanging land: tiles, sites (null until it is there)
var chunks := {}             # chunk number -> {"v": int, "cities": {id: city}, "sites": {site id: [left, back]}}
var others := {}             # march id -> march of somebody else, as sent
var season := {}


## World time now, in ms, from the server's clock only.
func now() -> int:
	return 0


## Sends a command. `answer` gets (ok: bool, d: Dictionary, code: String). Commands that spend get their key and are sent again after a lost line.
func ask(_command: String, _d := {}, _answer := Callable()) -> void:
	pass


## The map tells which chunks are on the screen (at most 36, nearest first); the rest is let go.
func watch(_numbers: PackedInt32Array) -> void:
	pass


## A march's place now in tiles as floats (axial q, r), by the protocol's rule for paths.
func march_at(_m: Dictionary) -> Vector2:
	return Vector2.ZERO
