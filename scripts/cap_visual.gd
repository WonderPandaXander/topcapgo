class_name CapVisual
extends MeshInstance3D
## Crown cap mesh built in code, lying **open side up** like a little cup: painted crimped skirt on the
## outside, a liner on the inside floor, and a glossy slice of cut fruit sitting in it (kiwi, lemon...).
## Godot front faces are clockwise.

@export var crimp_count: int = 21
@export var crimp_depth: float = 0.1  ## fraction of radius
@export var skirt_flare: float = 0.06  ## fraction of radius the skirt flares out at the open rim
@export var plate_inset: float = 0.86  ## fraction of radius where the flat plate (now the bottom) ends
@export var wall_thickness: float = 0.06  ## fraction of radius
@export var plate_thickness: float = 0.2  ## fraction of height; the inside floor sits this far above the bottom
@export var coin_radius: float = 0.8  ## fraction of radius: the fruit slice
@export var coin_thickness: float = 0.55  ## fraction of height at the slice's edge: a thick slice, raised up in the cap
@export var slice_bulge: float = 0.22  ## fraction of height the juicy slice domes up in the middle

var _paint_mat: StandardMaterial3D
var _inner_mat: StandardMaterial3D
var _liner_mat: StandardMaterial3D
var _coin_mat: StandardMaterial3D


func build(radius: float, height: float) -> void:
	_paint_mat = StandardMaterial3D.new()
	_paint_mat.metallic = 0.75
	_paint_mat.roughness = 0.3
	_inner_mat = StandardMaterial3D.new()
	_inner_mat.albedo_color = Color(0.72, 0.72, 0.75)
	_inner_mat.metallic = 0.9
	_inner_mat.roughness = 0.35
	_liner_mat = StandardMaterial3D.new()
	_liner_mat.albedo_color = Color(0.82, 0.8, 0.74)
	_liner_mat.roughness = 0.8
	_coin_mat = StandardMaterial3D.new()
	_coin_mat.albedo_texture = FruitTextures.texture(FruitTextures.Fruit.LEMON)
	_coin_mat.roughness = 0.12
	_coin_mat.metallic_specular = 0.9
	_coin_mat.clearcoat_enabled = true
	_coin_mat.clearcoat = 1.0
	_coin_mat.clearcoat_roughness = 0.05

	var bottom_y := -height * 0.5
	var top_y := height * 0.5
	var shoulder_y := bottom_y + height * 0.2
	var floor_y := bottom_y + height * plate_thickness
	var segs := crimp_count * 2
	var mesh := ArrayMesh.new()

	# Surface 0, paint: outer plate (bottom, facing down), shoulder and crimped skirt flaring up to the rim, rim top.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_plate := radius * plate_inset
	for i in segs:
		var a0 := _angle(i, segs)
		var a1 := _angle(i + 1, segs)
		var r0 := _crimp(radius, i)
		var r1 := _crimp(radius, i + 1)
		var p0 := _ring(a0, r_plate, bottom_y)
		var p1 := _ring(a1, r_plate, bottom_y)
		var s0 := _ring(a0, r0, shoulder_y)
		var s1 := _ring(a1, r1, shoulder_y)
		var t0 := _ring(a0, r0 * (1.0 + skirt_flare), top_y)
		var t1 := _ring(a1, r1 * (1.0 + skirt_flare), top_y)
		var in0 := _ring(a0, r0 * (1.0 + skirt_flare) - radius * wall_thickness, top_y)
		var in1 := _ring(a1, r1 * (1.0 + skirt_flare) - radius * wall_thickness, top_y)
		# Plate underside (faces down).
		_tri(st, Vector3(0.0, bottom_y, 0.0), p1, p0)
		# Outer walls (seen from outside): upper pair first.
		_quad(st, s1, s0, p0, p1)
		_quad(st, t1, t0, s0, s1)
		# Rim (faces up): inner -> outer ring.
		_tri(st, in0, t0, t1)
		_tri(st, in0, t1, in1)
	st.generate_normals()
	st.commit(mesh)

	# Surface 1, bare metal inside wall (seen from the centre).
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var a0 := _angle(i, segs)
		var a1 := _angle(i + 1, segs)
		var w := radius * wall_thickness
		var u0 := _ring(a0, _crimp(radius, i) * (1.0 + skirt_flare) - w, top_y)
		var u1 := _ring(a1, _crimp(radius, i + 1) * (1.0 + skirt_flare) - w, top_y)
		var l0 := _ring(a0, _crimp(radius, i) - w, floor_y)
		var l1 := _ring(a1, _crimp(radius, i + 1) - w, floor_y)
		_quad(st, u0, u1, l1, l0)
	st.generate_normals()
	st.commit(mesh)

	# Surface 2, liner on the inside floor (faces up).
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var a0 := _angle(i, segs)
		var a1 := _angle(i + 1, segs)
		var w := radius * wall_thickness
		st.set_normal(Vector3.UP)
		_tri(st, Vector3(0.0, floor_y, 0.0), _ring(a0, _crimp(radius, i) - w, floor_y), _ring(a1, _crimp(radius, i + 1) - w, floor_y))
	st.commit(mesh)

	# Surface 3, the fruit slice: a juicy disc lying on the liner, domed a little, fruit texture on top.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cr := radius * coin_radius
	var c_bot := floor_y + 0.001
	var c_top := floor_y + height * coin_thickness
	var bulge := height * slice_bulge
	var coin_segs := 40
	var rings := 6
	for k in rings:
		var f0 := float(k) / rings
		var f1 := float(k + 1) / rings
		for i in coin_segs:
			var a0 := _angle(i, coin_segs)
			var a1 := _angle(i + 1, coin_segs)
			var q := [_slice_point(a0, f1, cr, c_top, bulge), _slice_point(a1, f1, cr, c_top, bulge),
					_slice_point(a1, f0, cr, c_top, bulge), _slice_point(a0, f0, cr, c_top, bulge)]
			for v: Vector3 in [q[3], q[0], q[1], q[3], q[1], q[2]]:
				st.set_uv(Vector2(v.x / cr * 0.5 + 0.5, v.z / cr * 0.5 + 0.5))
				st.add_vertex(v)
	for i in coin_segs:
		var a0 := _angle(i, coin_segs)
		var a1 := _angle(i + 1, coin_segs)
		var rind_uv := Vector2(cos(a0), sin(a0)) * 0.49 + Vector2(0.5, 0.5)
		for v: Vector3 in [_ring(a1, cr, c_top), _ring(a0, cr, c_top), _ring(a0, cr, c_bot), _ring(a1, cr, c_top), _ring(a0, cr, c_bot), _ring(a1, cr, c_bot)]:
			st.set_uv(rind_uv)
			st.add_vertex(v)
	st.generate_normals()
	st.commit(mesh)

	mesh.surface_set_material(0, _paint_mat)
	mesh.surface_set_material(1, _inner_mat)
	mesh.surface_set_material(2, _liner_mat)
	mesh.surface_set_material(3, _coin_mat)
	self.mesh = mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func set_colors(paint: Color, _coin: Color = Color.WHITE) -> void:
	if _paint_mat == null:
		return
	_paint_mat.albedo_color = paint


func set_fruit(fruit: FruitTextures.Fruit) -> void:
	if _coin_mat != null:
		_coin_mat.albedo_texture = FruitTextures.texture(fruit)


func _slice_point(a: float, f: float, cr: float, top: float, bulge: float) -> Vector3:
	return _ring(a, cr * f, top + bulge * (1.0 - f * f))


func _angle(i: int, segs: int) -> float:
	return TAU * float(i) / float(segs)


func _crimp(radius: float, i: int) -> float:
	return radius * (1.0 if i % 2 == 0 else 1.0 - crimp_depth)


func _ring(a: float, r: float, y: float) -> Vector3:
	return Vector3(cos(a) * r, y, sin(a) * r)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


# Quad from four corners listed clockwise when seen from the front.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)
