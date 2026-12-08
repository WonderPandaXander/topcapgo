class_name CapVisual
extends MeshInstance3D
## Crown cap mesh built in code: coloured top, crimped (zig-zag) metallic skirt, dark underside.

@export var crimp_count: int = 21
@export var crimp_depth: float = 0.1  ## fraction of radius
@export var skirt_flare: float = 0.06  ## fraction of radius the skirt flares out at the bottom
@export var top_inset: float = 0.86  ## fraction of radius where the flat top ends

var _top_mat: StandardMaterial3D
var _skirt_mat: StandardMaterial3D
var _inner_mat: StandardMaterial3D


func build(radius: float, height: float) -> void:
	_top_mat = StandardMaterial3D.new()
	_top_mat.metallic = 0.35
	_top_mat.roughness = 0.35
	_skirt_mat = StandardMaterial3D.new()
	_skirt_mat.metallic = 0.85
	_skirt_mat.roughness = 0.3
	_inner_mat = StandardMaterial3D.new()
	_inner_mat.albedo_color = Color(0.55, 0.55, 0.58)
	_inner_mat.metallic = 0.9
	_inner_mat.roughness = 0.45
	_inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var top_y := height * 0.5
	var bottom_y := -height * 0.5
	var shoulder_y := top_y - height * 0.2
	var mesh := ArrayMesh.new()
	var segs := crimp_count * 2

	# Flat top disc (colour).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_top := radius * top_inset
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(0.0, top_y, 0.0))
		st.add_vertex(Vector3(cos(a0) * r_top, top_y, sin(a0) * r_top))
		st.add_vertex(Vector3(cos(a1) * r_top, top_y, sin(a1) * r_top))
	st.commit(mesh)

	# Shoulder + crimped skirt (metallic, flat-shaded so the crimps catch light).
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var r0 := radius * (1.0 if i % 2 == 0 else 1.0 - crimp_depth)
		var r1 := radius * (1.0 if (i + 1) % 2 == 0 else 1.0 - crimp_depth)
		var rb0 := r0 * (1.0 + skirt_flare)
		var rb1 := r1 * (1.0 + skirt_flare)
		var t0 := Vector3(cos(a0) * r_top, top_y, sin(a0) * r_top)
		var t1 := Vector3(cos(a1) * r_top, top_y, sin(a1) * r_top)
		var s0 := Vector3(cos(a0) * r0, shoulder_y, sin(a0) * r0)
		var s1 := Vector3(cos(a1) * r1, shoulder_y, sin(a1) * r1)
		var b0 := Vector3(cos(a0) * rb0, bottom_y, sin(a0) * rb0)
		var b1 := Vector3(cos(a1) * rb1, bottom_y, sin(a1) * rb1)
		_quad(st, t1, t0, s0, s1)
		_quad(st, s1, s0, b0, b1)
	st.generate_normals()
	st.commit(mesh)

	# Underside / inside (seen when the cap is hit hard or from low angles).
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner_y := bottom_y + height * 0.15
	var r_in := radius * (1.0 - crimp_depth)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		st.set_normal(Vector3.DOWN)
		st.add_vertex(Vector3(0.0, inner_y, 0.0))
		st.add_vertex(Vector3(cos(a1) * r_in, inner_y, sin(a1) * r_in))
		st.add_vertex(Vector3(cos(a0) * r_in, inner_y, sin(a0) * r_in))
	st.commit(mesh)

	mesh.surface_set_material(0, _top_mat)
	mesh.surface_set_material(1, _skirt_mat)
	mesh.surface_set_material(2, _inner_mat)
	self.mesh = mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func set_color(color: Color) -> void:
	if _top_mat == null:
		return
	_top_mat.albedo_color = color
	_skirt_mat.albedo_color = color.lerp(Color(0.8, 0.8, 0.82), 0.35)


# Quad from four corners listed clockwise when seen from the front (Godot's front-face winding).
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)
