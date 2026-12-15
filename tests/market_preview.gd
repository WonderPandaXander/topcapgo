extends Node
## Run this scene with F6 in Godot to record the game, including a staged chase.
const Match := preload("res://scripts/back_gate_match.gd")
var game: Match

func _ready() -> void:
	get_window().size = Vector2i(1560,720)
	game = preload("res://scenes/course_match.tscn").instantiate()
	add_child(game)
	await _frame("opening")
	game._toggle_map()
	await _frame("map")
	game._toggle_map()
	for i in 4:
		game._waiting[i] = false
		var cap := game.caps[i]
		cap.freeze = false
		cap.collision_layer = 2
		cap.collision_mask = 3
		cap.reset_to([Vector3(26.5,0,4.5), Vector3(29.4,0,6.2), Vector3(29.3,0,11), Vector3(15.1,0,0)][i])
		game.rules.shots[i] = 6+i
	game.rules.killer = 0
	game._focus_player()
	game.camera.zoom = 0.38
	await get_tree().create_timer(2.9).timeout
	await _frame("hunt")
	game.rules.killer = -1
	game.caps[0].reset_to(Vector3(33,0,-0.5))
	game._focus_player()
	await _frame("green")
	get_tree().quit()

func _frame(label: String) -> void:
	for i in 15: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var screenshot := get_viewport().get_texture().get_image()
	var result := screenshot.save_png("res://tests/results/market-"+label+".png")
	print("Market Day ", label, " ", error_string(result))
