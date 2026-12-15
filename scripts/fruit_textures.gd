class_name FruitTextures
extends RefCounted
## Cut-fruit slices painted in code for the inside of the caps. Cached, one image per fruit.
enum Fruit { LEMON, KIWI, WATERMELON, ORANGE, BANANA }

const SIZE := 192

static var _cache: Dictionary = {}


static func texture(fruit: Fruit) -> ImageTexture:
	if _cache.has(fruit):
		return _cache[fruit]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + int(fruit)
	var seeds := _seed_spots(fruit, rng)
	for yy in SIZE:
		for xx in SIZE:
			var p := (Vector2(xx, yy) + Vector2(0.5, 0.5)) / SIZE * 2.0 - Vector2.ONE
			if p.length_squared() > 1.0:
				img.set_pixel(xx, yy, Color.TRANSPARENT)
				continue
			var c := _paint(fruit, p.length(), atan2(p.y, p.x), p, seeds)
			# A little juicy speckle.
			c = c.lightened(rng.randf() * 0.06) if rng.randf() < 0.5 else c.darkened(rng.randf() * 0.05)
			img.set_pixel(xx, yy, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[fruit] = tex
	return tex


static func _seed_spots(fruit: Fruit, rng: RandomNumberGenerator) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	match fruit:
		Fruit.KIWI:
			for i in 46:
				var a := TAU * i / 46.0 + rng.randf_range(-0.04, 0.04)
				spots.append(Vector2.from_angle(a) * rng.randf_range(0.33, 0.43))
		Fruit.WATERMELON:
			for i in 11:
				var a := TAU * i / 11.0 + rng.randf_range(-0.1, 0.1)
				spots.append(Vector2.from_angle(a) * rng.randf_range(0.5, 0.62))
		Fruit.BANANA:
			for i in 9:
				var a := TAU * i / 9.0
				spots.append(Vector2.from_angle(a) * 0.16)
	return spots


## Angular distance (0..0.5 of a wedge) to the nearest boundary between `count` wedges.
static func _wedge_edge(angle: float, count: int) -> float:
	var f := fposmod(angle / TAU * count, 1.0)
	return minf(f, 1.0 - f)


static func _paint(fruit: Fruit, r: float, a: float, p: Vector2, seeds: Array[Vector2]) -> Color:
	match fruit:
		Fruit.KIWI:
			if r > 0.96:
				return Color("6b4a2b")
			for s in seeds:
				var d := (p - s).rotated(-s.angle())
				if Vector2(d.x * 0.6, d.y * 1.4).length() < 0.028:
					return Color("1a120c")
			if r < 0.2:
				return Color("f3f0c8").lerp(Color("dfe7a6"), r / 0.2)
			var rays := 0.04 * sin(a * 60.0)
			return Color("9ccc3b").lerp(Color("5f9a1e"), clampf((r - 0.2) / 0.76 + rays, 0.0, 1.0))
		Fruit.LEMON, Fruit.ORANGE:
			var lemon := fruit == Fruit.LEMON
			if r > 0.95:
				return Color("e8c000") if lemon else Color("f08a12")
			if r > 0.87:
				return Color("fbf6dc")
			if r < 0.07:
				return Color("fbf6dc")
			var wedges := 9 if lemon else 10
			if _wedge_edge(a, wedges) * TAU / wedges * r < 0.018:
				return Color("fff8e0")
			var flesh := Color("ffe02e") if lemon else Color("ffab3a")
			var deep := Color("f2bf00") if lemon else Color("f2861b")
			# Juice cells: fine radial streaks.
			return flesh.lerp(deep, clampf(0.5 + 0.5 * sin(a * 90.0 + r * 40.0) * 0.6 + r * 0.3, 0.0, 1.0))
		Fruit.WATERMELON:
			if r > 0.95:
				return Color("2f6b25")
			if r > 0.89:
				return Color("9fd16a")
			if r > 0.84:
				return Color("f4f1d4")
			for s in seeds:
				var d := (p - s).rotated(-s.angle())
				if Vector2(d.x * 0.7, d.y * 1.2).length() < 0.045:
					return Color("1c140f")
			return Color("ff4e5c").lerp(Color("e8283c"), clampf(r / 0.84, 0.0, 1.0))
		Fruit.BANANA:
			if r > 0.96:
				return Color("e9d98a")
			var star := absf(sin(a * 1.5)) * 0.1
			if r < 0.06 + star * 0.6:
				return Color("b99a5c")
			for s in seeds:
				if p.distance_to(s) < 0.025:
					return Color("6e5230")
			return Color("fbf3d2").lerp(Color("f1e3a8"), r)
	return Color.WHITE
