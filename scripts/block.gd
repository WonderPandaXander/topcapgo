class_name Block
extends StaticBody3D
## A solid obstacle (wall, crate, kerb). Place the node on the floor (its origin is the bottom centre) and turn it
## with its Y rotation. The yard gives every block the same wall PhysicsMaterial so bounces are consistent.

@export var size: Vector3 = Vector3(1.0, 0.5, 0.3)
@export var color: Color = Color(0.62, 0.48, 0.40)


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
	if look != null:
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
