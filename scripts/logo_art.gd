class_name LogoArt
extends Control
## The TOP CAP GO logo, drawn in code: a crown bottle cap seen from above (crimped edge, glossy rim, a fruit-slice
## face like the caps in the game), the words on it, speed lines where it was flicked from, and GO!.
## Fills the control's square; use it on a title screen or render it to a PNG (tests/logo_snapshot.tscn).

@export var teeth: int = 21
@export var crimp_depth: float = 0.055
@export var cap_color: Color = Color(0.98, 0.76, 0.16)
@export var crimp_shadow: Color = Color(0.78, 0.5, 0.08)
@export var face_color: Color = Color(0.11, 0.2, 0.33)
@export var ring_color: Color = Color(1.0, 0.92, 0.6)
@export var word_color: Color = Color(1.0, 0.98, 0.92)
@export var go_color: Color = Color(0.98, 0.36, 0.3)
@export var streak_color: Color = Color(0.25, 0.8, 0.78)
@export var outline_color: Color = Color(0.07, 0.11, 0.18)


func _draw() -> void:
	var side := minf(size.x, size.y)
	var origin := (size - Vector2(side, side)) * 0.5
	var c := origin + Vector2(side * 0.47, side * 0.43)
	var r := side * 0.34
	var font := ThemeDB.fallback_font

	# Speed lines trailing off the lower left, where it was flicked from: tapered, thick at the cap end.
	var back := Vector2(-0.87, 0.5)
	var across := Vector2(-back.y, back.x)
	for k in 3:
		var a := deg_to_rad(128.0 + 22.0 * k)
		var start := c + Vector2(cos(a), sin(a)) * r * 1.12
		var length := side * (0.2 - 0.04 * absf(k - 1.0))
		var w := side * 0.024
		var tail := start + back * length
		var col := streak_color
		col.a = 0.95 - 0.2 * absf(k - 1.0)
		draw_colored_polygon(PackedVector2Array([start + across * w, tail + across * w * 0.15, tail - across * w * 0.15,
				start - across * w]), col)
		draw_circle(start, w, col)

	# Drop shadow, then the crimped edge (a scalloped ring of teeth), then the glossy top.
	draw_colored_polygon(_crimp(c + Vector2(side * 0.015, side * 0.025), r * 1.02), Color(0, 0, 0, 0.28))
	draw_colored_polygon(_crimp(c, r * 1.02), crimp_shadow)
	draw_colored_polygon(_crimp(c, r * 0.985), cap_color)
	for i in teeth:
		# A light glint on each tooth's left flank.
		var a := TAU * (float(i) + 0.15) / teeth - PI * 0.5
		var p := c + Vector2(cos(a), sin(a)) * r * 0.93
		draw_circle(p, side * 0.008, Color(1, 1, 1, 0.55))
	draw_circle(c, r * 0.83, crimp_shadow)
	draw_circle(c, r * 0.8, cap_color.lightened(0.12))
	# The face: dark disc with a fruit-slice rim (segments like the lemon in the game) behind the words.
	draw_circle(c, r * 0.7, ring_color)
	draw_circle(c, r * 0.66, face_color)
	for i in 10:
		var a0 := TAU * float(i) / 10.0
		var a1 := a0 + TAU / 10.0 * 0.82
		var seg := PackedVector2Array([c + Vector2(cos(a0), sin(a0)) * r * 0.2, c + Vector2(cos(a0), sin(a0)) * r * 0.62])
		for j in 6:
			var a := lerpf(a0, a1, float(j + 1) / 6.0)
			seg.append(c + Vector2(cos(a), sin(a)) * r * 0.62)
		seg.append(c + Vector2(cos(a1), sin(a1)) * r * 0.2)
		var tint := face_color.lightened(0.07 if i % 2 == 0 else 0.03)
		draw_colored_polygon(seg, tint)
	# Gloss: a soft highlight across the upper left.
	var gloss := PackedVector2Array()
	for i in 25:
		var a := lerpf(PI * 1.05, PI * 1.6, float(i) / 24.0)
		gloss.append(c + Vector2(cos(a), sin(a)) * r * 0.77)
	for i in 25:
		var a := lerpf(PI * 1.6, PI * 1.05, float(i) / 24.0)
		gloss.append(c + Vector2(cos(a), sin(a)) * r * 0.6 + Vector2(r * 0.04, r * 0.06))
	draw_colored_polygon(gloss, Color(1, 1, 1, 0.22))

	# The words: TOP small on top, CAP big across the middle.
	_word(font, "TOP", c + Vector2(0, -r * 0.3), int(side * 0.1), word_color, 0.0)
	_word(font, "CAP", c + Vector2(0, r * 0.17), int(side * 0.2), cap_color.lightened(0.1), 0.0)
	# GO! bursting out of the streak, tilted up like a cap taking off.
	_word(font, "GO!", origin + Vector2(side * 0.77, side * 0.84), int(side * 0.19), go_color, -0.2)


func _crimp(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := teeth * 12
	for i in n:
		var a := TAU * float(i) / n - PI * 0.5
		var wave := 0.5 + 0.5 * cos(a * teeth + PI * 0.5)
		pts.append(c + Vector2(cos(a), sin(a)) * r * (1.0 - crimp_depth * wave * wave))
	return pts


func _word(font: Font, text: String, centre: Vector2, font_size: int, color: Color, tilt: float) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var ascent := font.get_ascent(font_size)
	draw_set_transform(centre, tilt, Vector2.ONE)
	var at := Vector2(-w * 0.5, ascent * 0.36)
	var outline := maxi(4, font_size / 7)
	draw_string_outline(font, at + Vector2(0, font_size * 0.06), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline + 2, Color(0, 0, 0, 0.3))
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, outline_color)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
