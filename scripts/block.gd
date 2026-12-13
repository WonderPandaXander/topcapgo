class_name Block
extends StaticBody3D
## A solid obstacle (wall, crate, kerb). Place the node on the floor (its origin is the bottom centre) and turn it
## with its Y rotation. The yard gives every block the same wall PhysicsMaterial so bounces are consistent.

@export var size: Vector3 = Vector3(1.0, 0.5, 0.3)
@export var color: Color = Color(0.62, 0.48, 0.40)
## Draw it as a fallen branch (a log along X with a few twigs) instead of a box. Collision stays the box.
@export var branch_look: bool = false
@export var twig_count: int = 3


func build(phys: PhysicsMaterial, look: StandardMaterial3D) -> void:
	physics_material_override = phys
	collision_layer = 1
	collision_mask = 0
	var col := CollisionShape3D.new()
	col.name = "Collider"
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = Vector3(0.0, size.y * 0.5, 0.0)
	add_child(col)
	if look != null and branch_look:
		_build_branch(look)
	elif look != null:
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		var box := BoxMesh.new()
		box.size = size
		mi.mesh = box
		mi.position = col.position
		var mat := look.duplicate() as StandardMaterial3D
		mat.albedo_color = color
		mi.material_override = mat
		add_child(mi)


func _build_branch(look: StandardMaterial3D) -> void:
	var bark := look.duplicate() as StandardMaterial3D
	bark.albedo_color = color
	bark.albedo_texture = ProceduralTextures.grain(0.5, 0.2, 41, 12)
	var radius := minf(size.y, size.z) * 0.5
	var log := MeshInstance3D.new()
	log.name = "Log"
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 0.8
	cyl.bottom_radius = radius
	cyl.height = size.x
	cyl.radial_segments = 10
	log.mesh = cyl
	log.position = Vector3(0.0, radius, 0.0)
	log.rotation = Vector3(0.0, 0.0, PI * 0.5)
	log.material_override = bark
	add_child(log)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x * 31.0 + position.z * 17.0))
	for i in twig_count:
		var twig := MeshInstance3D.new()
		var stick := CylinderMesh.new()
		stick.top_radius = radius * 0.15
		stick.bottom_radius = radius * 0.35
		stick.height = rng.randf_range(0.4, 0.9)
		stick.radial_segments = 6
		twig.mesh = stick
		var x := rng.randf_range(-0.4, 0.4) * size.x
		var side := -1.0 if i % 2 == 0 else 1.0
		var tilt := rng.randf_range(0.6, 1.1)
		twig.rotation = Vector3(side * tilt, rng.randf_range(-0.6, 0.6), 0.0)
		twig.position = Vector3(x, radius * 1.2, 0.0) + twig.basis.y * stick.height * 0.5
		twig.material_override = bark
		add_child(twig)
		var leaf := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.16
		ball.height = 0.2
		leaf.mesh = ball
		leaf.position = twig.position + twig.basis.y * stick.height * 0.5
		var green := StandardMaterial3D.new()
		green.albedo_color = Color(0.36, 0.55, 0.2)
		leaf.material_override = green
		add_child(leaf)
