class_name Hole
extends Node3D
## The hole: a real round opening in the floor collision with a shallow pit under it. Place the node on the floor.
## The yard leaves a square gap in its floor (cutout_half() each way); this node fills that gap with a ring of
## boxes whose inner faces form the round opening, plus the pit floor.

@export var config: HoleConfig

var _space_material: PhysicsMaterial


## Half-width of the square the yard must leave open in its floor slab.
func cutout_half() -> float:
	return config.radius + 0.05


func build(floor_material: PhysicsMaterial, floor_thickness: float, visuals: bool) -> void:
	var body := StaticBody3D.new()
	body.name = "HoleBody"
	body.physics_material_override = floor_material
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var r := config.radius
	var n := maxi(config.segments, 8)
	# Ring boxes reach from the opening out past the corners of the square gap.
	var width := cutout_half() * sqrt(2.0) - r + 0.1
	var tangential := 2.0 * (r + width) * tan(PI / float(n)) * 1.05
	for i in n:
		var a := TAU * float(i) / float(n)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, config.pit_depth, tangential)
		col.shape = shape
		col.transform = Transform3D(Basis(Vector3.UP, -a), dir * (r + width * 0.5) + Vector3(0.0, -config.pit_depth * 0.5, 0.0))
		body.add_child(col)
	var pit := CollisionShape3D.new()
	var pit_shape := BoxShape3D.new()
	var span := (r + width) * 2.0
	pit_shape.size = Vector3(span, floor_thickness, span)
	pit.shape = pit_shape
	pit.position = Vector3(0.0, -config.pit_depth - floor_thickness * 0.5, 0.0)
	body.add_child(pit)
	if visuals:
		_build_visuals()


## Horizontal distance from the hole's centre to a world point.
func flat_distance(world_point: Vector3) -> float:
	var d := world_point - global_position
	return Vector2(d.x, d.z).length()


## 1. The cap's whole footprint is inside the opening.
func footprint_inside(cap: CapPhysics) -> bool:
	return flat_distance(cap.global_position) + cap.radius <= config.radius + config.footprint_tolerance


## Any part of the cap is over the opening (used to count near misses on the lip).
func overlaps_opening(cap: CapPhysics) -> bool:
	return flat_distance(cap.global_position) < config.radius + cap.radius


## 2. The cap's centre is below the capture depth.
func below_capture_depth(cap: CapPhysics) -> bool:
	return cap.global_position.y - global_position.y < -config.capture_depth


## The cap is IN: whole footprint inside, below capture depth and slower than capture_speed.
func is_captured(cap: CapPhysics) -> bool:
	return footprint_inside(cap) and below_capture_depth(cap) and cap.linear_velocity.length() < config.capture_speed


func _build_visuals() -> void:
	var r := config.radius
	var dark := StandardMaterial3D.new()
	dark.albedo_color = config.pit_color
	dark.roughness = 1.0
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := MeshInstance3D.new()
	wall.name = "PitWall"
	var tube := CylinderMesh.new()
	tube.top_radius = r
	tube.bottom_radius = r
	tube.height = config.pit_depth
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = maxi(config.segments * 2, 32)
	wall.mesh = tube
	wall.position = Vector3(0.0, -config.pit_depth * 0.5, 0.0)
	wall.material_override = dark
	add_child(wall)
	var bottom := MeshInstance3D.new()
	bottom.name = "PitFloor"
	var disc := CylinderMesh.new()
	disc.top_radius = r
	disc.bottom_radius = r
	disc.height = 0.01
	disc.radial_segments = tube.radial_segments
	bottom.mesh = disc
	bottom.position = Vector3(0.0, -config.pit_depth - 0.005, 0.0)
	var bottom_mat := dark.duplicate() as StandardMaterial3D
	bottom_mat.albedo_color = config.pit_color.lightened(0.08)
	bottom.material_override = bottom_mat
	add_child(bottom)
	# Painted rim so the edge of the opening reads clearly from any camera height.
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	rim.mesh = annulus(r, r + config.rim_width, tube.radial_segments)
	rim.position = Vector3(0.0, 0.006, 0.0)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = config.rim_color
	rim_mat.roughness = 0.9
	rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rim.material_override = rim_mat
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim)


## Flat ring in the XZ plane, facing up.
static func annulus(inner: float, outer: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var i0 := Vector3(cos(a0), 0.0, sin(a0)) * inner
		var o0 := Vector3(cos(a0), 0.0, sin(a0)) * outer
		var i1 := Vector3(cos(a1), 0.0, sin(a1)) * inner
		var o1 := Vector3(cos(a1), 0.0, sin(a1)) * outer
		for v in [i0, i1, o1, i0, o1, o0]:
			st.add_vertex(v)
	return st.commit()
