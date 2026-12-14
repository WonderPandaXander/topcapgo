extends Node
## Runs the actual match scene, including physics and the pass-and-play handoff.
const Match := preload("res://scripts/back_gate_match.gd")
var game: Match
var failures := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_window().size = Vector2i(1280, 720)
	game = preload("res://scenes/back_gate_match.tscn").instantiate()
	add_child(game)
	await _ticks(10)
	var hud := game.hud
	var rules := game.rules
	var caps := game.caps
	_check(caps.size() == 4 and rules.active == 0 and hud.meter.enabled, "four starts, P1 ready")
	for cap in caps:
		var point := game.camera.unproject_position(cap.position)
		_check(hud.get_rect().has_point(point) and not hud.meter.get_global_rect().has_point(point), "starting cap in view")
	if DisplayServer.get_name() == "headless":
		get_window().size = Vector2i(1560, 720)
		await _ticks(4)
		_check(hud.size.x == 1560 and not hud._roster_box.get_global_rect().intersects(hud._map.get_global_rect()), "wide landscape HUD")
	await _snapshot("start")
	var heading := game.camera.get_heading()
	var clear := game.flick._reach_to_wall(heading, 9.0)
	var clip_direction := (Vector3(-4, 0, 0.01) - Vector3(-10, 0, 1)).normalized()
	var clipped := game.flick._reach_to_wall(clip_direction, 9.0)
	_check(clear > 8.5 and clipped < 6.1, "guide accounts for the rim at a tight gate")
	hud.map_pressed.emit()
	await _ticks(3)
	_check(game.overview.current and not hud.meter.enabled, "map locks input")
	await _snapshot("map")
	hud.map_pressed.emit()
	_check(game.camera.current and game.camera.get_heading() == heading, "map keeps aim")
	var pos := caps[0].position
	hud.swap_pressed.emit()
	_check(caps[0].mass > caps[1].mass and caps[0].position == pos, "swap keeps position")
	hud.swap_pressed.emit()

	# Use actual GUI events for the first shot.
	var press := hud.meter.position + Vector2(40, 20)
	var touch := InputEventScreenTouch.new()
	touch.position = press
	touch.pressed = true
	get_viewport().push_input(touch, true)
	await _ticks(2)
	var drag := InputEventScreenDrag.new()
	drag.position = press + Vector2(0, 182)
	get_viewport().push_input(drag, true)
	await _ticks(2)
	_check(game.flick.aiming, "meter accepts touch")
	await _snapshot("aim")
	touch.pressed = false
	touch.position = drag.position
	get_viewport().push_input(touch, true)
	await _ticks(2)
	_check(game.phase == Match.Phase.MOVING and not hud.meter.enabled, "motion locks input")
	await _wait_turn()
	_check(rules.active == 1 and rules.shots[0] == 1, "P2 follows P1")
	await _shoot(Vector3.LEFT * 8)
	_check(rules.active == 2 and not game.yard.is_out(caps[1]) and caps[1].position.x < -11.5, "P2 edge recovery")

	var hole := game.yard.hole.global_position
	caps[2].reset_to(hole + Vector3.RIGHT)
	caps[3].reset_to(hole + Vector3.LEFT * game.launch_distance)
	await _shoot(Vector3.LEFT * 3.04)
	_check(rules.active == 2 and rules.bonus and rules.killer == 2, "P3 qualifies, immediate bonus")
	_check(caps[2].position.distance_to(caps[3].position) > 0.5 and not game.yard.hole.overlaps_opening(caps[2]), "blocked launch avoided")
	await _snapshot("bonus")
	await _shoot(Vector3.RIGHT * 0.85)
	_check(rules.active == 3 and not rules.bonus and rules.killer == 2, "miss retains title and P4 plays")

	caps[2].reset_to(Vector3(-7, 0, 4))
	caps[3].reset_to(hole + Vector3.LEFT)
	await _shoot(Vector3.RIGHT * 3.04)
	_check(rules.killer == 3 and rules.active == 3 and rules.bonus, "P4 steals title")
	await _shoot(Vector3.RIGHT * 3.04)
	_check(rules.active == 0 and rules.killer == 3 and not rules.bonus, "Killer re-entry gives no bonus")

	# Transfer momentum to a passive runner directly in front of the cup.
	caps[3].reset_to(Vector3(0, 0, -2))
	caps[0].reset_to(hole + Vector3.LEFT * 1.38)
	caps[1].reset_to(hole + Vector3.LEFT * 0.8)
	await _shoot(Vector3.RIGHT * 3.35)
	_check(rules.killer == 1 and rules.active == 1 and not rules.bonus and game._captured.has(1) and not game.yard.hole.overlaps_opening(caps[1]),
			"runner knocked into the hole becomes the Killer (the shooter's blunder), exits beside the hole, no bonus shot")
	_check(is_equal_approx(rules.killer_time, match_rules_seconds()), "pushed-in Killer starts with a full clock")

	game.new_round()
	rules = game.rules
	rules.killer = 0
	caps[0].reset_to(Vector3(-9, 0, 4))
	caps[1].reset_to(Vector3(-8, 0, 4))
	caps[2].reset_to(Vector3(-7, 0, 4))
	await _ticks(4)
	caps[0].shoot(Vector3.RIGHT * 7)
	var saw_late_motion := false
	for tick in 900:
		await get_tree().physics_frame
		if game.phase != Match.Phase.MOVING:
			break
		if not caps[0].is_shooting and caps[2].linear_velocity.length() > 0.2:
			saw_late_motion = not hud.meter.enabled
	await _wait_turn()
	_check(saw_late_motion, "handoff waits for passive motion")
	_check(not rules.alive[1] and rules.alive[2] and caps[2].position.x > -6.9, "direct tag only, knock-on survives")
	_check(rules.active == 0 and rules.bonus and not rules.bonus_for_title, "Killer gets an extra shot after a kill")
	_check(is_equal_approx(rules.killer_time, 50.0) or rules.killer_time > 45.0, "a kill adds 20 seconds to the Killer's clock (%.1f)" % rules.killer_time)
	_check(not caps[1].visible and caps[1].collision_layer == 0, "eliminated cap removed")
	await _shoot(Vector3.FORWARD * 1.0)
	_check(rules.active == 2 and not rules.bonus, "after the extra shot play moves on")
	await _shoot(Vector3.FORWARD * 1.0)
	await _shoot(Vector3.FORWARD * 1.0)
	caps[0].reset_to(Vector3(-9, 0, 4))
	caps[2].reset_to(Vector3(-8, 0, 4))
	caps[3].reset_to(Vector3(-9, 0, 6))
	await _shoot(Vector3.RIGHT * 4)
	_check(rules.active == 0 and rules.bonus and rules.alive.count(true) == 2, "second kill, another extra shot")
	await _shoot(Vector3.FORWARD * 0.8)
	_check(rules.active == 3 and rules.alive.count(true) == 2, "skip eliminated players")
	await _shoot(Vector3.RIGHT * 1.0)
	caps[0].reset_to(Vector3(-9, 0, 4))
	caps[3].reset_to(Vector3(-8, 0, 4))
	await _shoot(Vector3.RIGHT * 4)
	_check(game.phase == Match.Phase.WON and rules.winner() == 0 and not hud.meter.enabled, "last player wins")
	await _snapshot("winner")
	hud.rematch_pressed.emit()
	await _ticks(5)
	_check(game.rules.alive.count(true) == 4 and game.rules.killer == -1 and caps[1].visible and hud.meter.enabled, "rematch restores all caps")

	# Any touch with the Killer kills the other cap, on anyone's shot.
	game.new_round()
	rules = game.rules
	rules.killer = 1
	caps[0].reset_to(Vector3(-9, 0, 4))
	caps[1].reset_to(Vector3(-7.5, 0, 4))
	game._focus_player()
	await _shoot(Vector3.RIGHT * 4)
	_check(not rules.alive[0] and rules.alive[1] and rules.killer == 1 and rules.active == 1, "runner bumping into the Killer is out")
	rules.active = 2
	caps[1].reset_to(Vector3(-7.9, 0, 6))
	caps[2].reset_to(Vector3(-10, 0, 6))
	caps[3].reset_to(Vector3(-9, 0, 6))
	game._focus_player()
	await _shoot(Vector3.RIGHT * 4)
	_check(rules.alive[2] and not rules.alive[3] and rules.killer == 1, "cap knocked into the Killer is out, shooter who never touched survives")
	_check(rules.winner() < 0 and rules.alive.count(true) == 2, "match goes on with two caps")

	# The Killer's clock: only runs on their own turn; at zero they're a runner again, back on the tee.
	game.new_round()
	rules = game.rules
	rules.active = 2
	rules.killer = 2
	_check(is_equal_approx(rules.killer_time, 30.0), "new Killer gets 30 seconds")
	rules.active = 3
	game._focus_player()
	await _ticks(60)
	_check(is_equal_approx(rules.killer_time, 30.0), "Killer's clock waits on other players' turns")
	rules.active = 2
	rules.killer_time = 0.4
	caps[2].reset_to(game.yard.hole.global_position + Vector3.LEFT * game.launch_distance)
	game._focus_player()
	_check(rules.killer_blink_off(0.0) != rules.killer_blink_off(0.125), "Killer halo blinks when time is nearly up")
	await _ticks(100)
	await _wait_turn()
	_check(rules.killer == -1 and rules.active == 3, "time up: no Killer, play moves on")
	_check(caps[2].global_position.distance_to(game.yard.starts[2].global_position) < 0.6, "expired Killer goes back to the tee")

	await _route(0, [Vector2(-1.55, 0.31), Vector2(4.95, -4.65), Vector2(7.05, -4.65), Vector2(8, -4)])
	await _route(3, [Vector2(-0.8, 5.95), Vector2(6.95, 5.8), Vector2(10.1, -1.25), Vector2(7, -1.1), Vector2(7, -3.45), Vector2(8, -4)])
	print("BACK GATE MATCH ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)


func _route(index: int, points: Array) -> void:
	game.new_round()
	var cap := game.caps[index]
	for target: Vector2 in points:
		# Isolate the route from intervening opponent turns.
		game.rules.active = index
		game._focus_player()
		var aim := Vector3(target.x, 0, target.y) - cap.position
		aim.y = 0
		var distance := aim.length()
		if target == points.back():
			# Carry a little momentum over the lip.
			distance += 0.55
		var low := 0.6
		var high := 8.0
		for j in 15:
			var mid := (high + low) / 2.0
			if FlickInput.predict_slide_distance(cap.cap_type, mid) < distance:
				low = mid
			else:
				high = mid
		await _shoot(aim.normalized() * high)
		print("P", index + 1, " aiming for ", target, " landed ", cap.position)
		if game.rules.bonus:
			break
	_check(game.rules.killer == index, "route from P%d qualifies" % (index + 1))


func _shoot(impulse: Vector3) -> void:
	await _ticks(4)
	var shooter := game.caps[game.rules.active]
	shooter.shoot(impulse)
	await _wait_turn()


func _wait_turn() -> void:
	for i in 1500:
		if game.phase in [Match.Phase.AIM, Match.Phase.WON]:
			return
		await get_tree().physics_frame
	_check(false, "turn timeout")


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _snapshot(label: String) -> void:
	if "--screenshot" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bgb-" + label + ".png")


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		failures += 1


func match_rules_seconds() -> float:
	return game.match_rules.killer_seconds
