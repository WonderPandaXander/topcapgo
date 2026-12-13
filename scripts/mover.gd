class_name Mover
extends AnimatableBody3D
## An obstacle that moves on a loop, all the time, so players time their flick:
##   SLIDE_DOOR: a door that slides across a gateway, open then shut.
##   POP_POST: a post that rises out of the ground and sinks back flush (a cap on top gets popped up).
##   HAMMER: a mallet that swings low across the path like a pendulum and knocks caps flying.
## It moves only by its own transform (AnimatableBody3D, synced to physics), so caps are pushed by real contacts.
## Place it on the floor: the node's position is the door's shut position / the post's base / the spot under the
## hammer's pivot. Turn it with its Y rotation. All timing is in seconds; `offset` shifts it in its loop.

enum Kind { SLIDE_DOOR, POP_POST, HAMMER }

@export var kind: Kind = Kind.SLIDE_DOOR
@export var period: float = 4.0
@export_range(0.0, 1.0) var offset: float = 0.0

@export_group("Slide door")
## Door size: X along its travel, Y up, Z thickness.
@export var door_size: Vector3 = Vector3(1.8, 0.4, 0.2)
## How far it slides (local +X) to open.
@export var travel: float = 1.9
## Share of the loop spent fully open and fully shut (the rest is moving).
@export_range(0.0, 0.5) var hold_open: float = 0.3
@export_range(0.0, 0.5) var hold_shut: float = 0.3

@export_group("Pop post")
@export var post_radius: float = 0.3
@export var post_height: float = 0.55
## Share of the loop the post is fully up / fully down (the rest is rising and sinking).
@export_range(0.0, 0.9) var hold_up: float = 0.35
@export_range(0.0, 0.9) var hold_down: float = 0.35

@export_group("Hammer")
## Height of the pivot above the floor and the head's size.
@export var pivot_height: float = 3.4
@export var head_radius: float = 0.3
@export var head_length: float = 1.0
## Gap between the head and the floor at the bottom of the swing.
@export var floor_gap: float = 0.03
## Swing either side of straight down, in degrees.
@export var swing_degrees: float = 62.0
## The swing frame (scenery only, no collision): an A-frame each side of the swing, legs down to the ground below.
@export var frame_half_width: float = 1.3
@export var frame_foot: float = 1.6
@export var frame_leg_drop: float = 4.0
@export var frame_color: Color = Color(0.25, 0.3, 0.35)

@export_group("Look")
@export var color: Color = Color(0.95, 0.75, 0.2)
@export var stripe_color: Color = Color(0.85, 0.2, 0.25)

var time := 0.0
var _home: Transform3D


func _ready() -> void:
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0
	var mat := PhysicsMaterial.new()
	mat.friction = 0.4
	mat.bounce = 0.35
	physics_material_override = mat
	_home = transform
	match kind:
		Kind.SLIDE_DOOR:
			_add_box(door_size, Vector3(0.0, door_size.y * 0.5, 0.0), color)
			_stripes(door_size, Vector3(0.0, door_size.y * 0.5, 0.0))
		Kind.POP_POST:
			_add_post()
		Kind.HAMMER:
			_add_hammer()
			_add_frame.call_deferred()
	_apply(0.0)


func _physics_process(delta: float) -> void:
	time += delta
	_apply(time)


func _apply(t: float) -> void:
	var u := fposmod(t / period + offset, 1.0)
	match kind:
		Kind.SLIDE_DOOR:
			transform = _home.translated_local(Vector3(open_amount(u) * travel, 0.0, 0.0))
		Kind.POP_POST:
			transform = _home.translated_local(Vector3(0.0, -post_height * (1.0 - up_amount(u)), 0.0))
		Kind.HAMMER:
			var angle := deg_to_rad(swing_degrees) * sin(TAU * u)
			var pivot := _home.translated_local(Vector3(0.0, pivot_height, 0.0))
			transform = pivot * Transform3D(Basis(Vector3.RIGHT, angle), Vector3.ZERO)


## Door: 0 shut, 1 open, for a point u (0..1) in the loop. Shut, opening, open, closing.
func open_amount(u: float) -> float:
	var move := (1.0 - hold_open - hold_shut) * 0.5
	if u < hold_shut:
		return 0.0
	if u < hold_shut + move:
		return smoothstep(0.0, 1.0, (u - hold_shut) / move)
	if u < hold_shut + move + hold_open:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (u - hold_shut - move - hold_open) / move)


## Post: 0 down (flush), 1 up. Down, rising, up, sinking.
func up_amount(u: float) -> float:
	var move := (1.0 - hold_up - hold_down) * 0.5
	if u < hold_down:
		return 0.0
	if u < hold_down + move:
		return smoothstep(0.0, 1.0, (u - hold_down) / move)
	if u < hold_down + move + hold_up:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (u - hold_down - move - hold_up) / move)


## True if a cap placed at this world point could be hit where it sits (for out-of-bounds placement).
func sweeps(world_point: Vector3, margin: float) -> bool:
	var p := _home.affine_inverse() * (get_parent_node_3d().to_local(world_point) if get_parent_node_3d() else world_point)
	match kind:
		Kind.SLIDE_DOOR:
			return absf(p.z) <= door_size.z * 0.5 + margin and p.x >= -door_size.x * 0.5 - margin and p.x <= door_size.x * 0.5 + travel + margin
		Kind.POP_POST:
			return Vector2(p.x, p.z).length() <= post_radius + margin
		Kind.HAMMER:
			# The head is low (near cap height) only near the bottom of the swing.
			var arm := pivot_height - floor_gap - head_radius
			var low := acos(clampf((pivot_height - head_radius - 0.12) / arm, -1.0, 1.0))
			var reach := sin(low) * arm + head_radius
			return absf(p.x) <= head_length * 0.5 + margin and absf(p.z) <= reach + margin
	return false


func _add_box(box_size: Vector3, at: Vector3, c: Color) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	col.position = at
	add_child(col)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mi.mesh = box
	mi.position = at
	mi.material_override = _mat(c)
	add_child(mi)


func _stripes(box_size: Vector3, at: Vector3) -> void:
	# Bold diagonal-ish bands on both faces so a moving door reads at a glance.
	var count := maxi(int(box_size.x / 0.45), 2)
	for i in count:
		if i % 2 == 1:
			continue
		var mi := MeshInstance3D.new()
		var band := BoxMesh.new()
		band.size = Vector3(box_size.x / count, box_size.y * 0.98, box_size.z + 0.01)
		mi.mesh = band
		mi.position = at + Vector3(-box_size.x * 0.5 + (i + 0.5) * box_size.x / count, 0.0, 0.0)
		mi.material_override = _mat(stripe_color)
		add_child(mi)


func _add_post() -> void:
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = post_radius
	shape.height = post_height
	col.shape = shape
	col.position = Vector3(0.0, post_height * 0.5, 0.0)
	add_child(col)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = post_radius
	cyl.bottom_radius = post_radius
	cyl.height = post_height
	mi.mesh = cyl
	mi.position = col.position
	mi.material_override = _mat(color)
	add_child(mi)
	var band := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = post_radius + 0.01
	ring.bottom_radius = post_radius + 0.01
	ring.height = post_height * 0.22
	band.mesh = ring
	band.position = Vector3(0.0, post_height * 0.78, 0.0)
	band.material_override = _mat(stripe_color)
	add_child(band)


func _add_hammer() -> void:
	# Origin at the pivot: an arm down to a mallet head lying along X (across the swing).
	var arm_length := pivot_height - floor_gap - head_radius
	var head_at := Vector3(0.0, -arm_length, 0.0)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = head_radius
	shape.height = head_length
	col.shape = shape
	col.position = head_at
	col.rotation = Vector3(0.0, 0.0, PI * 0.5)
	add_child(col)
	var head := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = head_radius
	cyl.bottom_radius = head_radius
	cyl.height = head_length
	head.mesh = cyl
	head.position = head_at
	head.rotation = col.rotation
	head.material_override = _mat(color)
	add_child(head)
	for side in [-1.0, 1.0]:
		var cap := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = head_radius * 1.04
		disc.bottom_radius = head_radius * 1.04
		disc.height = head_length * 0.14
		cap.mesh = disc
		cap.position = head_at + Vector3(side * head_length * 0.43, 0.0, 0.0)
		cap.rotation = col.rotation
		cap.material_override = _mat(stripe_color)
		add_child(cap)
	var arm := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.06
	stick.bottom_radius = 0.06
	stick.height = arm_length
	arm.mesh = stick
	arm.position = Vector3(0.0, -arm_length * 0.5, 0.0)
	arm.material_override = _mat(Color(0.45, 0.3, 0.18))
	add_child(arm)


func _add_frame() -> void:
	# A sibling, so it stays put while the hammer swings. Legs clear the path: they cross over the edge of a
	# thin wall well above a cap and meet at the axle.
	var frame := Node3D.new()
	frame.name = name + "Frame"
	frame.transform = _home
	get_parent().add_child(frame)
	var mat := _mat(frame_color)
	var top := pivot_height
	for side in [-1.0, 1.0]:
		var apex := Vector3(side * frame_half_width, top, 0.0)
		for foot in [-1.0, 1.0]:
			_bar(frame, Vector3(side * frame_half_width, -frame_leg_drop, foot * frame_foot), apex, 0.07, mat)
	_bar(frame, Vector3(-frame_half_width - 0.1, top, 0.0), Vector3(frame_half_width + 0.1, top, 0.0), 0.08, mat)


static func _bar(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = a.distance_to(b)
	mi.mesh = cyl
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	mi.material_override = mat
	parent.add_child(mi)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	return m
