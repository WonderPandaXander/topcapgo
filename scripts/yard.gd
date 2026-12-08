class_name Yard
extends Node3D
## A yard: a thick floor slab with its top at local y = 0, plus whatever child nodes the scene places on it:
##   Block (walls, crates), SurfaceZone (rough concrete, sand), StartZone (painted start spots) and one Hole.
## With perimeter walls off (the real game), the floor runs on past the yard edge as an out-of-bounds apron.
## A cap whose centre stops outside the yard is put back at the nearest legal point on the edge.

@export var size: Vector2 = Vector2(14.0, 8.0)  ## X by Z, the playable area
@export var floor_thickness: float = 1.0
@export var floor_friction: float = 1.0
@export var floor_bounce: float = 0.0
@export var surface: SurfaceType = preload("res://config/surfaces/smooth_concrete.tres")

@export_group("Walls")
## M1 sandbox only. The real yard has no perimeter walls: caps can leave.
@export var perimeter_walls: bool = false
@export var perimeter_height: float = 0.35
@export var wall_thickness: float = 0.3
@export var wall_bounce: float = 0.33
@export var wall_friction: float = 0.4

@export_group("Out of bounds")
## Ground past the yard edge (no wall). Caps that leave slow down on it, then get placed back at the edge.
@export var apron_width: float = 4.0
@export var apron_surface: SurfaceType = preload("res://config/surfaces/gravel_out.tres")
## A cap is out when its centre is this far past the edge line (0 = centre on the line).
@export var out_margin: float = 0.0
## Extra gap between the placed cap and the edge, obstacles and the hole.
@export var edge_padding: float = 0.02
## Spacing of the candidate spots searched along the edge.
@export var edge_search_step: float = 0.05
## Below this height (local) a cap has fallen off the world.
@export var fall_limit: float = -2.0
## What blocks an edge spot: world (1) and caps (2). The harness uses 1 because its caps share a yard.
@export_flags_3d_physics var edge_query_mask: int = 3

@export_group("Look")
@export var build_visuals: bool = true
@export var wall_color: Color = Color(0.62, 0.48, 0.40)
@export var edge_line_color: Color = Color(0.95, 0.94, 0.88)
@export var edge_line_width: float = 0.08
@export var texture_tile: float = 4.0  ## world units per texture repeat

var hole: Hole
var starts: Array[StartZone] = []
var zones: Array[SurfaceZone] = []
var blocks: Array[Block] = []
var floor_material: PhysicsMaterial
var wall_material: PhysicsMaterial


func _ready() -> void:
	_build()


func _build() -> void:
	floor_material = PhysicsMaterial.new()
	floor_material.friction = floor_friction
	floor_material.bounce = floor_bounce
	wall_material = PhysicsMaterial.new()
	wall_material.friction = wall_friction
	wall_material.bounce = wall_bounce

	for child in get_children():
		if child is Hole:
			hole = child
		elif child is StartZone:
			starts.append(child)
		elif child is SurfaceZone:
			zones.append(child)
		elif child is Block:
			blocks.append(child)
	starts.sort_custom(func(a: StartZone, b: StartZone) -> bool: return a.number < b.number)

	var outer := floor_extent()
	_build_floor(outer)
	if hole != null:
		hole.build(floor_material, floor_thickness, build_visuals)

	var look: StandardMaterial3D = null
	if build_visuals:
		look = ProceduralTextures.surface_material(surface, texture_tile)
		look.albedo_color = wall_color
	for b in blocks:
		b.build(wall_material, look)
	for z in zones:
		z.build(build_visuals)
	if not perimeter_walls and apron_width > 0.0:
		_build_apron(outer)
	if perimeter_walls:
		_build_perimeter_walls(look)
	if build_visuals:
		for s in starts:
			s.build_visual()
		_build_floor_visual(outer)
		if not perimeter_walls:
			_build_edge_line()


## Half size of the whole floor slab (yard plus walls or apron).
func floor_extent() -> Vector2:
	var pad := wall_thickness if perimeter_walls else apron_width
	return size * 0.5 + Vector2(pad, pad)


## True if a local point is inside the playable area, shrunk by pad on every side.
func contains_local(p: Vector3, pad: float = 0.0) -> bool:
	return absf(p.x) <= size.x * 0.5 - pad and absf(p.z) <= size.y * 0.5 - pad


## True if the cap has left the yard: its centre is past the edge line, or it fell off the world.
func is_out(cap: CapPhysics) -> bool:
	var p := to_local(cap.global_position)
	return p.y < fall_limit or not contains_local(p, -out_margin)


func has_fallen(cap: CapPhysics) -> bool:
	return to_local(cap.global_position).y < fall_limit


## The surface under a world point (the topmost zone that covers it, else the yard floor).
func surface_at(world_point: Vector3) -> SurfaceType:
	for i in range(zones.size() - 1, -1, -1):
		if zones[i].covers(world_point):
			return zones[i].surface
	if not contains_local(to_local(world_point)):
		return apron_surface
	return surface


## After a shot settles: if the cap is out, place it at the nearest legal edge point. Returns true if it moved it.
## This is one of the allowed teleports (out-of-bounds edge placement).
func place_back_if_out(cap: CapPhysics) -> bool:
	if not is_out(cap):
		return false
	cap.reset_to(nearest_legal_edge_point(cap.global_position, cap.radius, cap.height, [cap.get_rid()]))
	return true


## The nearest spot on the yard edge (inset by the cap radius plus padding) where a cap of this size fits:
## not overlapping a block, another cap or the hole. Returns a world point on the floor.
func nearest_legal_edge_point(world_point: Vector3, radius: float, height: float, exclude: Array[RID] = []) -> Vector3:
	var p := to_local(world_point)
	var inset := radius + edge_padding
	var hx := size.x * 0.5 - inset
	var hz := size.y * 0.5 - inset
	var target := Vector2(clampf(p.x, -hx, hx), clampf(p.z, -hz, hz))
	# Candidate spots all round the inset edge, nearest to where the cap left first.
	var candidates: Array[Vector2] = []
	var nx := maxi(int(ceil(hx * 2.0 / edge_search_step)), 1)
	var nz := maxi(int(ceil(hz * 2.0 / edge_search_step)), 1)
	for i in nx + 1:
		var x := lerpf(-hx, hx, float(i) / float(nx))
		candidates.append(Vector2(x, -hz))
		candidates.append(Vector2(x, hz))
	for i in range(1, nz):
		var z := lerpf(-hz, hz, float(i) / float(nz))
		candidates.append(Vector2(-hx, z))
		candidates.append(Vector2(hx, z))
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(target) < b.distance_squared_to(target))
	var shape := CylinderShape3D.new()
	shape.radius = radius + edge_padding
	shape.height = height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = edge_query_mask
	query.exclude = exclude
	var space := get_world_3d().direct_space_state
	for c in candidates:
		var world := to_global(Vector3(c.x, 0.0, c.y))
		if hole != null and hole.flat_distance(world) < hole.top_radius() + radius + edge_padding:
			continue
		# Lift the test shape just clear of the floor so only obstacles and caps count.
		query.transform = Transform3D(Basis.IDENTITY, world + Vector3(0.0, height * 0.5 + 0.02, 0.0))
		if space.intersect_shape(query, 1).is_empty():
			return world
	push_warning("No free edge spot found; using the nearest edge point.")
	return to_global(Vector3(target.x, 0.0, target.y))


func _build_floor(outer: Vector2) -> void:
	var y := -floor_thickness * 0.5
	if hole == null:
		_add_box("Floor", Vector3(0.0, y, 0.0), Vector3(outer.x * 2.0, floor_thickness, outer.y * 2.0), floor_material)
		return
	# Four slabs round a square gap at the hole; the hole fills the gap with its round opening and pit.
	var c := hole.position
	var a := hole.cutout_half()
	var x0 := -outer.x
	var x1 := outer.x
	var z0 := -outer.y
	var z1 := outer.y
	_add_box("FloorWest", Vector3((x0 + c.x - a) * 0.5, y, 0.0), Vector3(c.x - a - x0, floor_thickness, z1 - z0), floor_material)
	_add_box("FloorEast", Vector3((c.x + a + x1) * 0.5, y, 0.0), Vector3(x1 - c.x - a, floor_thickness, z1 - z0), floor_material)
	_add_box("FloorNorth", Vector3(c.x, y, (z0 + c.z - a) * 0.5), Vector3(a * 2.0, floor_thickness, c.z - a - z0), floor_material)
	_add_box("FloorSouth", Vector3(c.x, y, (c.z + a + z1) * 0.5), Vector3(a * 2.0, floor_thickness, z1 - c.z - a), floor_material)


func _build_apron(outer: Vector2) -> void:
	# Four damping strips round the yard. They're out of bounds: gravel that slows a cap down. No wall.
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var strips := [
		[Vector3(0.0, 0.0, -(hz + outer.y) * 0.5), Vector2(outer.x * 2.0, outer.y - hz)],
		[Vector3(0.0, 0.0, (hz + outer.y) * 0.5), Vector2(outer.x * 2.0, outer.y - hz)],
		[Vector3(-(hx + outer.x) * 0.5, 0.0, 0.0), Vector2(outer.x - hx, size.y)],
		[Vector3((hx + outer.x) * 0.5, 0.0, 0.0), Vector2(outer.x - hx, size.y)],
	]
	for s in strips:
		var zone := SurfaceZone.new()
		zone.name = "Apron"
		zone.surface = apron_surface
		zone.size = s[1]
		zone.draw_patch = false
		zone.position = s[0]
		add_child(zone)
		zone.build(false)


func _build_perimeter_walls(look: StandardMaterial3D) -> void:
	var hx := size.x * 0.5 + wall_thickness * 0.5
	var hz := size.y * 0.5 + wall_thickness * 0.5
	var long_wall := Vector3(size.x + wall_thickness * 2.0, perimeter_height, wall_thickness)
	var short_wall := Vector3(wall_thickness, perimeter_height, size.y)
	var y := perimeter_height * 0.5
	var mat: StandardMaterial3D = null
	if look != null:
		mat = look.duplicate()
		mat.albedo_color = wall_color.lightened(0.1)
	for w in [["WallNorth", Vector3(0.0, y, -hz), long_wall], ["WallSouth", Vector3(0.0, y, hz), long_wall],
			["WallWest", Vector3(-hx, y, 0.0), short_wall], ["WallEast", Vector3(hx, y, 0.0), short_wall]]:
		var body := _add_box(w[0], w[1], w[2], wall_material)
		if mat != null:
			_add_mesh(body, w[2], mat)


func _add_box(node_name: String, center: Vector3, box_size: Vector3, phys: PhysicsMaterial) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.physics_material_override = phys
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)
	add_child(body)
	return body


func _add_mesh(parent: Node3D, box_size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mi.mesh = box
	mi.material_override = mat
	parent.add_child(mi)


func _build_floor_visual(outer: Vector2) -> void:
	# The yard's concrete, with a round hole cut where the hole is.
	var yard_mat := ProceduralTextures.surface_material(surface, texture_tile)
	yard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "FloorSurface"
	mi.material_override = yard_mat
	if hole != null:
		mi.mesh = _plane_with_hole(size * 0.5, Vector2(hole.position.x, hole.position.z), hole.top_radius(), 96)
	else:
		var plane := PlaneMesh.new()
		plane.size = size
		mi.mesh = plane
	add_child(mi)
	# The slab's body, sunk below the hole's pit so it never shows through the opening.
	var sink := hole.config.pit_depth + 0.02 if hole != null else 0.01
	var base := MeshInstance3D.new()
	base.name = "SlabBody"
	var box := BoxMesh.new()
	box.size = Vector3(outer.x * 2.0, floor_thickness, outer.y * 2.0)
	base.mesh = box
	base.position = Vector3(0.0, -floor_thickness * 0.5 - sink, 0.0)
	var base_mat := ProceduralTextures.surface_material(surface, texture_tile)
	base_mat.albedo_color = surface.color.darkened(0.35)
	base.material_override = base_mat
	add_child(base)
	if perimeter_walls:
		return
	# Out-of-bounds ground: a frame round the yard at floor level.
	var ground_mat := ProceduralTextures.surface_material(apron_surface, texture_tile)
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	for strip in [[Vector3(0.0, 0.0, -(hz + outer.y) * 0.5), Vector2(outer.x * 2.0, outer.y - hz)],
			[Vector3(0.0, 0.0, (hz + outer.y) * 0.5), Vector2(outer.x * 2.0, outer.y - hz)],
			[Vector3(-(hx + outer.x) * 0.5, 0.0, 0.0), Vector2(outer.x - hx, size.y)],
			[Vector3((hx + outer.x) * 0.5, 0.0, 0.0), Vector2(outer.x - hx, size.y)]]:
		var mi2 := MeshInstance3D.new()
		mi2.name = "OutsideGround"
		var plane := PlaneMesh.new()
		plane.size = strip[1]
		mi2.mesh = plane
		mi2.position = strip[0] + Vector3(0.0, -0.002, 0.0)
		mi2.material_override = ground_mat
		add_child(mi2)


func _build_edge_line() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = edge_line_color
	mat.roughness = 1.0
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var w := edge_line_width
	for seg in [[Vector3(0.0, 0.0, -hz), Vector3(size.x + w, 0.006, w)], [Vector3(0.0, 0.0, hz), Vector3(size.x + w, 0.006, w)],
			[Vector3(-hx, 0.0, 0.0), Vector3(w, 0.006, size.y + w)], [Vector3(hx, 0.0, 0.0), Vector3(w, 0.006, size.y + w)]]:
		var mi := MeshInstance3D.new()
		mi.name = "EdgeLine"
		var box := BoxMesh.new()
		box.size = seg[1]
		mi.mesh = box
		mi.position = seg[0] + Vector3(0.0, 0.003, 0.0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## A flat rectangle (half size `half`, centred on the origin) with a round hole, built as a fan of quads
## from the hole's edge out to the rectangle's edge. UVs come from world position (triplanar material).
static func _plane_with_hole(half: Vector2, center: Vector2, radius: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var inner: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for i in segments + 1:
		var a := TAU * float(i) / float(segments)
		var d := Vector2(cos(a), sin(a))
		inner.append(Vector3(center.x + d.x * radius, 0.0, center.y + d.y * radius))
		# Ray from the hole centre to the rectangle's edge.
		var tx := ((half.x if d.x > 0.0 else -half.x) - center.x) / d.x if absf(d.x) > 1e-6 else INF
		var tz := ((half.y if d.y > 0.0 else -half.y) - center.y) / d.y if absf(d.y) > 1e-6 else INF
		var t := minf(tx, tz)
		outer.append(Vector3(center.x + d.x * t, 0.0, center.y + d.y * t))
	for i in segments:
		for v in [inner[i], inner[i + 1], outer[i + 1], inner[i], outer[i + 1], outer[i]]:
			st.add_vertex(v)
	# The fan misses the rectangle's corners where a segment spans one; fill each corner with a triangle.
	for corner in [Vector2(half.x, half.y), Vector2(-half.x, half.y), Vector2(-half.x, -half.y), Vector2(half.x, -half.y)]:
		var a := atan2(corner.y - center.y, corner.x - center.x)
		var i := posmod(int(floor(a / TAU * float(segments))), segments)
		st.add_vertex(outer[i])
		st.add_vertex(Vector3(corner.x, 0.0, corner.y))
		st.add_vertex(outer[i + 1])
	return st.commit()
