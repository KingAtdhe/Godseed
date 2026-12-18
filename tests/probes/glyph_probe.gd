extends SceneTree
## Which symbols the game's two fonts have (body: Godot's built-in font; titles: Cinzel). A symbol in neither comes from
## the system's fallback font, which a phone may not have.
func _init() -> void:
	var body := ThemeDB.fallback_font
	var cin: Font = load("res://art/ui/fonts/Cinzel.ttf")
	var want := [0x26A0, 0x25B6, 0x2605, 0x2606, 0x2709, 0x2192, 0x2193, 0x2713, 0x2022, 0xB7, 0xBB, 0x203A, 0x2014, 0x2013, 0xD7, 0x2026, 0x201C, 0x201E, 0x25CF, 0x25B8]
	var out := ""
	for c in want:
		out += "%X body=%s cinzel=%s\n" % [c, _own(body, c), _own(cin, c)]
	print(out)
	quit()

func _own(f: Font, c: int) -> bool:
	# has_char also looks in system fallbacks: ask the font's own data
	if f is FontFile:
		return (f as FontFile).has_char(c)
	return f.has_char(c)
