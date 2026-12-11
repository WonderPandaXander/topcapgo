extends Node
## Runs the real course match scene (Back Yard to School Gate) with physics: tee, camera, map, out-of-bounds
## penalty, passive caps knocked out, the drain, place names and a bot that plays the course with one cap.
##   $GODOT --headless --path . res://tests/course_match.tscn
##   $GODOT --path . res://tests/course_match.tscn -- --screenshot   (saves tests/results/course-*.png)
const Match := preload("res://scripts/back_gate_match.gd")
var game: Match
var course: Course
var failures := 0


func _ready() -> void:
	get_window().size = Vector2i(1560, 720)
	game = preload("res://scenes/course_match.tscn").instantiate()
	add_child(game)
	await _ticks(10)
	course = game.course
	var hud := game.hud
	var rules := game.rules
	var caps := game.caps
	_check(course != null and caps.size() == 4 and rules.active == 0 and hud.meter.enabled, "course loaded, four caps, P1 ready")
	print("route length %.1f units, par %d, %d route points" % [course.route_length(), course.par, course.route.size()])
	_check(course.route_length() > 110.0, "route is long (over 110 units)")
	for cap in caps:
		_check(not course.is_out(cap) and course.place_at(cap.global_position) == "The back step", "cap starts on the tee")
		var point := game.camera.unproject_position(cap.global_position)
		_check(hud.get_rect().has_point(point), "starting cap in view")
	# The first look is along the route, not straight at the far-off hole.
	var heading := game.camera.get_heading()
	var along := (course.route[1] - caps[0].global_position).normalized()
	_check(heading.dot(Vector3(along.x, 0, along.z).normalized()) > 0.95, "camera starts looking along the route")
	await _snapshot("tee")
	hud.map_pressed.emit()
	await _ticks(3)
	var all_in_map := true
	for p in [course.hole.global_position, caps[0].global_position, course.route[5], course.route[8]]:
		if not get_viewport().get_visible_rect().has_point(game.overview.unproject_position(p)):
			all_in_map = false
	_check(game.overview.current and all_in_map, "map shows the whole course")
	await _snapshot("map")
	hud.map_pressed.emit()
	await _ticks(3)

	# A real shot from the tee through the HUD's power meter.
	var press := hud.meter.position + Vector2(40, 20)
	var touch := InputEventScreenTouch.new()
	touch.position = press
	touch.pressed = true
	get_viewport().push_input(touch, true)
	await _ticks(2)
	var drag := InputEventScreenDrag.new()
	drag.position = press + Vector2(0, 150)
	get_viewport().push_input(drag, true)
	await _ticks(2)
	touch.pressed = false
	touch.position = drag.position
	get_viewport().push_input(touch, true)
	await _ticks(2)
	_check(game.phase == Match.Phase.MOVING, "meter shot starts")
	await _wait_turn()
	_check(rules.active == 1 and rules.shots[0] == 1, "P2 follows P1")
	_check(caps[0].global_position.distance_to(course.starts[0].global_position) > 0.5, "the meter shot moved P1's cap")

	# Out of bounds on your own shot: back to the edge where it left, plus a penalty shot.
	rules.active = 1
	caps[1].reset_to(Vector3(20, 0, 25.6))
	game._focus_player()
	await _shoot(Vector3(0, 0, 1) * 4.0)
	var p1 := caps[1].global_position
	_check(rules.shots[1] == 2 and rules.penalties[1] == 1, "own cap into the gutter: +1 penalty shot (shots %d)" % rules.shots[1])
	_check(not course.is_out(caps[1]) and p1.z > 26.2 and absf(p1.x - 20.0) < 1.0, "placed back on the alley edge where it left %s" % p1)
	await _snapshot("gutter")

	# A cap knocked off by someone else's shot goes back without a penalty.
	rules.active = 2
	caps[2].reset_to(Vector3(30, 0, 25.4))
	caps[3].reset_to(Vector3(30, 0, 26.2))
	game._focus_player()
	var before := rules.shots[3]
	await _shoot(Vector3(0, 0, 1) * 2.5)
	_check(not course.is_out(caps[3]) and rules.shots[3] == before and rules.penalties[3] == 0, "knocked out by a rival: back on, no penalty")
	_check(rules.penalties[2] == (1 if rules.shots[2] == 2 else 0), "shooter's penalty only if their own cap left")

	# The drain: a cap that stops in it goes back to where that shot started; a fast one crosses.
	var stopped_in := false
	for impulse in [1.2, 1.5, 1.8, 2.1, 2.4, 2.8, 3.2]:
		rules.active = 3
		var start := Vector3(31, 0, 5.4)
		caps[3].reset_to(start)
		game._focus_player()
		var landed := Vector3.ZERO
		await _ticks(4)
		caps[3].shoot(Vector3(0, 0, 1) * impulse)
		while game.phase == Match.Phase.MOVING:
			if not caps[3].is_shooting and landed == Vector3.ZERO:
				landed = caps[3].global_position
			await get_tree().physics_frame
		if landed == Vector3.ZERO:
			landed = caps[3].global_position
		await _wait_turn()
		var wet := landed.z > 6.25 and landed.z < 7.75
		print("drain test impulse %.1f stopped at z %.2f, now at z %.2f" % [impulse, landed.z, caps[3].global_position.z])
		if wet:
			stopped_in = true
			_check(caps[3].global_position.distance_to(start + Vector3(0, caps[3].rest_height(), 0)) < 0.05, "stopped in the drain: back to the shot's start")
			break
	_check(stopped_in, "found a shot that stops in the drain")
	rules.active = 3
	caps[3].reset_to(Vector3(33, 0, 4.5))
	game._focus_player()
	await _shoot(Vector3(0, 0, 1) * 7.0)
	_check(caps[3].global_position.z > 7.9, "a fast shot crosses the drain (z %.2f)" % caps[3].global_position.z)

	# The bot plays the whole course with one cap (rivals parked on the tee, frozen).
	var shots := await _bot(0)
	print("BOT: hole in %d shots (par %d)" % [shots, course.par])
	_check(shots > 0 and shots >= course.par - 2, "the bot gets round, and not well under par (%d)" % shots)
	await _snapshot("hole")
	print("COURSE MATCH ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)


## One cap plays from the tee to the hole. Each shot aims at the farthest of the next route points it can reach
## in a clear straight line, with the power the flat-concrete estimate gives. Returns shots taken, or -1.
func _bot(index: int) -> int:
	game.new_round()
	var caps := game.caps
	for i in caps.size():
		if i != index:
			# Parked: still in the match, but frozen and out of the bot's way.
			caps[i].reset_to(Vector3(-30.5 + 0.7 * i, 0, 27.6))
			caps[i].freeze = true
			caps[i].collision_layer = 0
			caps[i].collision_mask = 0
	var cap := caps[index]
	var shots := 0
	for attempt in 60:
		game.rules.active = index
		game._focus_player()
		var aim := _bot_aim(cap)
		await _shoot(aim)
		shots = game.rules.shots[index]
		if game.rules.killer == index:
			print("  bot shot %d: IN" % shots)
			return shots
		print("  bot shot %d: %s, %.0f to go" % [shots, course.place_at(cap.global_position), course.distance_to_hole(cap.global_position)])
	return -1


func _bot_aim(cap: CapPhysics) -> Vector3:
	# Aim at the farthest point along the route (up to the cap's reach) that a cap can get to in a clear straight
	# line, with the power that should stop it there on the ground it is on.
	var pos := cap.global_position
	var space := cap.get_world_3d().direct_space_state
	var left := course.distance_to_hole(pos)
	var reach := _reach(cap, pos)
	var best := course.look_target(pos, 1.0)
	var ahead := minf(reach, left)
	while ahead >= 0.75:
		var target := course.look_target(pos, ahead)
		if ahead >= left - 0.01:
			target = course.route.back()
		var flat := Vector3(target.x - pos.x, 0, target.z - pos.z)
		var clear := flat.length() <= reach and course.hazard_at(target) == null and course.contains_local(course.to_local(target), cap.radius + 0.15)
		var side := flat.normalized().cross(Vector3.UP) * (cap.radius + 0.06)
		for o in [Vector3.ZERO, side, -side]:
			if not clear:
				break
			var q := PhysicsRayQueryParameters3D.create(pos + o + Vector3(0, 0.02, 0), target + o + Vector3(0, 0.02, 0), 1)
			if not space.intersect_ray(q).is_empty():
				clear = false
		if clear:
			best = target
			break
		ahead -= 0.75
	var flat := Vector3(best.x - pos.x, 0, best.z - pos.z)
	var want := flat.length() + (0.35 if best == course.route.back() else 0.0)
	var low := 0.3
	var high := 8.0
	for j in 18:
		var mid := (low + high) * 0.5
		if _slide(cap, pos, mid) < want:
			low = mid
		else:
			high = mid
	return flat.normalized() * high


func _reach(cap: CapPhysics, pos: Vector3) -> float:
	return _slide(cap, pos, 8.0) * 0.95


## Slide distance on the ground under `pos` (its friction and damping), same model as the aim guide.
func _slide(cap: CapPhysics, pos: Vector3, impulse: float) -> float:
	var local := course.to_local(pos)
	var piece := course.piece_at(Vector2(local.x, local.z))
	var mu := minf(cap.cap_type.friction, piece.friction if piece != null else 1.0)
	var damp := cap.cap_type.linear_damp + course.surface_at(pos).extra_linear_damp
	var dt := 1.0 / 120.0
	var v := impulse / cap.cap_type.mass
	var d := 0.0
	while v > 0.0:
		v = maxf(v - mu * 9.8 * dt, 0.0) * maxf(1.0 - damp * dt, 0.0)
		d += v * dt
	return d


func _shoot(impulse: Vector3) -> void:
	await _ticks(4)
	game.caps[game.rules.active].shoot(impulse)
	await _wait_turn()


func _wait_turn() -> void:
	for i in 2400:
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
		get_viewport().get_texture().get_image().save_png("res://tests/results/course-" + label + ".png")


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		failures += 1
