extends Node3D
## Physics checks for the journey course (The Back Yard). Caps in one sweep don't touch each other (they only
## collide with the course and its moving obstacles), so a whole sweep runs at once.
##   $GODOT --headless --path . --fixed-fps 60 res://tests/course_harness.tscn
## Checks:
##   C1 no one-shot hole from the tee, the yard or the side path
##   C2 two real routes: shots from the tee end on the wall (short way) and through the yard gate (long way)
##   C3 caps cross the joins between floor boxes without catching
##   C4 the crack-shaped hole: a medium shot through the middle drops, one grazing the edge rolls on
##   C5 off the wall: the cap really drops, and is put back on the wall next to where it left, clear of the hammers
##   C6 the moving obstacles: a shut door stops a cap and an open one lets it through, a post pops a cap up,
##      a hammer knocks a cap off the wall
##   C7 rocks: a slow cap stops at the rock (somewhere to hide), a fast one can hop it and land behind it, and no
##      cap stays sitting on top
const CAP_SCENE := preload("res://scenes/actors/bottle_cap.tscn")
const LIGHT := preload("res://config/caps/light.tres")
const HEAVY := preload("res://config/caps/heavy.tres")
const COURSE := preload("res://scenes/courses/back_yard.tscn")

var course: Course
var failures := 0


func _ready() -> void:
	course = COURSE.instantiate()
	course.build_visuals = false
	course.edge_query_mask = 1
	add_child(course)
	await _ticks(2)
	print("TOPCAPGO course harness | %s | long way %.1f units, short way %.1f | par %d" % [course.course_name,
			course.route_length(0), course.route_length(1), course.par])

	# C1: no hole in one from the tee, the yard or the side path.
	var shots: Array[Dictionary] = []
	var froms: Array[Vector3] = [course.get_node("Launch").global_position, Vector3(-2.5,0,0.55), Vector3(8, 0, 12), Vector3(16, 0, 12), Vector3(24, 0, 0)]
	for p in froms:
		for a in 72:
			for kind in [LIGHT, HEAVY]:
				for power in [8.0, 5.0]:
					shots.append(_shot(p, a * 5.0, power, kind))
	await _run(shots)
	var holed := shots.filter(func(j: Dictionary) -> bool: return j.captured)
	print("C1: %d shots, %d off the course, %d holed" % [shots.size(), _count_out(shots), holed.size()])
	_check(holed.is_empty(), "C1 no one-shot hole from the tee, the yard, the side path or the middle of the wall")

	# C2: from the tee, some shots end on the wall and some get through the yard gate.
	shots = []
	for s in [course.get_node("Launch")]:
		for a in range(-20, 21, 2):
			for power in [3.0, 5.0, 8.0]:
				shots.append(_shot(s.global_position, float(a), power, LIGHT))
				shots.append(_shot(s.global_position, 90.0 + float(a), power, LIGHT))
	await _wait_door(course.get_node("GateDoor"), true)  # the gate is timed: shoot as it opens
	await _run(shots)
	var on_wall := shots.filter(func(j: Dictionary) -> bool: return not j.out and course.place_at(j.end) == "The wall (short way)")
	var through_gate := shots.filter(func(j: Dictionary) -> bool: return not j.out and j.end.z > 5.9)
	print("C2: %d end on the wall, %d get through the yard gate, %d fall off" % [on_wall.size(), through_gate.size(), _count_out(shots)])
	_check(on_wall.size() > 0 and through_gate.size() > 0, "C2 both ways are open from the tee")

	# C3: joins between floor boxes, away from moving things.
	shots = []
	for kind in [LIGHT, HEAVY]:
		for power in [2.0, 3.0, 4.0]:
			shots.append(_shot(Vector3(11.5, 0, 12.0), 0.0, power, kind))    # yard -> side path
			shots.append(_shot(Vector3(33.5, 0, 11.0), 0.0, power, kind))    # side path -> corner
			shots.append(_shot(Vector3(39.0, 0, 7.2), 270.0, power, kind))   # corner -> green
			shots.append(_shot(Vector3(-2.0, 0, 0.0), 0.0, power, kind))     # tee -> wall
	await _run(shots)
	var caught := 0
	for j in shots:
		var expected := FlickInput.predict_slide_distance(j.kind, j.power)
		var got: float = Vector2(j.end.x - j.start.x, j.end.z - j.start.z).length()
		if not j.out and got / expected < 0.6 and course.surface_at(j.end).extra_linear_damp == 0.0:
			caught += 1
			print("   short: from %s power %.1f %s: %.2f of predicted %.2f" % [j.from, j.power, j.kind.display_name, got, expected])
	_check(caught == 0, "C3 caps cross the joins between floor boxes without catching")

	# C4: the crack-shaped hole (roughly round, uneven edge).
	shots = []
	var h := course.hole.global_position
	for kind in [LIGHT, HEAVY]:
		var power := 3.0 if kind == LIGHT else 4.6
		shots.append(_shot(h + Vector3(-1.4, 0, 0.05), 0.0, power, kind))
		var g := _shot(h + Vector3(-1.4, 0, 0.5), 0.0, power, kind)
		g["graze"] = true
		shots.append(g)
	await _run(shots)
	var ok4 := true
	for j in shots:
		if j.captured == j.has("graze"):
			ok4 = false
		print("   hole %s %s captured=%s, ended %s" % ["edge graze" if j.has("graze") else "through the middle", j.kind.display_name, j.captured, j.end - h])
	_check(ok4, "C4 the crack-shaped hole: a medium shot through the middle drops, one grazing the edge rolls on")

	# C5: off the wall. Shots sideways off the wall between and away from the hammers.
	shots = []
	for x in [4.0, 7.5, 13.5, 16.0, 21.0, 28.5]:
		for kind in [LIGHT, HEAVY]:
			shots.append(_shot(Vector3(x, 0, 0.0), 90.0 if int(x) % 2 == 0 else 270.0, 3.0, kind))
	await _run(shots, 360, false, true)
	var ok5 := true
	var dropped := 0
	for j in shots:
		if not j.out:
			continue
		var cap: CapPhysics = j.cap
		if cap.global_position.y < -1.0:
			dropped += 1
		var exit_point: Vector3 = j.last_in
		var placed := course.place_back_if_out(cap)
		var p := cap.global_position
		var swept := false
		for m in course.movers:
			swept = swept or m.sweeps(p, 0.0)
		var good: bool = placed and not course.is_out(cap) and not swept and absf(p.x - exit_point.x) < 1.6 \
				and course.place_at(p) == "The wall (short way)"
		print("   %s off the wall from %s: left at (%.2f, %.2f), back at (%.2f, %.2f) %s" % [j.kind.display_name, j.from,
				exit_point.x, exit_point.z, p.x, p.z, "ok" if good else "BAD"])
		ok5 = ok5 and good
	_check(dropped >= 10, "C5 caps that go off the wall really drop (%d of %d)" % [dropped, shots.size()])
	_check(ok5, "C5 put back on the wall next to where they left, clear of the hammers")

	# C6: moving obstacles.
	var door: Mover = course.get_node("GateDoor")
	await _wait_door(door, false)
	shots = [_shot(Vector3(-2.5, 0, 4.4), 90.0, 3.0, LIGHT)]
	await _run(shots)
	print("   shut door: cap ended at z %.2f" % shots[0].end.z)
	_check(shots[0].end.z < 5.5, "C6 a shut door stops a cap")
	await _wait_door(door, true)
	shots = [_shot(Vector3(-2.5, 0, 4.4), 90.0, 4.0, LIGHT)]
	await _run(shots)
	print("   open door: cap ended at z %.2f" % shots[0].end.z)
	_check(shots[0].end.z > 6.2, "C6 an open door lets a cap through")
	var post: Mover = course.get_node("Post1")
	while post.up_amount(fposmod(post.time / post.period + post.offset, 1.0)) > 0.0:
		await get_tree().physics_frame
	var sitter: CapPhysics = _make_cap(Vector3(post.global_position.x + 0.12, 0, post.global_position.z), LIGHT)
	var popped := 0.0
	for t in 480:
		await get_tree().physics_frame
		popped = maxf(popped, sitter.global_position.y)
	print("   cap on a post: rose to y %.2f, now at %s" % [popped, sitter.global_position])
	_check(popped > 0.2, "C6 a post rising under a cap pops it up")
	sitter.queue_free()
	var victim := _make_cap(Vector3(11.5, 0, 0.0), HEAVY)
	var knocked := false
	for t in 900:
		await get_tree().physics_frame
		if victim.global_position.y < -1.0:
			knocked = true
			break
	_check(knocked, "C6 a hammer knocks a cap resting under it off the wall")
	victim.queue_free()

	# C7: rocks.
	var rock: Rock = course.get_node("YardRock")
	var r := rock.global_position
	shots = [_shot(r + Vector3(-3.0, 0, 0), 0.0, _impulse_for(LIGHT, 2.6), LIGHT), _shot(r + Vector3(-3.0, 0, 0), 0.0, _impulse_for(HEAVY, 2.6), HEAVY)]
	var fast: Array[Dictionary] = []
	for kind in [LIGHT, HEAVY]:
		for dz in [-0.2, 0.0, 0.2]:
			for power in [6.0, 7.0, 8.0]:
				fast.append(_shot(r + Vector3(-3.0, 0, dz), 0.0, power, kind))
	shots.append_array(fast)
	await _run(shots, 1300, true)
	var behind := fast.filter(func(j: Dictionary) -> bool: return not j.out and j.end.x > r.x + 0.8 and absf(j.end.z - r.z) < 0.8)
	var stuck := fast.filter(func(j: Dictionary) -> bool: return j.end.y > 0.15)
	print("   rock at x %.2f: slow caps ended x %.2f / %.2f; %d of %d fast shots land behind it, %d end up on it" % [r.x,
			shots[0].end.x, shots[1].end.x, behind.size(), fast.size(), stuck.size()])
	_check(shots[0].end.x < r.x - 0.6 and shots[1].end.x < r.x - 0.6 and shots[0].peak < 0.1, "C7 a slow cap stops at the rock (somewhere to hide)")
	_check(behind.size() >= 2, "C7 a fast cap can hop the rock and land behind it")
	_check(stuck.is_empty(), "C7 no cap stays sitting on a rock")

	print("COURSE HARNESS ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)


func _wait_door(door: Mover, open: bool) -> void:
	# Wait for the start of the door's shut (or open) hold, so it stays that way while the cap gets there.
	var start := door.hold_shut + (1.0 - door.hold_open - door.hold_shut) * 0.5 if open else 0.0
	for t in 2000:
		var u := fposmod(door.time / door.period + door.offset, 1.0)
		if u >= start + 0.01 and u < start + 0.04:
			return
		await get_tree().physics_frame


func _impulse_for(kind: CapType, distance: float) -> float:
	var low := 0.1
	var high := 8.0
	for i in 18:
		var mid := (low + high) * 0.5
		if FlickInput.predict_slide_distance(kind, mid) < distance:
			low = mid
		else:
			high = mid
	return high


func _shot(from: Vector3, angle_deg: float, power: float, kind: CapType) -> Dictionary:
	return {"from": Vector2(from.x, from.z), "start": from, "angle": angle_deg, "power": power, "kind": kind}


func _make_cap(at: Vector3, kind: CapType) -> CapPhysics:
	var cap: CapPhysics = CAP_SCENE.instantiate()
	cap.build_visual = false
	cap.cap_type = kind
	add_child(cap)
	cap.collision_mask = 1
	cap.reset_to(at)
	return cap


## Fire every shot at once (each its own cap) and wait until all have settled (or fallen).
func _run(shots: Array, max_ticks: int = 1300, keep_peak: bool = false, track_exit: bool = false) -> void:
	for j in shots:
		j["cap"] = _make_cap(j.start, j.kind)
		j["captured"] = false
		j["last_in"] = j.start
		j["peak"] = 0.0
	await _ticks(3)
	for j in shots:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, -deg_to_rad(j.angle))
		(j.cap as CapPhysics).shoot(dir * j.power)
	for t in max_ticks:
		await get_tree().physics_frame
		var moving := false
		for j in shots:
			var cap: CapPhysics = j.cap
			if course.hole.is_captured(cap):
				j.captured = true
			if not course.is_out(cap):
				j.last_in = cap.global_position
				if track_exit: course.track(cap)
			j.peak = maxf(j.peak, cap.global_position.y - cap.rest_height())
			if cap.is_shooting and not course.has_fallen(cap):
				moving = true
		if not moving and (not keep_peak or t > 200):
			break
	for j in shots:
		var cap: CapPhysics = j.cap
		j["end"] = cap.global_position
		j["out"] = course.is_out(cap)
		if cap.last_timed_out:
			print("   timeout: from %s at %.0f deg power %.1f, ended %s" % [j.from, j.angle, j.power, cap.global_position])
	for j in shots:
		if not j.out:
			(j.cap as Node).queue_free()


func _count_out(shots: Array) -> int:
	return shots.filter(func(j: Dictionary) -> bool: return j.out).size()


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		failures += 1
