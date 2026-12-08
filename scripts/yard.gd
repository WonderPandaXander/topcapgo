class_name Yard
extends Node3D
## M1 yard: a thick concrete floor box, low perimeter walls and one wall across part of the yard.
## The floor's top surface is at local y = 0. Everything is built in code.

@export var size: Vector2 = Vector2(14.0, 8.0)  ## X by Z, inner play area
@export var floor_thickness: float = 1.0
@export var floor_friction: float = 1.0
@export var floor_bounce: float = 0.0

@export_group("Walls")
@export var perimeter_height: float = 0.35
@export var wall_thickness: float = 0.3
@export var wall_bounce: float = 0.33
@export var wall_friction: float = 0.4
## Interior wall: centre (on the floor) and size.
@export var inner_wall_center: Vector3 = Vector3(2.0, 0.0, -1.5)
@export var inner_wall_size: Vector3 = Vector3(0.3, 0.6, 5.0)

@export_group("Look")
@export var build_visuals: bool = true
@export var concrete_color: Color = Color(0.56, 0.55, 0.53)
@export var wall_color: Color = Color(0.62, 0.48, 0.40)
@export var texture_tile: float = 4.0  ## world units per texture repeat
@export var texture_seed: int = 7

static var _concrete_texture: ImageTexture


func _ready() -> void:
	_build()


func _build() -> void:
	var floor_mat := PhysicsMaterial.new()
	floor_mat.friction = floor_friction
	floor_mat.bounce = floor_bounce
	var wall_mat := PhysicsMaterial.new()
	wall_mat.friction = wall_friction
	wall_mat.bounce = wall_bounce

	var floor_size := Vector3(size.x + wall_thickness * 2.0, floor_thickness, size.y + wall_thickness * 2.0)
	_add_box("Floor", Vector3(0.0, -floor_thickness * 0.5, 0.0), floor_size, floor_mat, null)
	if build_visuals:
		_add_floor_visual()

	var look: Material = _wall_material(wall_color.lightened(0.1)) if build_visuals else null
	var hx := size.x * 0.5 + wall_thickness * 0.5
	var hz := size.y * 0.5 + wall_thickness * 0.5
	var long_wall := Vector3(size.x + wall_thickness * 2.0, perimeter_height, wall_thickness)
	var short_wall := Vector3(wall_thickness, perimeter_height, size.y)
	var y := perimeter_height * 0.5
	_add_box("WallNorth", Vector3(0.0, y, -hz), long_wall, wall_mat, look)
	_add_box("WallSouth", Vector3(0.0, y, hz), long_wall, wall_mat, look)
	_add_box("WallWest", Vector3(-hx, y, 0.0), short_wall, wall_mat, look)
	_add_box("WallEast", Vector3(hx, y, 0.0), short_wall, wall_mat, look)

	var inner_look: Material = _wall_material(wall_color) if build_visuals else null
	_add_box("InnerWall", inner_wall_center + Vector3(0.0, inner_wall_size.y * 0.5, 0.0), inner_wall_size, wall_mat, inner_look)


## True if a local point is inside the playable area (with optional padding).
func contains_local(p: Vector3, pad: float = 0.0) -> bool:
	return absf(p.x) <= size.x * 0.5 - pad and absf(p.z) <= size.y * 0.5 - pad and p.y > -0.2


func _add_box(node_name: String, center: Vector3, box_size: Vector3, phys: PhysicsMaterial, look: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.physics_material_override = phys
	body.position = center
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)
	if look != null:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = box_size
		mi.mesh = box
		mi.material_override = look
		body.add_child(mi)
	add_child(body)
	return body


func _add_floor_visual() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_concrete_texture()
	mat.albedo_color = concrete_color
	mat.roughness = 0.92
	mat.texture_repeat = true
	mat.uv1_scale = Vector3(size.x / texture_tile, size.y / texture_tile, 1.0)
	var plane := PlaneMesh.new()
	plane.size = size
	var mi := MeshInstance3D.new()
	mi.name = "FloorSurface"
	mi.mesh = plane
	mi.material_override = mat
	add_child(mi)

	# Body of the slab under the walls, just below the surface so it never z-fights.
	var base := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x + wall_thickness * 2.0, floor_thickness, size.y + wall_thickness * 2.0)
	base.mesh = box
	base.position = Vector3(0.0, -floor_thickness * 0.5 - 0.005, 0.0)
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = concrete_color.darkened(0.35)
	base.material_override = base_mat
	add_child(base)


func _wall_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_concrete_texture()
	mat.albedo_color = color
	mat.roughness = 0.95
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE / texture_tile
	return mat


## Seamless grey noise with a few hairline cracks. Generated once and shared.
func _get_concrete_texture() -> ImageTexture:
	if _concrete_texture != null:
		return _concrete_texture
	var px := 512
	var noise := FastNoiseLite.new()
	noise.seed = texture_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.02
	noise.fractal_octaves = 5
	var img := noise.get_seamless_image(px, px)
	img.convert(Image.FORMAT_RGB8)
	# Squash the noise to a subtle +-8% variation around white (albedo_color tints it).
	for yy in px:
		for xx in px:
			var v := img.get_pixel(xx, yy).r
			var g := 0.92 + (v - 0.5) * 0.16
			img.set_pixel(xx, yy, Color(g, g, g))
	var rng := RandomNumberGenerator.new()
	rng.seed = texture_seed
	for crack in 5:
		var p := Vector2(rng.randf() * px, rng.randf() * px)
		var heading := rng.randf() * TAU
		var steps := rng.randi_range(80, 220)
		for i in steps:
			heading += rng.randf_range(-0.35, 0.35)
			p += Vector2(cos(heading), sin(heading)) * 1.5
			var ix := posmod(int(p.x), px)
			var iy := posmod(int(p.y), px)
			var c := img.get_pixel(ix, iy)
			img.set_pixel(ix, iy, c.darkened(0.35))
			# Branch now and then.
			if rng.randf() < 0.01:
				heading += rng.randf_range(-1.2, 1.2)
	_concrete_texture = ImageTexture.create_from_image(img)
	return _concrete_texture
