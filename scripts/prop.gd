class_name Prop
extends Node3D
## Scenery made from built-in meshes, with no collision: a house, a tree, a fence line. Placed by its base centre.
## Anything a cap can hit is a Block instead.

enum Kind { HOUSE, TREE, FENCE }

@export var kind: Kind = Kind.HOUSE
@export var size: Vector3 = Vector3(10.0, 2.5, 8.0)
@export var color: Color = Color(0.78, 0.66, 0.52)
@export var roof_color: Color = Color(0.55, 0.22, 0.16)


func _ready() -> void:
	match kind:
		Kind.HOUSE:
			_box(Vector3(0, size.y * 0.5, 0), size, color)
			# A low-pitched roof: a flattened prism.
			var roof := MeshInstance3D.new()
			var prism := PrismMesh.new()
			prism.size = Vector3(size.x + 0.6, size.y * 0.45, size.z + 0.6)
			roof.mesh = prism
			roof.position = Vector3(0, size.y + size.y * 0.225, 0)
			roof.material_override = _mat(roof_color)
			add_child(roof)
			# Windows along the long sides.
			var count := int(size.x / 3.0)
			for i in count:
				var x := -size.x * 0.5 + (float(i) + 0.5) * size.x / float(count)
				for side in [-1.0, 1.0]:
					_box(Vector3(x, size.y * 0.55, side * (size.z * 0.5 + 0.01)), Vector3(1.0, 0.9, 0.04), Color(0.25, 0.35, 0.42))
		Kind.TREE:
			var trunk := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = size.x * 0.06
			cyl.bottom_radius = size.x * 0.09
			cyl.height = size.y * 0.55
			trunk.mesh = cyl
			trunk.position = Vector3(0, cyl.height * 0.5, 0)
			trunk.material_override = _mat(Color(0.36, 0.25, 0.16))
			add_child(trunk)
			for k in 4:
				var leaf := MeshInstance3D.new()
				var ball := SphereMesh.new()
				var r := size.x * (0.5 - 0.06 * k)
				ball.radius = r
				ball.height = r * 1.6
				leaf.mesh = ball
				var a := TAU * k / 4.0
				leaf.position = Vector3(cos(a) * size.x * 0.18 * float(k > 0), size.y * (0.62 + 0.08 * k), sin(a) * size.x * 0.18 * float(k > 0))
				leaf.material_override = _mat(color.darkened(0.08 * k))
				add_child(leaf)
		Kind.FENCE:
			_box(Vector3(0, size.y * 0.5, 0), size, color)


func _box(at: Vector3, box_size: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mi.mesh = box
	mi.position = at
	mi.material_override = _mat(c)
	add_child(mi)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m
