class_name CameraController
extends Camera3D
## Orthographic camera with a simple, readable flow:
##   OVERHEAD    bird's-eye view of the whole yard (game start and between shots)
##   AIM         tap your cap: glide in behind it, facing from the cap towards aim_look_target; then the
##               view orbits round the cap as the aim swings (pool-style), always looking down the shot line
##   FOLLOW      after release: follow behind the cap, keeping the player's heading
##   HOLD        cap stopped: stay on it briefly
##   RETURN      ease back to OVERHEAD
## With motion_enabled = false the camera stays in OVERHEAD the whole time.

signal view_changed(phase: int)

@export var cap_path: NodePath
@export var motion_enabled: bool = true

@export_group("Overhead view")
@export var pitch_deg: float = 50.0
@export var yaw_deg: float = 0.0
@export var distance: float = 20.0
@export var yard_size: Vector2 = Vector2(14.0, 8.0)
@export var yard_center: Vector3 = Vector3.ZERO
@export var wall_height: float = 0.6
## Extra room around the yard in the overhead framing (1.0 = tight).
@export var frame_margin: float = 1.08

@export_group("Aim view (behind the cap)")
## Where the aim view faces from the cap (yard centre for M1; the hole from M2).
@export var aim_look_target: Vector3 = Vector3.ZERO
@export var aim_pitch_deg: float = 42.0
## The aim view zooms to fit the whole line from the cap to the first wall it points at (plus this margin),
## so you always see where you're going in any arena.
@export var aim_ahead_margin: float = 1.0
## Longest line the aim view tries to fit (world units).
@export var aim_view_max_reach: float = 16.0
## Where the cap sits on screen while aiming (0 = top, 1 = bottom). Leaves room below to pull down.
@export_range(0.3, 0.9) var aim_cap_screen_y: float = 0.6
## Where the far end of the line sits on screen (0 = top).
@export_range(0.0, 0.4) var aim_far_screen_y: float = 0.08
## Ortho size limits while aiming (smaller = closer).
@export var aim_min_size: float = 5.0
@export var aim_max_size: float = 14.0
## How quickly the view swings round when the aim turns, and zooms (per second, exponential).
@export var aim_turn_speed: float = 14.0
@export var aim_zoom_speed: float = 6.0
## Seconds to glide from overhead into the aim view.
@export var aim_in_time: float = 0.35

@export_group("Shot follow")
@export var follow_pitch_deg: float = 28.0
@export var follow_size: float = 3.6
@export var follow_lead: float = 0.8
## Seconds to settle from the aim view into the follow framing.
@export var follow_in_time: float = 0.25
## How tightly the camera tracks the cap during the shot (per second, exponential).
@export var follow_speed: float = 8.0
## Seconds to stay on the stopped cap before returning to overhead.
@export var settled_hold_time: float = 0.8
## How quickly the camera eases back to overhead (per second, exponential).
@export var return_speed: float = 3.0

enum Phase { OVERHEAD, AIM, FOLLOW, HOLD, RETURN }

var phase: Phase = Phase.OVERHEAD

var _cap: CapPhysics
var _phase_time: float = 0.0
var _default_size: float = 10.0
var _focus: Vector3
var _pitch: float
var _yaw: float
var _heading: Vector3 = Vector3.FORWARD
var _from_focus: Vector3
var _from_pitch: float
var _from_yaw: float
var _from_size: float


func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	far = distance * 3.0
	_cap = get_node_or_null(cap_path) as CapPhysics
	if _cap != null:
		_cap.shot_started.connect(_on_shot_started)
		_cap.shot_settled.connect(_on_shot_settled)
	get_viewport().size_changed.connect(_update_default_size)
	_update_default_size()
	_focus = yard_center
	_pitch = pitch_deg
	_yaw = yaw_deg
	size = _default_size
	_place()


## Glide behind the cap, ready to shoot. Returns false if camera motion is off.
func enter_aim_view() -> bool:
	if not motion_enabled or _cap == null:
		return false
	var to_target := aim_look_target - _cap.global_position
	to_target.y = 0.0
	if to_target.length() < 0.5:
		# Cap is on the target: keep facing the way the overhead camera faces.
		to_target = -Basis.from_euler(Vector3(0.0, deg_to_rad(yaw_deg), 0.0)).z
	_heading = to_target.normalized()
	_set_phase(Phase.AIM)
	return true


## Back to the bird's-eye view (cancel aiming).
func exit_aim_view() -> void:
	if phase == Phase.AIM:
		_set_phase(Phase.RETURN)


## Current aim heading (unit vector on the ground).
func get_heading() -> Vector3:
	return _heading


## Swing the aim round the cap. Positive radians turn the aim to the right on screen.
func rotate_heading(radians: float) -> void:
	_heading = _heading.rotated(Vector3.UP, -radians).normalized()


## True once the camera has glided in behind the cap (aiming may start; power and steering are
## measured in screen pixels, so later turning or zooming doesn't disturb them).
func is_aim_view_ready() -> bool:
	return phase == Phase.AIM and _phase_time >= aim_in_time


## True when the aim view has also finished turning and zooming (the camera is perfectly still).
func is_aim_view_settled() -> bool:
	return is_aim_view_ready() \
			and is_equal_approx(_yaw, _heading_yaw()) \
			and is_equal_approx(size, _aim_frame()[1] as float)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled and phase != Phase.OVERHEAD:
		_set_phase(Phase.RETURN)


func _set_phase(p: Phase) -> void:
	_from_focus = _focus
	_from_pitch = _pitch
	_from_yaw = _yaw
	_from_size = size
	phase = p
	_phase_time = 0.0
	view_changed.emit(p)


func _update_default_size() -> void:
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var pitch := deg_to_rad(pitch_deg)
	# Vertical screen extent of the yard seen at this pitch, plus wall height.
	var depth_extent := yard_size.y * sin(pitch) + wall_height * cos(pitch)
	_default_size = maxf(depth_extent, yard_size.x / aspect) * frame_margin


func _on_shot_started() -> void:
	if not motion_enabled:
		return
	# Coming from the aim view, keep the player's heading so the shot is seen from where they "sit".
	# Without an aim view (debug shot), look along the shot.
	if phase != Phase.AIM:
		_heading = _cap.last_shot_direction
	_set_phase(Phase.FOLLOW)


func _on_shot_settled(_distance: float, _peak: float, _duration: float) -> void:
	if phase == Phase.FOLLOW:
		_set_phase(Phase.HOLD)


func _process(delta: float) -> void:
	_phase_time += delta
	match phase:
		Phase.AIM:
			var frame := _aim_frame()
			if _phase_time < aim_in_time:
				_blend_to(frame[0], aim_pitch_deg, _heading_yaw(), frame[1], aim_in_time)
			else:
				# Orbit round the cap with the aim, zooming so the whole line ahead stays in view.
				var target_yaw := _heading_yaw()
				if absf(angle_difference(deg_to_rad(_yaw), deg_to_rad(target_yaw))) < 0.005:
					_yaw = target_yaw
				else:
					_yaw = rad_to_deg(lerp_angle(deg_to_rad(_yaw), deg_to_rad(target_yaw), 1.0 - exp(-aim_turn_speed * delta)))
				size = lerpf(size, frame[1], 1.0 - exp(-aim_zoom_speed * delta))
				if absf(size - frame[1]) < 0.01:
					size = frame[1]
				# Keep the cap at the same screen spot, looking along the current (smoothed) yaw.
				var view_dir := -Basis.from_euler(Vector3(0.0, deg_to_rad(_yaw), 0.0)).z
				_focus = _cap_focus() + view_dir * _cap_offset(size)
				_pitch = aim_pitch_deg
		Phase.FOLLOW:
			var target := _cap_focus() + _heading * follow_lead
			if _phase_time < follow_in_time:
				_blend_to(target, follow_pitch_deg, _heading_yaw(), follow_size, follow_in_time)
			else:
				_focus = _focus.lerp(target, 1.0 - exp(-follow_speed * delta))
				_pitch = follow_pitch_deg
				_yaw = _heading_yaw()
				size = follow_size
		Phase.HOLD:
			var rest := _cap_focus() + _heading * follow_lead
			_focus = _focus.lerp(rest, 1.0 - exp(-follow_speed * delta))
			if _phase_time >= settled_hold_time:
				_set_phase(Phase.RETURN)
		Phase.RETURN:
			var e := 1.0 - exp(-return_speed * delta)
			_focus = _focus.lerp(yard_center, e)
			_pitch = lerpf(_pitch, pitch_deg, e)
			_yaw = rad_to_deg(lerp_angle(deg_to_rad(_yaw), deg_to_rad(yaw_deg), e))
			size = lerpf(size, _default_size, e)
			if absf(size - _default_size) < 0.01 and absf(_pitch - pitch_deg) < 0.05 and absf(angle_difference(deg_to_rad(_yaw), deg_to_rad(yaw_deg))) < 0.002:
				_focus = yard_center
				_pitch = pitch_deg
				_yaw = yaw_deg
				size = _default_size
				_set_phase(Phase.OVERHEAD)
		Phase.OVERHEAD:
			size = _default_size
	_place()


func _blend_to(target_focus: Vector3, target_pitch: float, target_yaw: float, target_size: float, time: float) -> void:
	var k := smoothstep(0.0, 1.0, clampf(_phase_time / maxf(time, 0.001), 0.0, 1.0))
	_focus = _from_focus.lerp(target_focus, k)
	_pitch = lerpf(_from_pitch, target_pitch, k)
	_yaw = rad_to_deg(lerp_angle(deg_to_rad(_from_yaw), deg_to_rad(target_yaw), k))
	size = lerpf(_from_size, target_size, k)


## [focus, size] for the aim view: fits the cap (low on screen) and the far end of the aim line (near the top).
func _aim_frame() -> Array:
	var reach := aim_view_max_reach
	var cap_pos := _cap.global_position
	var query := PhysicsRayQueryParameters3D.create(cap_pos, cap_pos + _heading * aim_view_max_reach)
	query.exclude = [_cap.get_rid()]
	var hit := _cap.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		reach = cap_pos.distance_to(hit["position"])
	var sin_p := sin(deg_to_rad(aim_pitch_deg))
	var span := aim_cap_screen_y - aim_far_screen_y
	var s := clampf((reach + aim_ahead_margin) * sin_p / maxf(span, 0.05), aim_min_size, aim_max_size)
	return [_cap_focus() + _heading * _cap_offset(s), s]


## Ground distance from the cap to the view centre for a given ortho size, so the cap sits at aim_cap_screen_y.
func _cap_offset(ortho_size: float) -> float:
	return (aim_cap_screen_y - 0.5) * ortho_size / sin(deg_to_rad(aim_pitch_deg))


## Yaw that makes the camera look along _heading (camera forward at yaw 0 is -Z).
func _heading_yaw() -> float:
	return rad_to_deg(atan2(-_heading.x, -_heading.z))


func _cap_focus() -> Vector3:
	var p := _cap.global_position
	p.y = yard_center.y
	return p


func _place() -> void:
	rotation_degrees = Vector3(-_pitch, _yaw, 0.0)
	global_position = _focus + global_basis.z * distance
