class_name SeasonPass
extends RefCounted
## The Season Pass (GDD "Monetization"): thirty steps an Age, climbed by playing: Daily Rites and the weekly event. Every step
## has a gift for everyone and one for those who bought the Pass. The bought side holds looks, Ichor and speed-ups only. Bought late,
## it pays every step already climbed. Progress is the realm's (Game.pass_points, Game.pass_got); the Pass itself is Store's.

const STEPS := 30
const STEP := 100                  # points a step
const RITE := 10                   # a Daily Rite claimed
const RITES := 30                  # the Rite of the Day
const EVENT := 20                  # a milestone of the weekly event


static func step(points: int) -> int:
	return clampi(points / STEP, 0, STEPS)


## What step `n` (1-30) gives: {ichor, m5, h1, h8, relics} and, on the bought side, {"own": what Store keeps, "title": ...}.
static func gift(n: int, paid: bool) -> Dictionary:
	if paid:
		match n:
			1: return {"own": "banner:pilgrim"}
			10: return {"own": "trail:stars"}
			20: return {"own": "banner:vigil"}
			30: return {"ichor": 200, "title": "Pilgrim of the Age"}
		return {"h8": 1} if n % 5 == 0 else {"ichor": 40}
	if n == STEPS:
		return {"h8": 1}
	if n % 5 == 0:
		return {"h1": 1, "relics": 5}
	return {"ichor": 10} if n % 3 == 0 else {"m5": 2}


static func key(n: int, paid: bool) -> String:
	return ("p%d" if paid else "f%d") % n


## The gifts that can be taken now: [[step, bought side], ...].
static func open(points: int, got: Array, has_pass: bool) -> Array:
	var out := []
	for n in range(1, step(points) + 1):
		for paid in ([false, true] if has_pass else [false]):
			if not got.has(key(n, paid)):
				out.append([n, paid])
	return out
