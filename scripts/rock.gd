class_name Rock
extends StaticBody3D
## A rounded stone lying on the ground. Slow caps bump off it like a wall, so you can hide behind it. A fast cap
## runs up its sloped side and is thrown up and over (a hop), so it can land on whoever is hiding there.
## The cap can't really slide up a slope (its tilt is locked, see the slope probe), so the hop is an upward impulse
## given when a fast cap reaches the rock's foot, scaled by how fast it was coming at the rock.
## Place it on the floor by its base centre; size is X by Y (height) by Z.

@export var size: Vector3 = Vector3(1.3, 0.45, 1.0)
@export var color: Color = Color(0.5, 0.48, 0.45)
@export var seed_value: int = 3
## Friction of the rock's skin. Smooth, so a cap that lands on it slides off.
@export var skin_friction: float = 0.0
## A real cap that comes to rest on top of a rock tips off it. Ours can't tip (and can balance on the top), so a
## slow cap on the upper part of the rock gets a small push outward instead.
@export var perch_speed: float = 0.4
@export var perch_push: float = 0.6

@export_group("Hop")
## Slowest approach (units/s, straight at the rock) that still gets thrown up.
@export var hop_min_speed: float = 2.6
## Upward speed given per unit of approach speed, and the cap on it.
@export var hop_lift: float = 0.75
@export var hop_max_up: float = 4.2
## How far out from the rock's foot the hop starts.
@export var hop_band: float = 0.3

const RINGS := 4
## Height and width of each ring (share of the rock's), bottom to top. A single point tops the dome.
const RING_HEIGHTS: Array[float] = [0.0, 0.34, 0.64, 0.87]
const RING_WIDTHS: Array[float] = [1.0, 0.92, 0.74, 0.46]
const SEGS := 12

var _cooldown: Dictionary = {}  # body id -> seconds left
var _perch: Area3D


func build(phys: PhysicsMaterial, visuals: bool) -> void:
	var skin := phys.duplicate() as PhysicsMaterial
	skin.friction = skin_friction
	physics_material_override = skin
	collision_layer = 1
	collision_mask = 0
	var points := _shape_points()
	var col := CollisionShape3D.new()
	col.name = "Collider"
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	col.shape = hull
	add_child(col)
	var zone := Area3D.new()
	zone.name = "Hop"
	zone.collision_layer = 0
	zone.collision_mask = 2
	zone.monitorable = false
	var zcol := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = maxf(size.x, size.z) * 0.5 + hop_band
	cyl.height = 0.16
	zcol.shape = cyl
	zcol.position = Vector3(0.0, 0.06, 0.0)
	zcol.scale = Vector3(1.0, 1.0, (size.z * 0.5 + hop_band) / (size.x * 0.5 + hop_band)) if size.x >= size.z else Vector3.ONE
	zone.add_child(zcol)
	zone.body_entered.connect(_on_body_entered)
	add_child(zone)
	_perch = Area3D.new()
	_perch.name = "Perch"
	_perch.collision_layer = 0
	_perch.collision_mask = 2
	_perch.monitorable = false
	var pcol := CollisionShape3D.new()
	var pbox := BoxShape3D.new()
	pbox.size = Vector3(size.x * 0.75, size.y * 0.7, size.z * 0.75)
	pcol.shape = pbox
	pcol.position = Vector3(0.0, size.y * 0.65 + 0.1, 0.0)
	_perch.add_child(pcol)
	add_child(_perch)
	if visuals:
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = _rock_mesh(points)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.95
		mat.albedo_texture = ProceduralTextures.grain(0.35, 0.09, seed_value, 2)
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE * 1.5
		mi.material_override = mat
		add_child(mi)


func _physics_process(delta: float) -> void:
	for id in _cooldown.keys():
		_cooldown[id] -= delta
		if _cooldown[id] <= 0.0:
			_cooldown.erase(id)
	if _perch == null:
		return
	for body in _perch.get_overlapping_bodies():
		var cap := body as CapPhysics
		if cap == null or Vector2(cap.linear_velocity.x, cap.linear_velocity.z).length() > perch_speed:
			continue
		var out := cap.global_position - global_position
		out.y = 0.0
		if out.length() < 0.01:
			out = global_basis.x
		cap.apply_central_impulse(out.normalized() * perch_push * cap.mass)


func _on_body_entered(body: Node) -> void:
	var cap := body as CapPhysics
	if cap == null or _cooldown.has(cap.get_instance_id()):
		return
	var to_rock := global_position - cap.global_position
	to_rock.y = 0.0
	var v := cap.linear_velocity
	var toward := Vector2(v.x, v.z).dot(Vector2(to_rock.x, to_rock.z).normalized())
	if toward < hop_min_speed:
		return
	var up := minf(toward * hop_lift, hop_max_up)
	cap.apply_central_impulse(Vector3.UP * up * cap.mass)
	_cooldown[cap.get_instance_id()] = 0.5


## A lumpy dome: rings of points round the base, squashed to `size`, with a little noise per point.
func _shape_points() -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pts := PackedVector3Array()
	for k in RINGS:
		var y := size.y * RING_HEIGHTS[k]
		var r := RING_WIDTHS[k]
		for i in SEGS:
			var a := TAU * i / SEGS + rng.randf_range(-0.12, 0.12)
			var wobble := rng.randf_range(0.88, 1.06)
			pts.append(Vector3(cos(a) * size.x * 0.5 * r * wobble, y, sin(a) * size.z * 0.5 * r * wobble))
	pts.append(Vector3(0.0, size.y, 0.0))
	return pts


## The dome drawn from the same points as the collision: ring k, point i (RINGS x SEGS) then the top.
func _rock_mesh(pts: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := pts[pts.size() - 1]
	for k in RINGS:
		for i in SEGS:
			var j := (i + 1) % SEGS
			var a := pts[k * SEGS + i]
			var b := pts[k * SEGS + j]
			if k == RINGS - 1:
				for v in [a, b, top]:
					st.add_vertex(v)
			else:
				var c := pts[(k + 1) * SEGS + j]
				var d := pts[(k + 1) * SEGS + i]
				for v in [a, b, c, a, c, d]:
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()
