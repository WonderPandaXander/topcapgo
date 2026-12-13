extends Node3D
## Close-up of every cap fruit, for checking the look. Needs a window (not --headless):
##   $GODOT --path . res://tests/cap_gallery.tscn     (saves tests/results/cap-gallery.png)
const RADIUS := 0.25
const HEIGHT := 0.08


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("7a2e2a")
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.95)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var colors := [Color("ffd04d"), Color("62e6cf"), Color("ffa489"), Color("c8adff"), Color("ff6b6b")]
	for i in 5:
		var cap := CapVisual.new()
		add_child(cap)
		cap.build(RADIUS, HEIGHT)
		cap.set_colors(colors[i])
		cap.set_fruit(i as FruitTextures.Fruit)
		cap.position = Vector3((i - 2) * 0.62, 0, 0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.55, 1.35)
	cam.look_at(Vector3(0, 0, 0.05))
	cam.fov = 50
	cam.make_current()
	for f in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/results/cap-gallery.png")
	print("CAP GALLERY saved")
	get_tree().quit()
