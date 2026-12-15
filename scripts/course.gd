class_name Course
extends Yard
## A journey course: a long route of flat ground pieces (CoursePiece) laid edge to edge, from a tee to one far-off
## hole. Everything not covered by an in-bounds piece is out of bounds (the verge round it, gutters).
## Child nodes, all placed in course-local coordinates with the course at the origin:
##   CoursePiece (ground), Hole, StartZone (tee spots), Block (walls, posts, props that collide), SurfaceZone
##   (patches such as sand), Hazard (the drain), Prop (scenery only), and a "Route" node whose Marker3D children
##   mark the way to the hole in order (used for the camera, the distance readout and the test bot).
## The floor's collision is the M2 scheme: four thick box slabs round a square gap that the Hole fills. A triangle
## grid floor was tried and dropped: caps bob a few millimetres on triangles and catch on their inner edges
## (tests/course_harness.tscn, check C5), and two floor bodies side by side catch caps at the seam. The grid is
## only drawn. Slippery ground (a piece's `friction`) works by lowering the friction of caps on it each tick. The course is flat: the tilt-locked cap can't
## climb slopes reliably (see docs/PLAYTEST_LOG.md, slope probe).
## A `raised` course stands on blocks above the ground: there is floor only under the in-bounds pieces (box shapes
## in one body), so a cap that goes over the edge really drops. Also: Mover (doors, pop-up posts, hammers that move
## all the time), Rock (hide behind it, or hop over it at speed), and more than one route ("Route", "RouteShort"...).

signal checkpoint_reached(cap: CapPhysics)

@export var shared_tee := false
var paths: RefCounted

@export var course_name: String = "Course"
@export var par: int = 15
## Penalty shots for sending your own cap off the course on your own shot (creator, 2026-12-11).
@export var out_of_bounds_penalty: int = 1
## Grid size of the floor. The hole's square gap is a whole number of cells.
@export var cell: float = 0.5
@export var hole_cutout_half: float = 1.0
## Ground that isn't part of the course.
@export var verge: SurfaceType = preload("res://config/surfaces/verge.tres")
@export var backdrop_color: Color = Color(0.22, 0.27, 0.17)
## Damping zone priorities: verge 0, pieces 1, patches 2, hazards 3. Only the top one under a cap counts.
@export var piece_priority: int = 1
@export var patch_priority: int = 2
## How far placement after out of bounds searches from where the cap left.
@export var placement_search_radius: float = 6.0

@export_group("Raised")
## Stand the course on blocks: off the edge is a drop to the ground below.
@export var raised: bool = false
@export var drop_height: float = 4.0
@export var block_side_color: Color = Color(0.45, 0.2, 0.17)
## Ground the course stands on (caps that fall land here and wait to be placed back).
@export var ground_below: SurfaceType = preload("res://config/surfaces/dirt.tres")

@export_group("Flag")
@export var flag_height: float = 3.2
@export var flag_color: Color = Color(1.0, 0.25, 0.18)

var pieces: Array[CoursePiece] = []
var hazards: Array[Hazard] = []
var movers: Array[Mover] = []
var rocks: Array[Rock] = []
## The main route (the first one). `routes` holds every way to the hole, each ending at it.
var route: Array[Vector3] = []
var routes: Array = []  # Array of Array[Vector3]
var checkpoints: Array[Checkpoint] = []
var _reached: Dictionary = {}  # cap instance id -> world spot of the last checkpoint it reached
var _routes_left: Array = []  # Array of Array[float]
var bounds: Rect2
var _route_left: Array = []
var _places: Dictionary = {}  # CoursePiece -> place name
var _last_in: Dictionary = {}  # cap instance id -> last world position inside the course
static var _offsets: Array[Vector2] = []
static var _offsets_key: String = ""


func _build() -> void:
	floor_material = PhysicsMaterial.new()
	floor_material.friction = floor_friction
	floor_material.bounce = floor_bounce
	wall_material = PhysicsMaterial.new()
	wall_material.friction = wall_friction
	wall_material.bounce = wall_bounce
	var place := ""
	for child in get_children():
		if child is Hole:
			hole = child
		elif child is StartZone:
			starts.append(child)
		elif child is SurfaceZone:
			zones.append(child)
		elif child is Block:
			blocks.append(child)
		elif child is CoursePiece:
			pieces.append(child)
			if not child.place_name.is_empty():
				place = child.place_name
			_places[child] = place
		elif child is Hazard:
			hazards.append(child)
		elif child is Mover:
			movers.append(child)
		elif child is Checkpoint:
			checkpoints.append(child)
		elif child is Rock:
			rocks.append(child)
	starts.sort_custom(func(a: StartZone, b: StartZone) -> bool: return a.number < b.number)
	bounds = pieces[0].rect()
	for p in pieces:
		bounds = bounds.merge(p.rect())
	bounds = bounds.grow(apron_width)
	size = bounds.size
	if hole != null:
		hole.cutout_half_override = hole_cutout_half
	_build_floor_grid()
	if hole != null:
		hole.build(floor_material, floor_thickness, build_visuals)
	var look: StandardMaterial3D = null
	if build_visuals:
		look = ProceduralTextures.surface_material(surface, texture_tile)
		look.albedo_color = wall_color
	for b in blocks:
		b.build(wall_material, look)
	for rock in rocks:
		rock.build(wall_material, build_visuals)
	_build_zones()
	for h in hazards:
		h.build(build_visuals, patch_priority + 1)
	_build_route()
	if shared_tee:
		paths = preload("res://scripts/market_paths.gd").new(self)
	if build_visuals:
		for s in starts:
			s.build_visual()
		for c in checkpoints:
			c.build_visual()
		_build_backdrop()
		if raised:
			_build_block_sides()
		if hole != null:
			_build_hole_surround()
			_build_flag()
		if shared_tee:
			var market := preload("res://scripts/market_art.gd").new()
			add_child(market)
			market.build(self)


## The in-bounds piece under a course-local XZ point, else an out-of-bounds piece (a gutter), else null.
func piece_at(p: Vector2) -> CoursePiece:
	var outside: CoursePiece = null
	for piece in pieces:
		if piece.has_point(p):
			if not piece.out_of_bounds:
				return piece
			if outside == null:
				outside = piece
	return outside


func _in_bounds(p: Vector2, grow: float = 0.0) -> bool:
	for piece in pieces:
		if not piece.out_of_bounds and piece.has_point(p, grow):
			return true
	return false


## True if a local point is on the course. With pad > 0, a square of half-size pad round it must be on the course
## (pieces join edge to edge, so checking its corners and edge middles is enough).
func contains_local(p: Vector3, pad: float = 0.0) -> bool:
	var q := Vector2(p.x, p.z)
	if pad <= 0.0:
		return _in_bounds(q, -pad)
	for o in [Vector2.ZERO, Vector2(pad, 0), Vector2(-pad, 0), Vector2(0, pad), Vector2(0, -pad),
			Vector2(pad, pad), Vector2(pad, -pad), Vector2(-pad, pad), Vector2(-pad, -pad)]:
		if not _in_bounds(q + o):
			return false
	return true


func floor_extent() -> Vector2:
	return bounds.size * 0.5


func surface_at(world_point: Vector3) -> SurfaceType:
	for h in hazards:
		if h.covers(world_point):
			return h.surface
	for i in range(zones.size() - 1, -1, -1):
		if zones[i].covers(world_point):
			return zones[i].surface
	var local := to_local(world_point)
	var piece := piece_at(Vector2(local.x, local.z))
	return piece.surface if piece != null else verge


## The place a world point is in ("The alley"), or "" off the course.
func place_at(world_point: Vector3) -> String:
	var local := to_local(world_point)
	var piece := piece_at(Vector2(local.x, local.z))
	if piece == null or piece.out_of_bounds:
		return ""
	return _places.get(piece, "")


## The hazard a cap is sitting in, or null.
func hazard_at(world_point: Vector3) -> Hazard:
	for h in hazards:
		if h.covers(world_point):
			return h
	return null


func _physics_process(_delta: float) -> void:
	for node in get_tree().get_nodes_in_group(&"caps"):
		var cap := node as CapPhysics
		var local := to_local(cap.global_position)
		var piece := piece_at(Vector2(local.x, local.z))
		cap.set_ground_friction(piece.friction if piece != null else floor_friction)


## Remember where each moving cap last was on the course, so out-of-bounds placement uses where it left.
## Call every physics tick while caps move.
func track(cap: CapPhysics) -> void:
	if not is_out(cap):
		_last_in[cap.get_instance_id()] = cap.global_position
		for c in checkpoints:
			if c.covers(cap.global_position) and _reached.get(cap.get_instance_id()) != c.global_position:
				_reached[cap.get_instance_id()] = c.global_position
				checkpoint_reached.emit(cap)


## Remember a spot as the cap's checkpoint (its tee at the start, the hole side when it leaves the hole).
func set_checkpoint(cap: CapPhysics, world_spot: Vector3) -> void:
	_reached[cap.get_instance_id()] = Vector3(world_spot.x, 0.0, world_spot.z)


## Puts a cap that fell off back at the last checkpoint it reached (or the nearest free spot to it). Returns false
## if it hadn't reached one (the caller then uses the tee).
func return_to_checkpoint(cap: CapPhysics) -> bool:
	if not _reached.has(cap.get_instance_id()):
		return false
	var spot: Vector3 = _reached[cap.get_instance_id()]
	cap.reset_to(nearest_legal_edge_point(spot, cap.radius, cap.height, [cap.get_rid()]))
	_last_in[cap.get_instance_id()] = cap.global_position
	return true


func forget(cap: CapPhysics) -> void:
	_last_in.erase(cap.get_instance_id())
	_reached.erase(cap.get_instance_id())


func place_back_if_out(cap: CapPhysics) -> bool:
	if not is_out(cap):
		return false
	var target: Vector3 = _last_in.get(cap.get_instance_id(), cap.global_position)
	cap.reset_to(nearest_legal_edge_point(target, cap.radius, cap.height, [cap.get_rid()]))
	return true


## The nearest spot to where the cap left (inset by the cap radius plus padding) where a cap fits: on the course,
## not in a hazard, clear of the hole, blocks and other caps.
func nearest_legal_edge_point(world_point: Vector3, radius: float, height: float, exclude: Array[RID] = []) -> Vector3:
	var p := to_local(world_point)
	var target := Vector2(p.x, p.z)
	var inset := radius + edge_padding
	var shape := CylinderShape3D.new()
	shape.radius = inset
	shape.height = height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = edge_query_mask
	query.exclude = exclude
	var space := get_world_3d().direct_space_state
	for o in _search_offsets():
		var c := target + o
		var local := Vector3(c.x, 0.0, c.y)
		if not contains_local(local, inset):
			continue
		var world := to_global(local)
		if hole != null and hole.flat_distance(world) < hole.top_radius() + inset:
			continue
		var wet := false
		for h in hazards:
			var hl := h.to_local(world)
			if absf(hl.x) <= h.size.x * 0.5 + radius and absf(hl.z) <= h.size.y * 0.5 + radius:
				wet = true
				break
		for m in movers:
			if m.sweeps(world, radius + edge_padding):
				wet = true
				break
		if wet:
			continue
		query.transform = Transform3D(Basis.IDENTITY, world + Vector3(0.0, height * 0.5 + 0.02, 0.0))
		if space.intersect_shape(query, 1).is_empty():
			return world
	push_warning("No free spot found near %s; leaving the cap where it left." % target)
	return to_global(Vector3(target.x, 0.0, target.y))


func _search_offsets() -> Array[Vector2]:
	var key := "%.3f|%.3f" % [edge_search_step, placement_search_radius]
	if _offsets_key != key:
		_offsets_key = key
		_offsets.clear()
		var n := int(placement_search_radius / edge_search_step)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var o := Vector2(i, j) * edge_search_step
				if o.length() <= placement_search_radius:
					_offsets.append(o)
		_offsets.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
	return _offsets


## Distance left to the hole along the nearest route from a world point.
func distance_to_hole(world_point: Vector3) -> float:
	return _project_on_route(world_point).y


## A point on the nearest route `ahead` units further on from where a world point is (for the camera's first look).
func look_target(world_point: Vector3, ahead: float = 6.0) -> Vector3:
	var hit := _project_on_route(world_point)
	var path: Array = routes[int(hit.z)]
	var left: Array = _routes_left[int(hit.z)]
	var want := maxf(hit.y - ahead, 0.0)
	for i in path.size() - 1:
		if left[i + 1] <= want:
			var seg: Vector3 = path[i + 1] - path[i]
			var t := clampf((left[i] - want) / maxf(seg.length(), 0.001), 0.0, 1.0)
			return path[i] + seg * t
	return path.back()


## Returns (distance from the route, distance left to the hole along it, which route) for the nearest route segment.
func _project_on_route(world_point: Vector3) -> Vector3:
	var p := Vector2(world_point.x, world_point.z)
	var best := Vector3(INF, 0.0, 0.0)
	for k in routes.size():
		var path: Array = routes[k]
		var left: Array = _routes_left[k]
		for i in path.size() - 1:
			var a := Vector2(path[i].x, path[i].z)
			var b := Vector2(path[i + 1].x, path[i + 1].z)
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var q := a + ab * t
			var d := p.distance_to(q)
			if d < best.x - 0.01 or (d <= best.x + 0.01 and q.distance_to(b) + left[i + 1] <= best.y):
				best = Vector3(d, q.distance_to(b) + left[i + 1], k)
	return best


func _build_route() -> void:
	routes.clear()
	_routes_left.clear()
	var names: Array[String] = []
	for child in get_children():
		if child.name.begins_with("Route"):
			names.append(child.name)
	names.sort()
	if names.has("RouteShort"):
		names.erase("RouteShort")
		names.push_front("RouteShort")
	names.erase("Route")
	names.push_front("Route")
	for n in names:
		var path: Array[Vector3] = []
		var node := get_node_or_null(n)
		if node != null:
			for m in node.get_children():
				if m is Node3D:
					path.append(to_global((m as Node3D).position))
		if hole != null:
			path.append(hole.global_position)
		if path.size() < 2 and not routes.is_empty():
			continue
		var left_list: Array[float] = []
		left_list.resize(path.size())
		var left := 0.0
		for i in range(path.size() - 1, -1, -1):
			if i < path.size() - 1:
				left += Vector2(path[i].x, path[i].z).distance_to(Vector2(path[i + 1].x, path[i + 1].z))
			left_list[i] = left
		routes.append(path)
		_routes_left.append(left_list)
	route = routes[0]
	_route_left = _routes_left[0]


## Length of a route (0 = the main one).
func route_length(which: int = 0) -> float:
	var left: Array = _routes_left[which] if which < _routes_left.size() else []
	return left[0] if not left.is_empty() else 0.0


func _build_zones() -> void:
	# The verge under everything, then each piece's own surface on top, then patches. Only the top one counts.
	var verge_zone := _make_zone("Verge", verge, bounds.size, Vector3(bounds.get_center().x, 0.0, bounds.get_center().y), 0)
	verge_zone.draw_patch = false
	verge_zone.build(false)
	for piece in pieces:
		var z := _make_zone(piece.name + "Ground", piece.surface, piece.size, piece.position, piece_priority)
		z.draw_patch = false
		z.build(false)
	for z in zones:
		z.replace_lower = true
		z.priority = patch_priority
		z.build(build_visuals)


func _make_zone(zone_name: String, kind: SurfaceType, zone_size: Vector2, at: Vector3, priority: int) -> SurfaceZone:
	var z := SurfaceZone.new()
	z.name = zone_name
	z.surface = kind
	z.size = zone_size
	z.replace_lower = true
	z.priority = priority
	z.position = Vector3(at.x, 0.0, at.z)
	add_child(z)
	return z


func _build_floor_grid() -> void:
	var half := hole.cutout_half() if hole != null else 0.0
	var origin := bounds.position
	if hole != null:
		var anchor := Vector2(hole.position.x - half, hole.position.z - half)
		origin = anchor - Vector2(ceil((anchor.x - bounds.position.x) / cell), ceil((anchor.y - bounds.position.y) / cell)) * cell
	var nx := int(ceil((bounds.end.x - origin.x) / cell))
	var nz := int(ceil((bounds.end.y - origin.y) / cell))
	var looks: Dictionary = {}  # SurfaceType -> Array of Vector3
	var inside: Dictionary = {}  # Vector2i -> bool, for the edge line
	for i in nx:
		for j in nz:
			var x0 := origin.x + float(i) * cell
			var z0 := origin.y + float(j) * cell
			var c := Vector2(x0 + cell * 0.5, z0 + cell * 0.5)
			var piece := piece_at(c)
			inside[Vector2i(i, j)] = piece != null and not piece.out_of_bounds
			if hole != null and absf(c.x - hole.position.x) < half and absf(c.y - hole.position.z) < half:
				continue
			if raised and not inside[Vector2i(i, j)]:
				continue  # raised courses: nothing at floor level off the course, it's a drop
			var look_kind: SurfaceType = piece.surface if piece != null else verge
			var quad := [Vector3(x0, 0, z0), Vector3(x0 + cell, 0, z0), Vector3(x0 + cell, 0, z0 + cell), Vector3(x0, 0, z0 + cell)]
			if build_visuals:
				if not looks.has(look_kind):
					looks[look_kind] = []
				(looks[look_kind] as Array).append_array([quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]])
	_build_floor_slabs()
	if not build_visuals:
		return
	for kind in looks:
		var mesh := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector3Array(looks[kind])
		var normals := PackedVector3Array()
		normals.resize(verts.size())
		normals.fill(Vector3.UP)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.name = "Ground"
		mi.mesh = mesh
		mi.material_override = ProceduralTextures.surface_material(kind, texture_tile)
		add_child(mi)
	_build_edge_lines(inside, origin, nx, nz)


## Thick box slabs with their tops at y = 0: one per side round the hole's square gap (or one slab with no hole).
func _build_floor_slabs() -> void:
	if raised:
		_build_raised_floor()
		return
	var y := -floor_thickness * 0.5
	var x0 := bounds.position.x
	var x1 := bounds.end.x
	var z0 := bounds.position.y
	var z1 := bounds.end.y
	if hole == null:
		_add_box("Floor", Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - x0, floor_thickness, z1 - z0), floor_material)
		return
	var c := hole.position
	var a := hole.cutout_half()
	_add_box("FloorWest", Vector3((x0 + c.x - a) * 0.5, y, (z0 + z1) * 0.5), Vector3(c.x - a - x0, floor_thickness, z1 - z0), floor_material)
	_add_box("FloorEast", Vector3((c.x + a + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - c.x - a, floor_thickness, z1 - z0), floor_material)
	_add_box("FloorNorth", Vector3(c.x, y, (z0 + c.z - a) * 0.5), Vector3(a * 2.0, floor_thickness, c.z - a - z0), floor_material)
	_add_box("FloorSouth", Vector3(c.x, y, (c.z + a + z1) * 0.5), Vector3(a * 2.0, floor_thickness, z1 - c.z - a), floor_material)


## Floor only where the course is: in-bounds cells (minus the hole's gap) merged into as few boxes as possible,
## all in one body with their tops at y = 0. Plus the ground far below, which catches caps that fall.
func _build_raised_floor() -> void:
	var half := hole.cutout_half() if hole != null else 0.0
	var origin := bounds.position
	if hole != null:
		var anchor := Vector2(hole.position.x - half, hole.position.z - half)
		origin = anchor - Vector2(ceil((anchor.x - bounds.position.x) / cell), ceil((anchor.y - bounds.position.y) / cell)) * cell
	var nx := int(ceil((bounds.end.x - origin.x) / cell))
	var nz := int(ceil((bounds.end.y - origin.y) / cell))
	var solid: Dictionary = {}
	for i in nx:
		for j in nz:
			var c := origin + Vector2(i + 0.5, j + 0.5) * cell
			if hole != null and absf(c.x - hole.position.x) < half and absf(c.y - hole.position.z) < half:
				continue
			if _in_bounds(c):
				solid[Vector2i(i, j)] = true
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.physics_material_override = floor_material
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var used: Dictionary = {}
	var count := 0
	for j in nz:
		for i in nx:
			var key := Vector2i(i, j)
			if not solid.has(key) or used.has(key):
				continue
			# Grow right, then down while the whole row fits.
			var w := 1
			while solid.has(Vector2i(i + w, j)) and not used.has(Vector2i(i + w, j)):
				w += 1
			var h := 1
			var grow := true
			while grow:
				for k in w:
					var next := Vector2i(i + k, j + h)
					if not solid.has(next) or used.has(next):
						grow = false
						break
				if grow:
					h += 1
			for a in w:
				for b in h:
					used[Vector2i(i + a, j + b)] = true
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(w * cell, floor_thickness, h * cell)
			col.shape = box
			col.position = Vector3(origin.x + (i + w * 0.5) * cell, -floor_thickness * 0.5, origin.y + (j + h * 0.5) * cell)
			body.add_child(col)
			count += 1
	var ground := _add_box("GroundBelow", Vector3(bounds.get_center().x, -drop_height - 0.5, bounds.get_center().y),
			Vector3(bounds.size.x + 160.0, 1.0, bounds.size.y + 160.0), floor_material)
	ground.collision_layer = 1


## The blocks the course stands on: each piece's sides drawn down to the ground.
func _build_block_sides() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = block_side_color
	mat.roughness = 0.9
	mat.albedo_texture = ProceduralTextures.grain(0.25, 0.05, 23, 6)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / texture_tile
	# Four walls per piece and no top: a top face just under the floor would show through the hole's pit.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := -0.01
	var bottom := -drop_height
	for piece in pieces:
		if piece.out_of_bounds:
			continue
		var r := piece.rect()
		var c := [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
		for k in 4:
			var p0: Vector2 = c[k]
			var p1: Vector2 = c[(k + 1) % 4]
			var mid := (p0 + p1) * 0.5 - r.get_center()
			var out := Vector3(mid.x, 0.0, mid.y).normalized()
			var quad := [Vector3(p0.x, top, p0.y), Vector3(p1.x, top, p1.y), Vector3(p1.x, bottom, p1.y), Vector3(p0.x, bottom, p0.y)]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = quad[tri[0]]
				var b: Vector3 = quad[tri[1]]
				var d: Vector3 = quad[tri[2]]
				if (b - a).cross(d - a).dot(out) > 0.0:
					var swap := b
					b = d
					d = swap
				for v in [a, b, d]:
					st.set_normal(out)
					st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "CourseSides"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


func _build_edge_lines(inside: Dictionary, origin: Vector2, nx: int, nz: int) -> void:
	var verts := PackedVector3Array()  # local, appended in place
	var w := edge_line_width * 0.5
	var y := 0.004
	for i in nx:
		for j in nz:
			if not inside.get(Vector2i(i, j), false):
				continue
			var x0 := origin.x + float(i) * cell
			var z0 := origin.y + float(j) * cell
			if not inside.get(Vector2i(i + 1, j), false):
				_strip(verts, Vector3(x0 + cell - w, y, z0), Vector3(x0 + cell + w, y, z0 + cell))
			if not inside.get(Vector2i(i - 1, j), false):
				_strip(verts, Vector3(x0 - w, y, z0), Vector3(x0 + w, y, z0 + cell))
			if not inside.get(Vector2i(i, j + 1), false):
				_strip(verts, Vector3(x0, y, z0 + cell - w), Vector3(x0 + cell, y, z0 + cell + w))
			if not inside.get(Vector2i(i, j - 1), false):
				_strip(verts, Vector3(x0, y, z0 - w), Vector3(x0 + cell, y, z0 + w))
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "EdgeLine"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = edge_line_color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _strip(verts: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	verts.append_array([Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z),
		Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)])


func _build_hole_surround() -> void:
	# The square gap round the hole, drawn with the green's surface and a round opening.
	var half := hole.cutout_half()
	var piece := piece_at(Vector2(hole.position.x, hole.position.z))
	var kind: SurfaceType = piece.surface if piece != null else surface
	var mi := MeshInstance3D.new()
	mi.name = "HoleSurround"
	mi.mesh = hole.surround_mesh(half)
	var mat := ProceduralTextures.surface_material(kind, texture_tile)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	hole.add_child(mi)


func _build_flag() -> void:
	# Scenery only (no collision): a thin pole in the hole and a flag, tall enough to see from the tee.
	var pole := MeshInstance3D.new()
	pole.name = "FlagPole"
	var stick := CylinderMesh.new()
	stick.top_radius = 0.025
	stick.bottom_radius = 0.025
	stick.height = flag_height
	pole.mesh = stick
	pole.position = Vector3(0.0, flag_height * 0.5 - hole.config.pit_depth, 0.0)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.95, 0.95, 0.9)
	pole.material_override = pole_mat
	hole.add_child(pole)
	var cloth := MeshInstance3D.new()
	cloth.name = "Flag"
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 0.55, 0.02)
	cloth.mesh = box
	cloth.position = Vector3(0.45, flag_height - hole.config.pit_depth - 0.3, 0.0)
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = flag_color
	cloth_mat.emission_enabled = true
	cloth_mat.emission = flag_color * 0.35
	cloth.material_override = cloth_mat
	hole.add_child(cloth)


func _build_backdrop() -> void:
	# Flat ground far round the course, just under the verge, so the world doesn't end at the grid.
	var mi := MeshInstance3D.new()
	mi.name = "Backdrop"
	var plane := PlaneMesh.new()
	plane.size = bounds.size + Vector2(160.0, 160.0)
	mi.mesh = plane
	mi.position = Vector3(bounds.get_center().x, -drop_height if raised else -0.03, bounds.get_center().y)
	var mat := ProceduralTextures.surface_material(ground_below if raised else verge, texture_tile)
	mat.albedo_color = backdrop_color
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
