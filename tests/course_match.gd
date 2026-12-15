extends Node
## Runs the real course match scene (The Back Yard) with physics: tee, camera, map, falling off the wall, a rival
## knocking you off, the puddle, a hammer knocking a resting cap off between turns, and a bot that plays the course.
##   $GODOT --headless --path . --fixed-fps 60 res://tests/course_match.tscn
##   $GODOT --path . --fixed-fps 60 res://tests/course_match.tscn -- --screenshot   (saves tests/results/course-*.png)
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
	print("long way %.1f units, short way %.1f units, par %d" % [course.route_length(0), course.route_length(1), course.par])
	_check(course.route_length(0) < 75.0 and course.route_length(1) < course.route_length(0) * 0.75, "about half the old course (130), the short way much shorter")
	for cap in caps:
		_check(not course.is_out(cap) and course.place_at(cap.global_position) == "The back step", "cap starts on the tee")
		var point := game.camera.unproject_position(cap.global_position)
		_check(hud.get_rect().has_point(point), "starting cap in view")
	# The first look is along the route, not straight at the far-off hole.
	var heading := game.camera.get_heading()
	var along := course.look_target(caps[0].global_position) - caps[0].global_position
	_check(heading.dot(Vector3(along.x, 0, along.z).normalized()) > 0.95, "camera starts looking along the route")
	await _snapshot("tee")
	hud.map_pressed.emit()
	await _ticks(3)
	var all_in_map := true
	var corners: Array[Vector3] = [course.hole.global_position, caps[0].global_position, Vector3(-8, 0, 17), Vector3(42, 0, 14), Vector3(42, 0, -6)]
	for p in corners:
		if not get_viewport().get_visible_rect().has_point(game.overview.unproject_position(p)):
			all_in_map = false
	_check(game.overview.current and all_in_map, "map shows the whole course")
	await _snapshot("map")
	hud.map_pressed.emit()
	await _ticks(3)

	# A real shot from the tee through the HUD's power meter.
	var launch := caps[0].global_position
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
	_check(caps[0].global_position.distance_to(launch) > 0.5, "the meter shot moved P1's cap")

	# Take all four turns with real collisions, clearing the common launch mark each time.
	for i in range(1, 4):
		_check(rules.active == i and caps[i].global_position.distance_to(launch) < 0.02, "P%d gets the same launch mark" % (i+1))
		await _shoot(Vector3.RIGHT.rotated(Vector3.UP, PI * i / 2.0) * 2.7)
	_check(rules.active == 0 and not game._waiting.has(true), "one complete opening rotation")
	game.new_round()
	rules = game.rules
	# Bring the other three into play for independent recovery tests.
	for i in range(1,4):
		rules.active = i
		game._launch_next()
		_place(caps[i],course.starts[i].global_position)
	# Off the wall on your own shot: a real drop, then back to the last checkpoint passed, plus a penalty shot.
	rules.active = 1
	_place(caps[1], Vector3(15.3, 0, 0))  # on the wall's checkpoint
	_place(caps[1], Vector3(16.2, 0, 0))
	game._focus_player()
	var lowest := [0.0]
	var watch := func() -> void: lowest[0] = minf(lowest[0], caps[1].global_position.y)
	get_tree().physics_frame.connect(watch)
	await _shoot(Vector3(0, 0, 1) * 3.0)
	get_tree().physics_frame.disconnect(watch)
	var p1 := caps[1].global_position
	_check(lowest[0] < -1.0, "off the wall the cap really falls (down to y %.2f)" % lowest[0])
	_check(rules.shots[1] == 2 and rules.penalties[1] == 1, "own cap off the wall: +1 penalty shot (shots %d)" % rules.shots[1])
	_check(not course.is_out(caps[1]) and Vector2(p1.x - 15.0, p1.z).length() < 0.8, "back at the wall's checkpoint %s" % p1)
	# Falling off before reaching any checkpoint: back to the tee.
	rules.active = 0
	course.forget(caps[0])
	course.set_checkpoint(caps[0], course.get_node("Launch").global_position)
	_place(caps[0], Vector3(6.95, 0, 0))
	game._focus_player()
	await _shoot(Vector3(0, 0, -1) * 3.0)
	_check(caps[0].global_position.distance_to(launch) < 0.08 and rules.penalties[0] == 1, "no checkpoint yet: back on the tee, +1 (%s)" % caps[0].global_position)
	await _snapshot("off-wall")

	# A cap knocked off by someone else's shot goes back without a penalty.
	rules.active = 2
	_place(caps[2], Vector3(16.4, 0, -0.32))
	_place(caps[3], Vector3(16.4, 0, 0.26))
	game._focus_player()
	var before := rules.shots[3]
	await _shoot(Vector3(0, 0, 1) * 2.5)
	_check(not course.is_out(caps[3]) and rules.shots[3] == before and rules.penalties[3] == 0, "knocked off by a rival: back on, no penalty")
	_check(rules.penalties[2] == (1 if rules.shots[2] == 2 else 0), "shooter's penalty only if their own cap left")

	# The puddle: stop in it and it counts as falling in: back to where the shot started, plus a penalty shot.
	var stopped_in := false
	for impulse in [3.6, 4.0, 4.4, 4.8, 5.2, 5.6, 6.0]:
		rules.active = 3
		var start := Vector3(36.0, 0, 0.4)  # on the green, puddle just past the hole
		_place(caps[3], start)
		game._focus_player()
		var shots_before := rules.shots[3]
		var penalties_before := rules.penalties[3]
		var landed := Vector3.ZERO
		await _ticks(4)
		caps[3].shoot(Vector3(1, 0, 0) * impulse)
		while game.phase == Match.Phase.MOVING:
			if not caps[3].is_shooting and landed == Vector3.ZERO:
				landed = caps[3].global_position
			await get_tree().physics_frame
		if landed == Vector3.ZERO:
			landed = caps[3].global_position
		await _wait_turn()
		print("puddle test impulse %.1f stopped at x %.2f, now at x %.2f" % [impulse, landed.x, caps[3].global_position.x])
		if course.hazard_at(landed) != null:
			stopped_in = true
			_check(caps[3].global_position.distance_to(start + Vector3(0, caps[3].rest_height(), 0)) < 0.05, "stopped in the puddle: back to the shot's start")
			_check(rules.shots[3] == shots_before + 2 and rules.penalties[3] == penalties_before + 1, "stopped in the puddle: +1 penalty shot")
			break
	_check(stopped_in, "found a shot that stops in the puddle")
	await _snapshot("puddle")

	# Between turns a hammer can knock a resting cap off the wall: it goes back on, clear of the hammer, no penalty.
	rules.active = 0
	_place(caps[1], Vector3(11.5, 0, 0))
	game._focus_player()
	var fell := false
	for t in 1500:
		await get_tree().physics_frame
		if caps[1].global_position.y < -1.0:
			fell = true
		if fell and caps[1].global_position.y > -0.1:
			break
	await _ticks(5)
	var back := caps[1].global_position
	var clear := true
	for m in course.movers:
		clear = clear and not m.sweeps(back, 0.0)
	_check(fell and not course.is_out(caps[1]) and course.place_at(back) == "The wall (short way)" and clear,
			"a hammer knocks a resting cap off; it goes back on the wall clear of the hammer %s" % back)
	_check(rules.penalties[1] == 1, "no penalty for being knocked off between turns")

	# The bot plays the whole course with one cap (rivals parked on the tee, frozen).
	var shots := await _bot(0)
	print("BOT: hole in %d shots (par %d)" % [shots, course.par])
	_check(shots > 0 and shots >= course.par - 3, "the bot gets round, and not well under par (%d)" % shots)
	await _snapshot("hole")
	game.new_round()
	await _ticks(5)
	game.rules.active = 1
	game._launch_next()
	await _ticks(3)
	_check(caps[0].global_position.distance_to(launch) < 0.04 and caps[1].global_position.distance_to(launch) > 0.5 and caps[1].global_position.distance_to(launch) < 1.0,"occupied mark keeps P1 in place and starts P2 clear nearby")
	for next in [1,2,3,0]:
		game.rules.alive.assign([true,false,false,false])
		game.new_round()
		_check(game.rules.active == next and not game._waiting[next] and game._waiting.count(true) == 3,"rematch rotates first player to P%d" % (next+1))
	# A live chase in the actual match. A crate should protect a runner, a clear line should allow a tag.
	for covered in [true,false]:
		game.new_round()
		for i in 4:
			game.rules.active = i
			game._launch_next()
			_place(caps[i],[Vector3(26.5,0,5.65 if covered else 4.65),
					Vector3(29.1,0,5.65 if covered else 4.65),Vector3(9,0,8),Vector3(15,0,0)][i])
		game.rules.killer = 0
		game.rules.active = 0
		game._focus_player()
		await _shoot(Vector3.RIGHT * 4.6)
		if covered:
			_check(game.rules.alive[1] and game.rules.active == 1,"P2 behind the stall survives the shot and takes the next turn")
			var clock := game.rules.killer_time
			await _ticks(120)
			_check(is_equal_approx(game.rules.killer_time,clock),"hunter clock pauses during the runner's turn")
		else:
			_check(not game.rules.alive[1] and game.rules.active == 0 and game.rules.bonus and game.rules.killer_time > 40,"open line tags P2 and awards extra time and a shot")
			game.rules.killer_time = 0.05
			await _ticks(300)
			_check(game.rules.killer == -1 and caps[0].global_position.distance_to(launch)<0.08,"expired hunter returns to the common launch mark")
	print("COURSE MATCH ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)


## Put a cap somewhere for a test as if a shot had left it there (the course remembers where it was last on).
func _place(cap: CapPhysics, at: Vector3) -> void:
	cap.reset_to(at)
	course.track(cap)


## One cap plays from the tee to the hole. Each shot aims at the farthest of the next route points it can reach
## in a clear straight line, with the power the flat-concrete estimate gives. Returns shots taken, or -1.
func _bot(index: int) -> int:
	game.new_round()
	var caps := game.caps
	for i in caps.size():
		if i != index:
			# Parked: still in the match, but frozen and out of the bot's way.
			game._waiting[i] = false
			caps[i].reset_to(Vector3(-5.5, 0, -3.4 + 0.7 * i))
			caps[i].freeze = true
			caps[i].collision_layer = 0
			caps[i].collision_mask = 0
	var cap := caps[index]
	var shots := 0
	# The bot can't time the hammers, doors and posts, so it waits a random moment before each shot, like a player
	# who doesn't watch them. Seeded, so runs repeat.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for attempt in 60:
		game.rules.active = index
		game._focus_player()
		await _ticks(rng.randi_range(0, 400))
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
		# The whole path must stay on the course (it's raised: crossing a gap is a fall).
		var steps := int(flat.length() / 0.2) + 1
		for k in steps + 1:
			if not clear:
				break
			var at := pos + flat * (float(k) / steps)
			for o in [side, -side]:
				var l := course.to_local(at + o)
				var piece := course.piece_at(Vector2(l.x, l.z))
				if piece == null or piece.out_of_bounds:
					clear = false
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
