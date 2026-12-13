class_name FlickInput
extends Node3D
## Pool-style aiming and shooting. The cap aims like a cue ball: it always points where the camera looks
## (the camera's heading), shown by a short pointer just past the cap (the long guide is a future perk). Power comes from the side power meter:
## drag it down, let go to shoot. Camera control (orbit, tilt, zoom) lives in CameraController.

signal aim_changed(active: bool, power: float, valid: bool)
signal flicked(impulse: float)

@export var tuning: FlickTuning
@export var camera_path: NodePath
@export var cap_path: NodePath
@export var arrow_color_low: Color = Color(1.0, 0.85, 0.2)
@export var arrow_color_high: Color = Color(1.0, 0.25, 0.15)

## True while the power meter is held.
var aiming: bool = false
var aim_power: float = 0.0
var aim_valid: bool = false
var aim_direction: Vector3 = Vector3.FORWARD

var _camera: CameraController
var _cap: CapPhysics
var _arrow: MeshInstance3D
var _arrow_mesh: ImmediateMesh
var _arrow_mat: StandardMaterial3D
var _dots: MultiMeshInstance3D
var _guide_label: Label3D
var _clearance := CylinderShape3D.new()


func _ready() -> void:
	_camera = get_node(camera_path) as CameraController
	_cap = get_node(cap_path) as CapPhysics
	_build_visuals()
	_hide_aim()


func _process(_delta: float) -> void:
	if not _cap.is_settled():
		if aiming:
			cancel()
		_hide_aim()
		return
	aim_direction = _camera.get_heading()
	if aiming:
		_draw_aim()
	else:
		_draw_aim_line(aim_direction)


func select_player(player: CapPhysics) -> void:
	cancel()
	_cap = player


## Power meter pressed.
func begin_charge() -> void:
	if not _cap.is_settled():
		return
	aiming = true
	set_charge(0.0)


## Power meter dragged: t is 0..1 of the meter's travel.
func set_charge(t: float) -> void:
	if not aiming:
		return
	aim_power = clampf(t, 0.0, 1.0)
	aim_valid = aim_power >= tuning.meter_dead_zone
	aim_direction = _camera.get_heading()
	aim_changed.emit(true, aim_power, aim_valid)


## Power meter released: shoot along the camera heading if there's enough power.
func release_charge() -> void:
	if not aiming:
		return
	var fire := aim_valid and _cap.is_settled()
	var t := inverse_lerp(tuning.meter_dead_zone, 1.0, aim_power)
	var impulse := tuning.impulse_from_power(clampf(t, 0.0, 1.0))
	aiming = false
	_hide_aim()
	aim_changed.emit(false, 0.0, false)
	if fire and _cap.shoot(_camera.get_heading() * impulse):
		flicked.emit(impulse)


func cancel() -> void:
	aiming = false
	aim_power = 0.0
	aim_valid = false
	_hide_aim()
	aim_changed.emit(false, 0.0, false)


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
	var color := arrow_color_low.lerp(arrow_color_high, aim_power) if aim_valid else Color(0.7, 0.7, 0.7, 0.6)
	_draw_pointer(aim_direction, color)
	if not tuning.show_guide or not aim_valid:
		_dots.multimesh.visible_instance_count = 0
		_guide_label.visible = false
		return
	# Dotted guide (perk only): predicted straight slide, cut at the first collision along the cap's footprint.
	var dir := aim_direction
	var origin := _pointer_origin()
	var impulse := tuning.impulse_from_power(clampf(inverse_lerp(tuning.meter_dead_zone, 1.0, aim_power), 0.0, 1.0))
	var reach := _reach_to_wall(dir, predict_slide_distance(_cap.cap_type, impulse) * tuning.preview_scale)
	var count := mini(int(reach / tuning.preview_dot_spacing), tuning.preview_max_dots)
	var mm := _dots.multimesh
	for i in count:
		var p := origin + dir * (_cap.radius + tuning.preview_dot_spacing * float(i + 1))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	mm.visible_instance_count = count
	_guide_label.visible = count > 0
	_guide_label.global_position = origin + dir * (_cap.radius + reach) + Vector3(0.0, 0.25, 0.0)


## Before charging: just the short pointer (and the dotted line only with the guide perk).
func _draw_aim_line(dir: Vector3) -> void:
	_guide_label.visible = false
	_draw_pointer(dir, Color(1.0, 1.0, 1.0, 0.9))
	if not tuning.show_guide:
		_dots.multimesh.visible_instance_count = 0
		return
	var origin := _pointer_origin()
	var reach := _reach_to_wall(dir, tuning.aim_line_max_length)
	var count := mini(int(reach / tuning.preview_dot_spacing), tuning.preview_max_dots)
	for i in count:
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, origin + dir * (_cap.radius + tuning.preview_dot_spacing * float(i + 1))))
	_dots.multimesh.visible_instance_count = count


func _pointer_origin() -> Vector3:
	var cap_pos := _cap.global_position
	return Vector3(cap_pos.x, cap_pos.y + _cap.height * 0.5 + 0.03, cap_pos.z)


## A small arrowhead just past the cap's edge, pointing where the shot goes.
func _draw_pointer(dir: Vector3, color: Color) -> void:
	_arrow_mat.albedo_color = color
	var side := dir.cross(Vector3.UP).normalized() * tuning.pointer_length * 0.45
	var start := _pointer_origin() + dir * (_cap.radius + tuning.pointer_gap)
	var tip := start + dir * tuning.pointer_length
	_arrow_mesh.clear_surfaces()
	_arrow_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [start - side, start + side, tip]:
		_arrow_mesh.surface_add_vertex(v)
	_arrow_mesh.surface_end()
	_arrow.visible = true


func _reach_to_wall(dir: Vector3, max_reach: float) -> float:
	# Sweep a thin cross-section at mid-height so a grazing rim counts,
	# while the flat ground and surface patches never block the dots.
	_clearance.radius = _cap.radius
	_clearance.height = _cap.height * 0.25
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _clearance
	query.transform = Transform3D(Basis.IDENTITY, _cap.global_position)
	query.motion = dir * max_reach
	query.collision_mask = _cap.collision_mask
	query.exclude = [_cap.get_rid()]
	var fractions := _cap.get_world_3d().direct_space_state.cast_motion(query)
	return max_reach * fractions[0] if not fractions.is_empty() else max_reach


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
