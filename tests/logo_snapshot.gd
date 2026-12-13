extends Node
## Renders the TOP CAP GO logo (scripts/logo_art.gd) off screen and saves art/topcapgo-logo.png (1024 px,
## see-through background) and tests/results/logo-on-dark.png (on the HUD's dark colour, to check it reads there).
##   $GODOT --path . res://tests/logo_snapshot.tscn
const SIDE := 1024


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art"))
	(await _render(Color(0, 0, 0, 0))).save_png("res://art/topcapgo-logo.png")
	(await _render(Color(0.08, 0.17, 0.2))).save_png("res://tests/results/logo-on-dark.png")
	print("LOGO saved")
	get_tree().quit()


func _render(background: Color) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIDE, SIDE)
	vp.transparent_bg = background.a == 0.0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	if background.a > 0.0:
		var back := ColorRect.new()
		back.color = background
		back.size = Vector2(SIDE, SIDE)
		vp.add_child(back)
	var logo := LogoArt.new()
	logo.size = Vector2(SIDE, SIDE)
	vp.add_child(logo)
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	vp.queue_free()
	return image
