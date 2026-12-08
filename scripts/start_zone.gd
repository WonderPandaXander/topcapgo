class_name StartZone
extends Marker3D
## A painted start spot. The cap is placed at this node's position at the start of a run.

@export var number: int = 1
@export var radius: float = 0.5
@export var color: Color = Color(0.95, 0.93, 0.85)


func build_visual() -> void:
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.05
	torus.outer_radius = radius
	torus.rings = 48
	torus.ring_segments = 4
	ring.mesh = torus
	ring.scale = Vector3(1.0, 0.04, 1.0)
	ring.position = Vector3(0.0, 0.004, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var label := Label3D.new()
	label.name = "Number"
	label.text = str(number)
	label.font_size = 96
	label.pixel_size = 0.004
	label.modulate = Color(color, 0.9)
	label.outline_size = 0
	label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	label.position = Vector3(0.0, 0.006, radius + 0.28)
	add_child(label)
