class_name RTSCamera
extends Camera3D
## Mobile RTS camera: looks down at `focus` from `pitch_deg`, `distance` away. The battlefield script feeds it
## gestures: pan_screen() for a one-finger drag (the ground under the finger stays under the finger), zoom_by()
## for a pinch or the mouse wheel. Focus is kept inside `bounds`; zoom eases toward its target.

@export var pitch_deg: float = 52.0
## Pitch near (at 10 m) and far (at 40 m): close up the camera comes down to the men. (0, 0) = `pitch_deg` at every zoom.
@export var pitch_range: Vector2 = Vector2.ZERO
@export var yaw_deg: float = 0.0
@export var distance: float = 22.0
@export var min_distance: float = 8.0
@export var max_distance: float = 45.0
## Allowed focus area on the ground (x, z).
@export var bounds: Rect2 = Rect2(-30, -30, 60, 60)
## Zoom easing speed (1/s).
@export var zoom_smooth: float = 10.0

var focus := Vector3.ZERO
var _zoom_target := 22.0
var _ground := Plane(Vector3.UP, 0.0)


func _ready() -> void:
	_zoom_target = distance
	fov = 40.0
	far = 300.0
	_apply()


func _process(delta: float) -> void:
	if not is_equal_approx(distance, _zoom_target):
		distance = lerpf(distance, _zoom_target, minf(1.0, zoom_smooth * delta))
		_apply()


## Ground point under a screen position (null when the ray misses the ground).
func ground_at(screen: Vector2) -> Variant:
	return _ground.intersects_ray(project_ray_origin(screen), project_ray_normal(screen))


## Drag the ground from screen point a to screen point b.
func pan_screen(a: Vector2, b: Vector2) -> void:
	var pa: Variant = ground_at(a)
	var pb: Variant = ground_at(b)
	if pa == null or pb == null:
		return
	focus += (pa as Vector3) - (pb as Vector3)
	_apply()


## factor > 1 zooms out, < 1 zooms in.
func zoom_by(factor: float) -> void:
	_zoom_target = clampf(_zoom_target * factor, min_distance, max_distance)


func look_at_point(p: Vector3) -> void:
	focus = Vector3(p.x, 0, p.z)
	_apply()


func _apply() -> void:
	focus.x = clampf(focus.x, bounds.position.x, bounds.end.x)
	focus.z = clampf(focus.z, bounds.position.y, bounds.end.y)
	focus.y = 0.0
	if pitch_range != Vector2.ZERO:
		pitch_deg = lerpf(pitch_range.x, pitch_range.y, smoothstep(10.0, 40.0, distance))
	var pitch := deg_to_rad(pitch_deg)
	var yaw := deg_to_rad(yaw_deg)
	# yaw 0: the camera sits on the +Z side looking toward -Z (the player's army faces -Z, away from the camera)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var aim := focus + Vector3.UP * 0.8
	global_position = aim + back * distance
	look_at(aim, Vector3.UP)
