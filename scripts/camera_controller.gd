class_name CameraController
extends Camera3D
## Orthographic camera. Default framing shows the whole yard at a fixed angle.
## On a shot it swings in behind the cap (looking along the shot), holds briefly, then pulls out to the
## full-yard view so you can watch where the cap goes.

@export var cap_path: NodePath
@export var pitch_deg: float = 50.0
@export var yaw_deg: float = 0.0
@export var distance: float = 20.0
@export var yard_size: Vector2 = Vector2(14.0, 8.0)
@export var yard_center: Vector3 = Vector3.ZERO
@export var wall_height: float = 0.6
## Extra room around the yard in the default framing (1.0 = tight).
@export var frame_margin: float = 1.08

@export_group("Shot camera")
## Camera pitch while behind the cap (lower = more of a chase view).
@export var behind_pitch_deg: float = 28.0
## Ortho size while behind the cap (smaller = closer).
@export var behind_size: float = 3.2
## How far ahead of the cap (along the shot) the behind view looks.
@export var behind_lead: float = 0.8
## Seconds spent swinging in behind the cap.
@export var behind_in_time: float = 0.25
## Seconds held behind the cap before pulling out.
@export var behind_hold_time: float = 0.35
## How quickly the pull-out eases back to the full view (per second, exponential).
@export var pull_out_speed: float = 3.0

enum Phase { IDLE, BEHIND, PULL_OUT }

var phase: Phase = Phase.IDLE

var _cap: CapPhysics
var _phase_time: float = 0.0
var _default_size: float = 10.0
var _focus: Vector3
var _pitch: float
var _yaw: float
var _shot_dir: Vector3 = Vector3.FORWARD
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
	get_viewport().size_changed.connect(_update_default_size)
	_update_default_size()
	_focus = yard_center
	_pitch = pitch_deg
	_yaw = yaw_deg
	size = _default_size
	_place()


func _update_default_size() -> void:
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var pitch := deg_to_rad(pitch_deg)
	# Vertical screen extent of the yard seen at this pitch, plus wall height.
	var depth_extent := yard_size.y * sin(pitch) + wall_height * cos(pitch)
	_default_size = maxf(depth_extent, yard_size.x / aspect) * frame_margin


func _on_shot_started() -> void:
	_shot_dir = _cap.last_shot_direction
	_from_focus = _focus
	_from_pitch = _pitch
	_from_yaw = _yaw
	_from_size = size
	phase = Phase.BEHIND
	_phase_time = 0.0


func _process(delta: float) -> void:
	_phase_time += delta
	match phase:
		Phase.BEHIND:
			# Yaw so the camera looks along the shot direction (camera forward at yaw 0 is -Z).
			var behind_yaw := rad_to_deg(atan2(-_shot_dir.x, -_shot_dir.z))
			var target := _cap_focus() + _shot_dir * behind_lead
			var k := smoothstep(0.0, 1.0, clampf(_phase_time / maxf(behind_in_time, 0.001), 0.0, 1.0))
			_focus = _from_focus.lerp(target, k)
			_pitch = lerpf(_from_pitch, behind_pitch_deg, k)
			_yaw = rad_to_deg(lerp_angle(deg_to_rad(_from_yaw), deg_to_rad(behind_yaw), k))
			size = lerpf(_from_size, behind_size, k)
			if _phase_time >= behind_in_time + behind_hold_time:
				phase = Phase.PULL_OUT
				_phase_time = 0.0
		Phase.PULL_OUT, Phase.IDLE:
			var e := 1.0 - exp(-pull_out_speed * delta)
			_focus = _focus.lerp(yard_center, e)
			_pitch = lerpf(_pitch, pitch_deg, e)
			_yaw = rad_to_deg(lerp_angle(deg_to_rad(_yaw), deg_to_rad(yaw_deg), e))
			size = lerpf(size, _default_size, e)
			if phase == Phase.PULL_OUT and absf(size - _default_size) < 0.01 and absf(_pitch - pitch_deg) < 0.05:
				phase = Phase.IDLE
	_place()


func _cap_focus() -> Vector3:
	var p := _cap.global_position
	p.y = yard_center.y
	return p


func _place() -> void:
	rotation_degrees = Vector3(-_pitch, _yaw, 0.0)
	global_position = _focus + global_basis.z * distance
