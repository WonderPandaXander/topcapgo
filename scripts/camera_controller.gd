class_name CameraController
extends Camera3D
## Fixed-angle orthographic camera. Frames the whole yard; follows the cap with a slight zoom during a shot.

@export var cap_path: NodePath
@export var pitch_deg: float = 50.0
@export var yaw_deg: float = 0.0
@export var distance: float = 20.0
@export var yard_size: Vector2 = Vector2(14.0, 8.0)
@export var yard_center: Vector3 = Vector3.ZERO
@export var wall_height: float = 0.6
## Extra room around the yard in the default framing (1.0 = tight).
@export var frame_margin: float = 1.08
## Ortho size multiplier while following a shot (< 1 zooms in).
@export var follow_zoom: float = 0.8
## How quickly the camera eases toward its target (per second, exponential).
@export var follow_speed: float = 4.0
## Wait this long after the cap settles before easing back to the full yard.
@export var return_delay: float = 0.5

var _cap: CapPhysics
var _following: bool = false
var _return_timer: float = 0.0
var _focus: Vector3
var _default_size: float = 10.0


func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	rotation_degrees = Vector3(-pitch_deg, yaw_deg, 0.0)
	far = distance * 3.0
	_cap = get_node_or_null(cap_path) as CapPhysics
	if _cap != null:
		_cap.shot_started.connect(_on_shot_started)
		_cap.shot_settled.connect(_on_shot_settled)
	get_viewport().size_changed.connect(_update_default_size)
	_update_default_size()
	_focus = yard_center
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
	_following = true


func _on_shot_settled(_distance: float, _peak: float, _duration: float) -> void:
	_return_timer = return_delay


func _process(delta: float) -> void:
	var target_focus := yard_center
	var target_size := _default_size
	if _following and _cap != null:
		if _return_timer > 0.0:
			_return_timer -= delta
			if _return_timer <= 0.0:
				_following = false
		target_focus = _cap.global_position
		target_focus.y = yard_center.y
		target_size = _default_size * follow_zoom
	var k := 1.0 - exp(-follow_speed * delta)
	_focus = _focus.lerp(target_focus, k)
	size = lerpf(size, target_size, k)
	_place()


func _place() -> void:
	global_position = _focus + global_basis.z * distance
