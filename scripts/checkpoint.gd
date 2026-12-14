class_name Checkpoint
extends Marker3D
## A checkpoint on a course. A cap that passes through its area (size, centred here) has reached it. A cap that
## falls off on its own shot goes back to the last checkpoint it reached, plus the penalty shot (creator,
## 14 December 2026: "they should pay for being clumsy"). The cap is put at this node's position, or the nearest
## free spot to it. Drawn as a painted flag mark on the ground.

@export var size: Vector2 = Vector2(2.0, 2.0)
@export var color: Color = Color(1.0, 0.86, 0.3)


func covers(world_point: Vector3) -> bool:
	var p := to_local(world_point)
	return absf(p.x) <= size.x * 0.5 and absf(p.z) <= size.y * 0.5


func build_visual() -> void:
	# A painted chevron-and-dot mark: a ring with a small triangle flag, flat on the ground.
	var ring := MeshInstance3D.new()
	ring.name = "Mark"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.3
	torus.rings = 32
	torus.ring_segments = 4
	ring.mesh = torus
	ring.scale = Vector3(1.0, 0.04, 1.0)
	ring.position = Vector3(0.0, 0.004, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	ring.material_override = mat
	add_child(ring)
	var pole := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.02
	stick.bottom_radius = 0.02
	stick.height = 0.6
	pole.mesh = stick
	pole.position = Vector3(0.3, 0.3, 0.0)
	pole.material_override = mat
	add_child(pole)
	var flag := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.18, 0.015)
	flag.mesh = box
	flag.position = Vector3(0.45, 0.5, 0.0)
	flag.material_override = mat
	add_child(flag)
