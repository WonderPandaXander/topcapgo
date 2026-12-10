extends Node3D
## Paint on the ground only. All collisions belong to Yard.
const CHALK := Color("fff0cb")
const GOLD := Color("ffcb51")


func _ready() -> void:
	var paint := ImmediateMesh.new()
	paint.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for mark in [
		Vector2(-5.1, 0.5), Vector2(-3.1, 0.5), Vector2(-4.4, 5.7),
		Vector2(1.8, 5.95), Vector2(6.95, -1.2), Vector2(5.25, -4.65)
	]:
		var direction := Vector2.RIGHT
		if mark.x > 6.0:
			direction = Vector2.UP
		elif mark.x > 0 and mark.y > 0:
			direction = Vector2(1, -0.25).normalized()
		for offset in [-0.25, 0.0]:
			var tip: Vector2 = mark + direction * offset
			for side in [-1, 1]:
				var tail := tip - direction * 0.24 + direction.orthogonal() * 0.23 * float(side)
				_stripe(paint, tail, tip, 0.065, CHALK)
	var cup := get_node("../Hole") as Hole
	var centre := Vector2(cup.position.x, cup.position.z)
	for i in 36:
		var dir := Vector2.from_angle(TAU * i / 36.0)
		_stripe(paint, centre + dir * 0.65, centre + dir * (0.84 if i % 3 == 0 else 0.74), 0.055, GOLD)
	paint.surface_end()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var marks := MeshInstance3D.new()
	marks.mesh = paint
	marks.material_override = material
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marks)


func _stripe(mesh: ImmediateMesh, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var half := (b - a).normalized().orthogonal() * width * 0.5
	mesh.surface_set_color(color)
	for p in [a - half, a + half, b + half, b + half, b - half, a - half]:
		mesh.surface_add_vertex(Vector3(p.x, 0.011, p.y))
