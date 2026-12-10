class_name CameraController
extends Camera3D
## Player-controlled camera, pool-style. It always centres on the cap and looks the way the cap will shoot.
##   One finger drag: left/right swings round the cap (this is the aim), up/down tilts.
##   Pinch (or mouse wheel / trackpad pinch in the editor): zoom. Zooming out also rises towards a bird's-eye view.
## The camera only moves on its own during a shot, when it tracks the moving cap. It never turns by itself.

@export var cap_path: NodePath
## Touches that start on controls in this group (HUD buttons, power meter) don't move the camera.
@export var ui_block_group: StringName = &"hud_blocks_camera"

@export_group("Lens")
@export var fov_deg: float = 50.0

@export_group("Orbit")
## The camera starts facing from the cap towards this point (yard centre in M1, the hole from M2).
@export var aim_look_target: Vector3 = Vector3.ZERO
## Distance from the look point, closest and farthest zoom.
@export var min_distance: float = 2.5
@export var max_distance: float = 24.0
## Starting zoom, 0 = closest, 1 = farthest.
@export_range(0.0, 1.0) var start_zoom: float = 0.45
## Pitch at the closest and farthest zoom (degrees down from horizontal).
@export var close_pitch_deg: float = 16.0
@export var far_pitch_deg: float = 72.0
## How far the player can tilt away from the zoom's pitch, each way.
@export var tilt_range_deg: float = 20.0
## The camera looks this far ahead of the cap (closest, farthest zoom), so the cap sits low and you see the way ahead.
@export var look_ahead_close: float = 0.8
@export var look_ahead_far: float = 3.0

@export_group("Touch")
@export var orbit_deg_per_px: float = 0.25
@export var tilt_deg_per_px: float = 0.12
## 1.0 = the view follows the fingers' spread exactly.
@export var pinch_sensitivity: float = 1.0
@export var wheel_zoom_step: float = 0.05
## How smoothly the view follows your input (per second, exponential; higher = snappier).
@export var input_smoothing: float = 16.0

@export_group("Shot")
## How tightly the camera tracks the moving cap (per second, exponential).
@export var follow_speed: float = 6.0

## 0 = closest, 1 = farthest.
var zoom: float = 0.45
var tilt_offset: float = 0.0

var _cap: CapPhysics
var _heading: Vector3 = Vector3.FORWARD
var _yaw: float = 0.0
var _target_yaw: float = 0.0
var _zoom_smoothed: float = 0.45
var _tilt_smoothed: float = 0.0
var _focus: Vector3
var _touches: Dictionary = {}  # index -> Vector2, only touches that started off the HUD


func _ready() -> void:
	projection = Camera3D.PROJECTION_PERSPECTIVE
	fov = fov_deg
	far = 200.0
	_cap = get_node(cap_path) as CapPhysics
	zoom = start_zoom
	_zoom_smoothed = zoom
	_focus = _cap_focus()
	face_towards(aim_look_target)
	_yaw = _target_yaw
	_place()


## Current aim (unit vector on the ground): where the camera looks, and where the cap will shoot.
func get_heading() -> Vector3:
	return _heading


func follow_player(player: CapPhysics, target: Vector3) -> void:
	_touches.clear()
	_cap = player
	_focus = _cap_focus()
	face_towards(target)
	_yaw = _target_yaw
	_place()


func allow_gestures(enabled: bool) -> void:
	_touches.clear()
	set_process_unhandled_input(enabled)


## Point the aim from the cap towards a world point (used at the start and on reset).
func face_towards(point: Vector3) -> void:
	var d := point - _cap.global_position
	d.y = 0.0
	if d.length() > 0.1:
		set_heading(d.normalized())


func set_heading(dir: Vector3) -> void:
	_heading = Vector3(dir.x, 0.0, dir.z).normalized()
	_target_yaw = rad_to_deg(atan2(-_heading.x, -_heading.z))


## Swing the aim round the cap. Positive degrees turn to the right on screen.
func orbit(degrees: float) -> void:
	set_heading(_heading.rotated(Vector3.UP, -deg_to_rad(degrees)))


func tilt(degrees: float) -> void:
	tilt_offset = clampf(tilt_offset + degrees, -tilt_range_deg, tilt_range_deg)


func zoom_by(amount: float) -> void:
	zoom = clampf(zoom + amount, 0.0, 1.0)


## True once the view has caught up with the latest input (it is not moving).
func is_view_settled() -> bool:
	return is_equal_approx(_yaw, _target_yaw) and is_equal_approx(_zoom_smoothed, zoom) \
			and is_equal_approx(_tilt_smoothed, tilt_offset) and _focus.is_equal_approx(_cap_focus())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if not _is_over_ui(t.position):
				_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if not _touches.has(d.index):
			return
		if _touches.size() == 1:
			var delta := d.position - (_touches[d.index] as Vector2)
			orbit(delta.x * orbit_deg_per_px)
			tilt(delta.y * tilt_deg_per_px)
		elif _touches.size() >= 2:
			var other_index: int = -1
			for k in _touches.keys():
				if k != d.index:
					other_index = k
					break
			var other: Vector2 = _touches[other_index]
			var before := (_touches[d.index] as Vector2).distance_to(other)
			var after := d.position.distance_to(other)
			if before > 1.0 and after > 1.0:
				# Fingers apart = zoom in. Scaled so distance follows the fingers' spread.
				zoom_by(-log(after / before) / log(max_distance / min_distance) * pinch_sensitivity)
		_touches[d.index] = d.position
	elif event is InputEventMagnifyGesture:
		var m := event as InputEventMagnifyGesture
		zoom_by(-log(maxf(m.factor, 0.01)) / log(max_distance / min_distance) * pinch_sensitivity)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var b := (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-wheel_zoom_step)
		elif b == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(wheel_zoom_step)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-input_smoothing * delta)
	_yaw = _approach_angle(_yaw, _target_yaw, k)
	_zoom_smoothed = _approach(_zoom_smoothed, zoom, k, 0.0005)
	_tilt_smoothed = _approach(_tilt_smoothed, tilt_offset, k, 0.01)
	# Auto panning: track the cap (fast enough to keep a moving cap in view, smooth on reset).
	var f := 1.0 - exp(-follow_speed * delta)
	var target := _cap_focus()
	_focus = target if _focus.distance_to(target) < 0.002 else _focus.lerp(target, f)
	_place()


func _place() -> void:
	var distance := min_distance * pow(max_distance / min_distance, _zoom_smoothed)
	var pitch := clampf(lerpf(close_pitch_deg, far_pitch_deg, _zoom_smoothed) + _tilt_smoothed, 3.0, 89.0)
	var basis := Basis.from_euler(Vector3(deg_to_rad(-pitch), deg_to_rad(_yaw), 0.0))
	var ahead := -Basis.from_euler(Vector3(0.0, deg_to_rad(_yaw), 0.0)).z
	var look_point := _focus + ahead * lerpf(look_ahead_close, look_ahead_far, _zoom_smoothed)
	global_transform = Transform3D(basis, look_point + basis.z * distance)


func _cap_focus() -> Vector3:
	var p := _cap.global_position
	p.y = 0.0
	return p


func _is_over_ui(screen_pos: Vector2) -> bool:
	for node in get_tree().get_nodes_in_group(ui_block_group):
		var c := node as Control
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(screen_pos):
			return true
	return false


static func _approach(from: float, to: float, k: float, snap: float) -> float:
	return to if absf(to - from) < snap else lerpf(from, to, k)


static func _approach_angle(from_deg: float, to_deg: float, k: float) -> float:
	if absf(angle_difference(deg_to_rad(from_deg), deg_to_rad(to_deg))) < 0.0005:
		return to_deg
	return rad_to_deg(lerp_angle(deg_to_rad(from_deg), deg_to_rad(to_deg), k))
