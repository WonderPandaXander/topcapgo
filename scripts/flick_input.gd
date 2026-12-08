class_name FlickInput
extends Node3D
## Pool-style aim and pull-back flick.
## Camera moving: tap the cap (bird's-eye) to go behind it. Drag anywhere away from the cap to swing the aim
## round it; tap away to go back to bird's-eye. Press the cap and pull down the screen for power; while pulling,
## slide sideways to steer like pointing a gun (the camera turns with the aim). Release to shoot.
## Camera still: press the cap, pull back in any direction, release to shoot the opposite way.
## Touch points are projected onto the ground plane, so aim stays right on the angled camera.

signal aim_changed(active: bool, power: float, valid: bool)
signal flicked(impulse: float)

@export var tuning: FlickTuning
@export var camera_path: NodePath
@export var cap_path: NodePath
## Controls in this group block flicks that start on top of them (HUD buttons).
@export var ui_block_group: StringName = &"blocks_flick"
@export var arrow_color_low: Color = Color(1.0, 0.85, 0.2)
@export var arrow_color_high: Color = Color(1.0, 0.25, 0.15)

var aiming: bool = false
var aim_power: float = 0.0
var aim_valid: bool = false
var aim_direction: Vector3 = Vector3.ZERO

var _camera: Camera3D
var _cap: CapPhysics
var rotating: bool = false

var _touch_index: int = -1
var _rotate_index: int = -1
var _rotate_last_x: float = 0.0
var _rotate_moved: float = 0.0
var _aim_heading: Vector3 = Vector3.ZERO
var _pull_origin: Vector2 = Vector2.ZERO
var _steer_last_x: float = 0.0
var _arrow: MeshInstance3D
var _arrow_mesh: ImmediateMesh
var _arrow_mat: StandardMaterial3D
var _dots: MultiMeshInstance3D
var _guide_label: Label3D


func _ready() -> void:
	_camera = get_node(camera_path) as Camera3D
	_cap = get_node(cap_path) as CapPhysics
	_build_visuals()
	_hide_aim()


func _process(_delta: float) -> void:
	# Pool-style: in the aim view, always show the shot line (to the first wall) while not pulling.
	if aiming:
		return
	var cam := _camera as CameraController
	if cam != null and cam.phase == CameraController.Phase.AIM and _cap.is_settled():
		_draw_aim_line(cam.get_heading())
	elif _dots.multimesh.visible_instance_count > 0 or _arrow.visible:
		_hide_aim()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_on_press(touch.index, touch.position)
		elif touch.index == _touch_index:
			_release()
		elif touch.index == _rotate_index:
			_end_rotate()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_aim(drag.position)
		elif drag.index == _rotate_index:
			_rotate(drag.position)


func _on_press(index: int, screen_pos: Vector2) -> void:
	if aiming or rotating or not _cap.is_settled() or _is_over_ui(screen_pos):
		return
	var cap_screen := _camera.unproject_position(_cap.global_position)
	var on_cap := screen_pos.distance_to(cap_screen) <= tuning.hit_radius_px
	var cam := _camera as CameraController
	if cam != null and cam.motion_enabled:
		# Bird's-eye: tap the cap to go behind it.
		if cam.phase != CameraController.Phase.AIM:
			if on_cap and cam.phase == CameraController.Phase.OVERHEAD:
				cam.enter_aim_view()
			return
		if not cam.is_aim_view_ready():
			return
		if on_cap:
			# Pull back on the cap: power only, along the aim line.
			_aim_heading = cam.get_heading()
			_begin_pull(index, screen_pos)
		else:
			# Drag anywhere else to swing the aim round the cap; a plain tap goes back to bird's-eye.
			rotating = true
			_rotate_index = index
			_rotate_last_x = screen_pos.x
			_rotate_moved = 0.0
		return
	if on_cap:
		_aim_heading = Vector3.ZERO  # Camera still: free pull-back in any direction.
		_begin_pull(index, screen_pos)


func _begin_pull(index: int, screen_pos: Vector2) -> void:
	aiming = true
	_touch_index = index
	_pull_origin = screen_pos
	_steer_last_x = screen_pos.x
	_update_aim(screen_pos)


func _rotate(screen_pos: Vector2) -> void:
	var dx := screen_pos.x - _rotate_last_x
	_rotate_last_x = screen_pos.x
	_rotate_moved += absf(dx)
	(_camera as CameraController).rotate_heading(deg_to_rad(dx * tuning.aim_rotate_deg_per_px))


func _end_rotate() -> void:
	rotating = false
	_rotate_index = -1
	if _rotate_moved < tuning.tap_max_move_px:
		(_camera as CameraController).exit_aim_view()


func _update_aim(screen_pos: Vector2) -> void:
	if not aiming:
		return
	var cam := _camera as CameraController
	if _aim_heading != Vector3.ZERO and cam != null:
		# Aim view, like pointing a gun: slide sideways to steer (the camera turns with you),
		# pull straight down the screen for power. Both are measured in screen pixels, so the
		# camera turning or zooming never changes them.
		var dx := screen_pos.x - _steer_last_x
		_steer_last_x = screen_pos.x
		cam.rotate_heading(deg_to_rad(dx * tuning.pull_steer_deg_per_px))
		_aim_heading = cam.get_heading()
		aim_direction = _aim_heading
		var tp := tuning.power_from_pull_px(screen_pos.y - _pull_origin.y)
		aim_valid = tp >= 0.0
		aim_power = maxf(tp, 0.0)
		_draw_aim()
		aim_changed.emit(true, aim_power, aim_valid)
		return
	var cap_pos := _cap.global_position
	var ground: Variant = Plane(Vector3.UP, cap_pos.y).intersects_ray(
			_camera.project_ray_origin(screen_pos), _camera.project_ray_normal(screen_pos))
	if ground == null:
		return
	var pull: Vector3 = (ground as Vector3) - cap_pos
	pull.y = 0.0
	var pull_len := pull.length()
	if pull_len > 0.0001:
		aim_direction = -pull.normalized()
	var t := tuning.power_from_drag(pull_len)
	aim_valid = t >= 0.0
	aim_power = maxf(t, 0.0)
	_draw_aim()
	aim_changed.emit(true, aim_power, aim_valid)


func _release() -> void:
	var fire := aiming and aim_valid and _cap.is_settled()
	var impulse := tuning.impulse_from_power(aim_power)
	aiming = false
	_touch_index = -1
	_hide_aim()
	aim_changed.emit(false, 0.0, false)
	if fire and _cap.shoot(aim_direction * impulse):
		flicked.emit(impulse)


func cancel() -> void:
	aiming = false
	rotating = false
	_touch_index = -1
	_rotate_index = -1
	_hide_aim()
	aim_changed.emit(false, 0.0, false)


func _is_over_ui(screen_pos: Vector2) -> bool:
	for node in get_tree().get_nodes_in_group(ui_block_group):
		var c := node as Control
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(screen_pos):
			return true
	return false


## Straight-line slide distance estimate for the dotted guide: friction + linear damping at the physics rate.
static func predict_slide_distance(cap_type: CapType, impulse: float, floor_friction: float = 1.0) -> float:
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var mu := minf(cap_type.friction, floor_friction)
	var v := impulse / cap_type.mass
	var d := 0.0
	var guard := 0
	while v > 0.0 and guard < 100000:
		v = maxf(v - mu * g * dt, 0.0) * maxf(1.0 - cap_type.linear_damp * dt, 0.0)
		d += v * dt
		guard += 1
	return d


func _draw_aim() -> void:
	var cap_pos := _cap.global_position
	var y := cap_pos.y + _cap.height * 0.5 + 0.03
	var origin := Vector3(cap_pos.x, y, cap_pos.z)
	var color := arrow_color_low.lerp(arrow_color_high, aim_power) if aim_valid else Color(0.7, 0.7, 0.7, 0.6)
	_arrow_mat.albedo_color = color

	# Arrow: starts at the cap edge and grows with power, pointing where the shot goes.
	var dir := aim_direction
	var side := dir.cross(Vector3.UP).normalized() * tuning.arrow_width * 0.5
	var start := origin + dir * (_cap.radius + 0.08)
	var length := lerpf(tuning.arrow_min_length, tuning.arrow_max_length, aim_power)
	var head_len := tuning.arrow_width * 2.2
	var shaft_end := start + dir * maxf(length - head_len, 0.01)
	var tip := start + dir * length
	_arrow_mesh.clear_surfaces()
	_arrow_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [start - side, start + side, shaft_end + side, start - side, shaft_end + side, shaft_end - side,
			shaft_end - side * 2.4, shaft_end + side * 2.4, tip]:
		_arrow_mesh.surface_add_vertex(v)
	_arrow_mesh.surface_end()
	_arrow.visible = true

	if not aim_valid:
		_dots.multimesh.visible_instance_count = 0
		_guide_label.visible = false
		return

	# Dotted guide: predicted straight slide, cut at the first wall the ray hits.
	var impulse := tuning.impulse_from_power(aim_power)
	var reach := _reach_to_wall(dir, predict_slide_distance(_cap.cap_type, impulse) * tuning.preview_scale)
	var count := mini(int(reach / tuning.preview_dot_spacing), tuning.preview_max_dots)
	var mm := _dots.multimesh
	for i in count:
		var p := origin + dir * (_cap.radius + tuning.preview_dot_spacing * float(i + 1))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	mm.visible_instance_count = count
	_guide_label.visible = count > 0
	_guide_label.global_position = origin + dir * (_cap.radius + reach) + Vector3(0.0, 0.25, 0.0)


## Faint dotted shot line from the cap to the first wall (or aim_line_max_length), no power arrow.
func _draw_aim_line(dir: Vector3) -> void:
	_arrow.visible = false
	_guide_label.visible = false
	var cap_pos := _cap.global_position
	var origin := Vector3(cap_pos.x, cap_pos.y + _cap.height * 0.5 + 0.03, cap_pos.z)
	var reach := _reach_to_wall(dir, tuning.aim_line_max_length)
	var count := mini(int(reach / tuning.preview_dot_spacing), tuning.preview_max_dots)
	for i in count:
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, origin + dir * (_cap.radius + tuning.preview_dot_spacing * float(i + 1))))
	_dots.multimesh.visible_instance_count = count


func _reach_to_wall(dir: Vector3, max_reach: float) -> float:
	var cap_pos := _cap.global_position
	var query := PhysicsRayQueryParameters3D.create(cap_pos, cap_pos + dir * (max_reach + _cap.radius))
	query.exclude = [_cap.get_rid()]
	var hit := _cap.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return max_reach
	return maxf(cap_pos.distance_to(hit["position"]) - _cap.radius, 0.0)


func _hide_aim() -> void:
	if _arrow == null:
		return
	_arrow.visible = false
	_dots.multimesh.visible_instance_count = 0
	_guide_label.visible = false


func _build_visuals() -> void:
	_arrow_mat = StandardMaterial3D.new()
	_arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arrow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arrow_mat.no_depth_test = true
	_arrow_mat.render_priority = 10
	_arrow_mesh = ImmediateMesh.new()
	_arrow = MeshInstance3D.new()
	_arrow.name = "AimArrow"
	_arrow.mesh = _arrow_mesh
	_arrow.material_override = _arrow_mat
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrow.top_level = true
	add_child(_arrow)

	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_mat.no_depth_test = true
	dot_mat.render_priority = 9
	var dot := SphereMesh.new()
	dot.radius = 0.045
	dot.height = 0.09
	dot.radial_segments = 8
	dot.rings = 4
	dot.material = dot_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	mm.instance_count = tuning.preview_max_dots
	mm.visible_instance_count = 0
	_dots = MultiMeshInstance3D.new()
	_dots.name = "TrajectoryDots"
	_dots.multimesh = mm
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.top_level = true
	add_child(_dots)

	_guide_label = Label3D.new()
	_guide_label.name = "GuideLabel"
	_guide_label.text = "guide, not exact"
	_guide_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_guide_label.no_depth_test = true
	_guide_label.font_size = 40
	_guide_label.outline_size = 10
	_guide_label.pixel_size = 0.006
	_guide_label.modulate = Color(1.0, 1.0, 1.0, 0.8)
	_guide_label.top_level = true
	add_child(_guide_label)
