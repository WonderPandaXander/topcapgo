class_name Hole
extends Node3D
## The hole: a real opening in the floor collision with a shallow pit under it. Place the node on the floor.
## Round by default; with `config.shape` set it is any convex shape (a trapezium), built the same way by walking
## round the centre and taking the opening's distance in each direction.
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


func _bevel_width() -> float:
	return config.lip_bevel_width if config.lip_bevel > 0.0 else 0.0


## Furthest reach of the opening at floor level (for a round hole, the pit radius plus the bevel).
func top_radius() -> float:
	if config.shape.is_empty():
		return config.radius + _bevel_width()
	var far := 0.0
	for q in config.shape:
		far = maxf(far, q.length())
	return far + _bevel_width()


## Distance from the centre to the pit wall in a local direction (an angle in the XZ plane).
func wall_distance(angle: float) -> float:
	if config.shape.is_empty():
		return config.radius
	var d := Vector2(cos(angle), sin(angle))
	var best := INF
	var n := config.shape.size()
	for i in n:
		var a := config.shape[i]
		var b := config.shape[(i + 1) % n]
		var e := b - a
		var denom := d.x * e.y - d.y * e.x
		if absf(denom) < 1e-9:
			continue
		var t := (a.x * e.y - a.y * e.x) / denom
		var u := (a.x * d.y - a.y * d.x) / denom
		if t > 0.0 and u >= -1e-6 and u <= 1.0 + 1e-6:
			best = minf(best, t)
	return best if best < INF else config.radius


## Angles to walk round the opening: evenly spaced, plus every corner of a shaped hole so corners stay sharp.
func _walk_angles() -> PackedFloat32Array:
	var n := maxi(config.segments, 8)
	var angles: Array[float] = []
	for i in n:
		angles.append(TAU * float(i) / float(n))
	for q in config.shape:
		angles.append(fposmod(atan2(q.y, q.x), TAU))
	angles.sort()
	var out := PackedFloat32Array()
	for a in angles:
		if out.is_empty() or a - out[out.size() - 1] > 1e-4:
			out.append(a)
	return out


## Signed distance (local XZ) from a point to the opening's edge: positive inside.
func _inside_distance(p: Vector2) -> float:
	# Signed distance to the opening's edge, positive inside. Works for any star-shaped outline (an eroded crack
	# has dents), not only convex ones.
	if config.shape.is_empty():
		return config.radius - p.length()
	var n := config.shape.size()
	var best := INF
	var inside := false
	for i in n:
		var a := config.shape[i]
		var b := config.shape[(i + 1) % n]
		var e := b - a
		var t := clampf((p - a).dot(e) / maxf(e.length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, p.distance_to(a + e * t))
		if (a.y > p.y) != (b.y > p.y) and p.x < a.x + (p.y - a.y) / (b.y - a.y) * e.x:
			inside = not inside
	return best if inside else -best


func _local_xz(world_point: Vector3) -> Vector2:
	var l := to_local(world_point)
	return Vector2(l.x, l.z)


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
	body.position.y = -config.seam_drop
	add_child(body)
	var c := config.lip_bevel
	var d := config.pit_depth
	var half := cutout_half()
	var walk := _walk_angles()
	var n := walk.size()
	var bevel := _bevel_width()
	var shaped := not config.shape.is_empty() and config.convex_wedges
	# Round holes: one triangle mesh for the whole gap: floor-level ring out to the square, bevel and pit wall.
	var faces := PackedVector3Array()
	for i in n:
		var a0 := walk[i]
		var a1 := walk[(i + 1) % n] + (TAU if i == n - 1 else 0.0)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var r0 := wall_distance(a0)
		var r1 := wall_distance(a1)
		var q0 := d0 * half / maxf(absf(d0.x), absf(d0.z))
		var q1 := d1 * half / maxf(absf(d1.x), absf(d1.z))
		var t0 := d0 * (r0 + bevel)
		var t1 := d1 * (r1 + bevel)
		var b0 := d0 * r0 + Vector3(0.0, -c, 0.0)
		var b1 := d1 * r1 + Vector3(0.0, -c, 0.0)
		var w0 := d0 * r0 + Vector3(0.0, -d, 0.0)
		var w1 := d1 * r1 + Vector3(0.0, -d, 0.0)
		var corners := PackedVector3Array()
		for k in 4:
			var ca := PI * 0.25 + PI * 0.5 * float(k)
			if ca > a0 + 1e-6 and ca < a1 - 1e-6:
				corners.append(Vector3(cos(ca), 0.0, sin(ca)) * half * sqrt(2.0))
		if shaped:
			# Shaped holes: one convex wedge per segment (floor ring, bevel and pit wall together). A triangle mesh
			# caught sliding caps on its inner edges where the straight sides meet the bevel.
			var pts := PackedVector3Array([t0, t1, q0, q1, b0, b1, w0, w1])
			var low := Vector3(0.0, -d - 0.05, 0.0)
			for v in [q0, q1, w0, w1]:
				pts.append(Vector3(v.x, 0.0, v.z) + low)
			for v in corners:
				pts.append(v)
				pts.append(v + low)
			var wedge := ConvexPolygonShape3D.new()
			wedge.points = pts
			wedge.margin = 0.001
			var wc := CollisionShape3D.new()
			wc.shape = wedge
			body.add_child(wc)
			continue
		_quad(faces, t0, t1, q1, q0)
		for corner in corners:
			faces.append_array([q0, q1, corner])
		if c > 0.0:
			_quad(faces, b0, b1, t1, t0)
		_quad(faces, w0, w1, b1, b0)
	if not faces.is_empty():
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
	if config.shape.is_empty():
		return flat_distance(cap.global_position) + cap.radius <= config.radius + config.footprint_tolerance
	return _inside_distance(_local_xz(cap.global_position)) >= cap.radius - config.footprint_tolerance


## Any part of the cap is over the opening (used to count near misses on the lip).
func overlaps_opening(cap: CapPhysics) -> bool:
	if config.shape.is_empty():
		return flat_distance(cap.global_position) < top_radius() + cap.radius
	return _inside_distance(_local_xz(cap.global_position)) > -(_bevel_width() + cap.radius)


## 2. The cap's centre is below the capture depth.
func below_capture_depth(cap: CapPhysics) -> bool:
	return cap.global_position.y - global_position.y < -config.capture_depth


## The cap is IN: whole footprint inside, below capture depth and slower than capture_speed.
func is_captured(cap: CapPhysics) -> bool:
	return footprint_inside(cap) and below_capture_depth(cap) and cap.linear_velocity.length() < config.capture_speed


func _build_visuals() -> void:
	if not config.shape.is_empty():
		_build_shaped_visuals()
		return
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


## Pit wall, pit floor and painted rim for a shaped hole, walked round the centre like the collision.
func _build_shaped_visuals() -> void:
	var walk := _walk_angles()
	var n := walk.size()
	var bevel := _bevel_width()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = config.pit_color
	dark.roughness = 1.0
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_floor := -config.pit_depth
	var y_bevel := -config.lip_bevel
	for i in n:
		var a0 := walk[i]
		var a1 := walk[(i + 1) % n] + (TAU if i == n - 1 else 0.0)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var r0 := wall_distance(a0)
		var r1 := wall_distance(a1)
		for v in [d0 * r0 + Vector3(0, y_bevel, 0), d1 * r1 + Vector3(0, y_bevel, 0), d1 * r1 + Vector3(0, y_floor, 0),
				d0 * r0 + Vector3(0, y_bevel, 0), d1 * r1 + Vector3(0, y_floor, 0), d0 * r0 + Vector3(0, y_floor, 0)]:
			wall.add_vertex(v)
		floor_st.set_normal(Vector3.UP)
		for v in [Vector3(0, y_floor + 0.002, 0), d0 * r0 + Vector3(0, y_floor + 0.002, 0), d1 * r1 + Vector3(0, y_floor + 0.002, 0)]:
			floor_st.add_vertex(v)
		rim.set_normal(Vector3.UP)
		var in0 := d0 * r0 + Vector3(0, y_bevel + 0.004, 0)
		var in1 := d1 * r1 + Vector3(0, y_bevel + 0.004, 0)
		var top0 := d0 * (r0 + bevel) + Vector3(0, 0.004, 0)
		var top1 := d1 * (r1 + bevel) + Vector3(0, 0.004, 0)
		var out0 := d0 * (r0 + bevel + config.rim_width) + Vector3(0, 0.004, 0)
		var out1 := d1 * (r1 + bevel + config.rim_width) + Vector3(0, 0.004, 0)
		for v in [in0, top1, in1, in0, top0, top1, top0, out1, top1, top0, out0, out1]:
			rim.add_vertex(v)
	var parts := [["PitWall", wall, dark], ["PitFloor", floor_st, null], ["Rim", rim, null]]
	for part in parts:
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		var st: SurfaceTool = part[1]
		if part[0] == "PitWall":
			st.generate_normals()
		mi.mesh = st.commit()
		var mat: StandardMaterial3D = part[2]
		if mat == null:
			mat = StandardMaterial3D.new()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 0.9
			mat.albedo_color = config.pit_color.lightened(0.08) if part[0] == "PitFloor" else config.rim_color
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Ground drawn over the square gap round the opening (floor level, facing up), for courses.
func surround_mesh(half: float) -> ArrayMesh:
	var walk := _walk_angles()
	var n := walk.size()
	var bevel := _bevel_width()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in n:
		var a0 := walk[i]
		var a1 := walk[(i + 1) % n] + (TAU if i == n - 1 else 0.0)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var t0 := d0 * (wall_distance(a0) + bevel)
		var t1 := d1 * (wall_distance(a1) + bevel)
		var q0 := d0 * half / maxf(absf(d0.x), absf(d0.z))
		var q1 := d1 * half / maxf(absf(d1.x), absf(d1.z))
		# Clockwise seen from above, so the faces point up.
		for v in [t0, q1, t1, t0, q0, q1]:
			st.add_vertex(v)
		for k in 4:
			var ca := PI * 0.25 + PI * 0.5 * float(k)
			if ca > a0 + 1e-6 and ca < a1 - 1e-6:
				for v in [q0, Vector3(cos(ca), 0.0, sin(ca)) * half * sqrt(2.0), q1]:
					st.add_vertex(v)
	return st.commit()
