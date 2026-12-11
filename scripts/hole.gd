class_name Hole
extends Node3D
## The hole: a real round opening in the floor collision with a shallow pit under it. Place the node on the floor.
## The yard leaves a square gap in its floor (cutout_half() each way); this node fills that gap with a ring of
## boxes whose inner faces form the round opening, plus the pit floor.

@export var config: HoleConfig
## Courses build their floor on a grid and need the gap round the hole to fit it. 0 = the default size.
@export var cutout_half_override: float = 0.0

var _space_material: PhysicsMaterial


## Half-width of the square the yard must leave open in its floor slab.
func cutout_half() -> float:
	if cutout_half_override > 0.0:
		return cutout_half_override
	return top_radius() + 0.08


## Radius of the opening at floor level (the pit radius plus the bevel).
func top_radius() -> float:
	return config.radius + (config.lip_bevel_width if config.lip_bevel > 0.0 else 0.0)


## Fills the square gap with one convex piece per segment, so no collision face is buried under the floor
## (a buried face catches a sliding cap). In cross-section each piece runs: floor level from the square's edge in to
## the top of the bevel, down the 45-degree bevel, down the pit wall, along the pit floor and back up the square's edge.
func build(floor_material: PhysicsMaterial, floor_thickness: float, visuals: bool) -> void:
	var mat := PhysicsMaterial.new()
	mat.friction = floor_material.friction
	mat.bounce = config.wall_bounce
	mat.absorbent = true
	var body := StaticBody3D.new()
	body.name = "HoleBody"
	body.physics_material_override = mat
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var r := config.radius
	var c := config.lip_bevel
	var d := config.pit_depth
	var half := cutout_half()
	var n := maxi(config.segments, 8)
	# One triangle mesh for the whole gap: floor-level ring out to the square, bevel and pit wall.
	var faces := PackedVector3Array()
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var q0 := d0 * half / maxf(absf(d0.x), absf(d0.z))
		var q1 := d1 * half / maxf(absf(d1.x), absf(d1.z))
		var t0 := d0 * top_radius()
		var t1 := d1 * top_radius()
		var b0 := d0 * r + Vector3(0.0, -c, 0.0)
		var b1 := d1 * r + Vector3(0.0, -c, 0.0)
		var w0 := d0 * r + Vector3(0.0, -d, 0.0)
		var w1 := d1 * r + Vector3(0.0, -d, 0.0)
		_quad(faces, t0, t1, q1, q0)
		for k in 4:
			var ca := PI * 0.25 + PI * 0.5 * float(k)
			if ca > a0 + 1e-6 and ca < a1 - 1e-6:
				var corner := Vector3(cos(ca), 0.0, sin(ca)) * half * sqrt(2.0)
				faces.append_array([q0, q1, corner])
		if c > 0.0:
			_quad(faces, b0, b1, t1, t0)
		_quad(faces, w0, w1, b1, b0)
	var trimesh := ConcavePolygonShape3D.new()
	trimesh.set_faces(faces)
	trimesh.backface_collision = true
	var col := CollisionShape3D.new()
	col.shape = trimesh
	body.add_child(col)
	var pit := CollisionShape3D.new()
	var pit_shape := BoxShape3D.new()
	pit_shape.size = Vector3(half * 2.0, floor_thickness, half * 2.0)
	pit.shape = pit_shape
	pit.position = Vector3(0.0, -d - floor_thickness * 0.5, 0.0)
	body.add_child(pit)
	if visuals:
		_build_visuals()


static func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, a, c, d])


## Horizontal distance from the hole's centre to a world point.
func flat_distance(world_point: Vector3) -> float:
	var d := world_point - global_position
	return Vector2(d.x, d.z).length()


## 1. The cap's whole footprint is inside the opening.
func footprint_inside(cap: CapPhysics) -> bool:
	return flat_distance(cap.global_position) + cap.radius <= config.radius + config.footprint_tolerance


## Any part of the cap is over the opening (used to count near misses on the lip).
func overlaps_opening(cap: CapPhysics) -> bool:
	return flat_distance(cap.global_position) < top_radius() + cap.radius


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
	# Painted rim (the bevel plus a thin band round it) so the edge reads clearly from any camera height.
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	rim.mesh = annulus(r, top_radius() + config.rim_width, tube.radial_segments, -config.lip_bevel, top_radius())
	rim.position = Vector3(0.0, 0.004, 0.0)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = config.rim_color
	rim_mat.roughness = 0.9
	rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rim.material_override = rim_mat
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim)


## Ring in the XZ plane, facing up. The inner edge sits at inner_y and rises to 0 at slope_to (a bevel), then flat.
static func annulus(inner: float, outer: float, segments: int, inner_y: float = 0.0, slope_to: float = -1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var rings: Array[Vector2] = [Vector2(inner, inner_y)]  # (radius, height)
		if slope_to > inner:
			rings.append(Vector2(slope_to, 0.0))
		rings.append(Vector2(outer, 0.0))
		for k in rings.size() - 1:
			var p0 := d0 * rings[k].x + Vector3(0.0, rings[k].y, 0.0)
			var p1 := d1 * rings[k].x + Vector3(0.0, rings[k].y, 0.0)
			var q0 := d0 * rings[k + 1].x + Vector3(0.0, rings[k + 1].y, 0.0)
			var q1 := d1 * rings[k + 1].x + Vector3(0.0, rings[k + 1].y, 0.0)
			for v in [p0, p1, q1, p0, q1, q0]:
				st.add_vertex(v)
	return st.commit()
