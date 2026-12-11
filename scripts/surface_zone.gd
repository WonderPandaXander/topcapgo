class_name SurfaceZone
extends Area3D
## A rectangular patch of floor with its own grip (rough concrete, sand, out-of-bounds gravel).
## It adds its SurfaceType damping to any cap on it. Place the node on the floor; size is X by Z.

@export var surface: SurfaceType
@export var size: Vector2 = Vector2(3.0, 2.0)
## Draw the patch (the yard's out-of-bounds apron draws its own ground instead).
@export var draw_patch: bool = true
## World units per texture repeat.
@export var texture_tile: float = 4.0
## Courses: zones overlap (a sand patch on a dirt road on the out-of-bounds verge). With `replace_lower` on, the
## highest-priority zone under the cap is the only one that counts. Off (yards): zones add up, as in M2.
@export var replace_lower: bool = false


func build(visuals: bool) -> void:
	collision_layer = 0
	collision_mask = 2  # caps
	monitorable = false
	var mode := Area3D.SPACE_OVERRIDE_COMBINE_REPLACE if replace_lower else Area3D.SPACE_OVERRIDE_COMBINE
	linear_damp_space_override = mode
	angular_damp_space_override = mode
	linear_damp = surface.extra_linear_damp
	angular_damp = surface.extra_angular_damp
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	# Tall enough to hold a cap sitting on the floor, but not one down in the hole's pit.
	shape.size = Vector3(size.x, 0.3, size.y)
	col.shape = shape
	col.position = Vector3(0.0, 0.13, 0.0)
	add_child(col)
	if visuals and draw_patch:
		var mi := MeshInstance3D.new()
		mi.name = "Patch"
		var plane := PlaneMesh.new()
		plane.size = size
		mi.mesh = plane
		mi.position = Vector3(0.0, 0.004, 0.0)
		mi.material_override = ProceduralTextures.surface_material(surface, texture_tile)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## True if a world point (a cap's centre) is over this patch.
func covers(world_point: Vector3) -> bool:
	var p := to_local(world_point)
	return absf(p.x) <= size.x * 0.5 and absf(p.z) <= size.y * 0.5
