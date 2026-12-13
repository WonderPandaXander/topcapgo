class_name ProceduralTextures
extends RefCounted
## Seamless grain textures made in code (no image files). Cached per look so each is generated once.

const SIZE := 256

static var _cache: Dictionary = {}


## Grey-ish grain around white (tint it with albedo_color), with optional hairline cracks.
static func grain(strength: float, frequency: float, seed_value: int, crack_count: int) -> ImageTexture:
	var key := "%.3f|%.3f|%d|%d" % [strength, frequency, seed_value, crack_count]
	if _cache.has(key):
		return _cache[key]
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = 5
	var img := noise.get_seamless_image(SIZE, SIZE)
	img.convert(Image.FORMAT_RGB8)
	for yy in SIZE:
		for xx in SIZE:
			var g := 1.0 - strength * 0.5 + (img.get_pixel(xx, yy).r - 0.5) * strength
			img.set_pixel(xx, yy, Color(g, g, g))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for crack in crack_count:
		var p := Vector2(rng.randf() * SIZE, rng.randf() * SIZE)
		var heading := rng.randf() * TAU
		for i in rng.randi_range(40, 110):
			heading += rng.randf_range(-0.35, 0.35)
			p += Vector2(cos(heading), sin(heading)) * 1.5
			var ix := posmod(int(p.x), SIZE)
			var iy := posmod(int(p.y), SIZE)
			img.set_pixel(ix, iy, img.get_pixel(ix, iy).darkened(0.35))
			if rng.randf() < 0.01:
				heading += rng.randf_range(-1.2, 1.2)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func surface_material(surface: SurfaceType, world_per_repeat: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = grain(surface.grain, surface.grain_frequency, surface.grain_seed, surface.cracks)
	mat.albedo_color = surface.color
	mat.roughness = surface.roughness
	mat.texture_repeat = true
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / world_per_repeat
	return mat
