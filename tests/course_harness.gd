extends Node3D
## Physics checks for journey courses (Back Yard to School Gate). Caps in one sweep don't touch each other
## (they only collide with the course), so a whole sweep runs at once.
##   $GODOT --headless --path . res://tests/course_harness.tscn
## Checks:
##   C1 no shot from the tee gets past the yard gate
##   C2 no shot from the alley mouth reaches the dirt road
##   C3 no shot from the alley corner or the road gets through the school gate onto the schoolyard... except
##      through the gate itself from right in front of it (info)
##   C4 no one-shot hole from anywhere outside the schoolyard
##   C5 caps cross the seams between floor pieces (different friction) without catching
##   C6 the hole on the course: gentle shot in, lip graze out
##   C7 out of bounds puts the cap back on the course next to where it left, never in the drain or another place
const CAP_SCENE := preload("res://scenes/actors/bottle_cap.tscn")
const LIGHT := preload("res://config/caps/light.tres")
const HEAVY := preload("res://config/caps/heavy.tres")
const COURSE := preload("res://scenes/courses/back_yard_to_school_gate.tscn")

var course: Course
var failures := 0


func _ready() -> void:
	course = COURSE.instantiate()
	course.build_visuals = false
	course.edge_query_mask = 1
	add_child(course)
	await _ticks(2)
	print("TOPCAPGO course harness | %s | route %.1f units | par %d" % [course.course_name, course.route_length(), course.par])

	# C1: from every tee spot, every 5 degrees, two powers, both caps.
	var shots: Array[Dictionary] = []
	for s in course.starts:
		for a in 72:
			for kind in [LIGHT, HEAVY]:
				for power in [8.0, 5.0]:
					shots.append(_shot(s.global_position, a * 5.0, power, kind))
	await _run(shots)
	var past_gate := shots.filter(func(j: Dictionary) -> bool: return j.end.x > 5.6 and not j.out)
	var farthest := 0.0
	for j in shots:
		if not j.out:
			farthest = maxf(farthest, j.end.x)
	print("C1 tee: %d shots, %d out, farthest east x %.2f (gate at 5.0-5.6)" % [shots.size(), _count_out(shots), farthest])
	_check(past_gate.is_empty(), "C1 no shot from the tee gets past the yard gate")

	# C2: from just inside the alley, any direction, max power.
	shots = []
	for a in 72:
		for kind in [LIGHT, HEAVY]:
			shots.append(_shot(Vector3(7, 0, 24.75), a * 5.0, 8.0, kind))
	await _run(shots)
	var on_road := shots.filter(func(j: Dictionary) -> bool: return not j.out and j.end.z < 13.0)
	print("C2 alley mouth: %d shots, %d out, farthest east x %.2f" % [shots.size(), _count_out(shots), _max_of(shots, "x")])
	_check(on_road.is_empty(), "C2 no shot from the alley mouth reaches the dirt road")

	# C3 + C4: from the alley corner and points on the road, any direction, three powers, both caps.
	shots = []
	for p in [Vector3(42.75, 0, 14), Vector3(42.75, 0, 11), Vector3(40, 0, 4), Vector3(35, 0, 10), Vector3(25, 0, 10), Vector3(25, 0, 3)]:
		for a in 72:
			for kind in [LIGHT, HEAVY]:
				for power in [8.0, 5.5, 3.5]:
					shots.append(_shot(p, a * 5.0, power, kind))
	await _run(shots)
	var into_school := shots.filter(func(j: Dictionary) -> bool: return not j.out and j.end.z < 0.85)
	var holed := shots.filter(func(j: Dictionary) -> bool: return j.captured)
	print("C3 road: %d shots, %d out, %d end in the schoolyard, %d holed" % [shots.size(), _count_out(shots), into_school.size(), holed.size()])
	for j in into_school.slice(0, 5):
		print("   through the gate from %s at %.0f deg power %.1f" % [j.from, j.angle, j.power])
	_check(holed.is_empty(), "C4 no one-shot hole from the road")
	shots = []
	for a in 72:
		for kind in [LIGHT, HEAVY]:
			for power in [8.0, 5.0, 3.0, 2.0]:
				shots.append(_shot(Vector3(20.25, 0, 2.5), a * 5.0, power, kind))
	await _run(shots)
	holed = shots.filter(func(j: Dictionary) -> bool: return j.captured)
	print("C4 info: from right in front of the school gate, %d of %d shots go in the hole" % [holed.size(), shots.size()])

	# C5: seams between floor bodies (concrete -> tiles -> concrete -> dirt).
	shots = []
	for kind in [LIGHT, HEAVY]:
		for power in [2.0, 3.04, 5.0, 8.0]:
			shots.append(_shot(Vector3(2.0, 0, 24.75), 0.0, power, kind))       # yard -> alley (through the gate)
			shots.append(_shot(Vector3(42.75, 0, 24.5), 270.0, power, kind))    # alley -> corner
			shots.append(_shot(Vector3(42.75, 0, 15.0), 270.0, power, kind))    # corner -> road
	await _run(shots)
	var caught := 0
	for j in shots:
		var expected := FlickInput.predict_slide_distance(j.kind, j.power)
		var got: float = j.start.distance_to(j.end)
		# A seam that catches stops a cap dead just past it; friction changes legitimately change the distance.
		var ratio := got / expected
		if ratio < 0.5:
			caught += 1
			print("   short: from %s power %.1f %s: %.2f of predicted %.2f" % [j.from, j.power, j.kind.display_name, got, expected])
	_check(caught == 0, "C5 caps cross the seams between floor pieces without catching")

	# C6: the hole on the course.
	shots = []
	var h := course.hole.global_position
	for kind in [LIGHT, HEAVY]:
		shots.append(_shot(h + Vector3(-1.2, 0, 0), 0.0, _impulse_for(kind, 1.2), kind))
		var g := _shot(h + Vector3(-1.2, 0, 0.40), 0.0, _impulse_for(kind, 1.7), kind)
		g["graze"] = true
		shots.append(g)
	await _run(shots)
	var ok6 := true
	for j in shots:
		if j.captured == j.has("graze"):
			ok6 = false
		print("   hole %s %s captured=%s" % ["graze" if j.has("graze") else "gentle", j.kind.display_name, j.captured])
	_check(ok6, "C6 gentle shot in, lip graze out")

	# C7: out of bounds placement.
	shots = []
	for spec in [[Vector3(20, 0, 26.0), 90.0, 4.0], [Vector3(43.5, 0, 25.5), 60.0, 6.0], [Vector3(30, 0, 11.5), 90.0, 6.0],
			[Vector3(-20, 0, 30), 90.0, 5.0], [Vector3(25, 0, -9), 270.0, 6.0], [Vector3(18, 0, 3), 180.0, 8.0], [Vector3(42, 0, 2), 270.0, 6.0]]:
		for kind in [LIGHT, HEAVY]:
			shots.append(_shot(spec[0], spec[1], spec[2], kind))
	await _run(shots)
	var ok7 := true
	for j in shots:
		if not j.out:
			continue
		var cap: CapPhysics = j.cap
		var exit_point: Vector3 = j.last_in
		var placed := course.place_back_if_out(cap)
		var p := cap.global_position
		var good: bool = placed and not course.is_out(cap) and course.hazard_at(p) == null \
				and Vector2(p.x - exit_point.x, p.z - exit_point.z).length() < 0.8 \
				and course.place_at(p) == course.place_at(exit_point)
		print("   %s out from %s: left at (%.2f, %.2f), placed at (%.2f, %.2f) in %s %s" % [j.kind.display_name, j.from,
				exit_point.x, exit_point.z, p.x, p.z, course.place_at(p), "ok" if good else "BAD"])
		ok7 = ok7 and good
	_check(ok7 and _count_out(shots) >= 8, "C7 out of bounds goes back next to where it left (%d outs)" % _count_out(shots))

	print("COURSE HARNESS ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)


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


## Fire every shot at once (each its own cap) and wait until all have settled.
func _run(shots: Array) -> void:
	for j in shots:
		var cap: CapPhysics = CAP_SCENE.instantiate()
		cap.build_visual = false
		cap.cap_type = j.kind
		add_child(cap)
		cap.collision_mask = 1  # the course only, not the other caps in the sweep
		cap.reset_to(j.start)
		j["cap"] = cap
		j["captured"] = false
		j["last_in"] = j.start
	await _ticks(3)
	for j in shots:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, -deg_to_rad(j.angle))
		(j.cap as CapPhysics).shoot(dir * j.power)
	for t in 1300:
		await get_tree().physics_frame
		var moving := false
		for j in shots:
			var cap: CapPhysics = j.cap
			if course.hole.is_captured(cap):
				j.captured = true
			if not course.is_out(cap):
				j.last_in = cap.global_position
			if cap.is_shooting:
				moving = true
		if not moving:
			break
	for j in shots:
		var cap: CapPhysics = j.cap
		j["end"] = cap.global_position
		j["out"] = course.is_out(cap)
		if cap.last_timed_out:
			print("   timeout from %s" % j.from)
	# Free them next frame, except the ones C7 still needs.
	for j in shots:
		if not j.out:
			(j.cap as Node).queue_free()


func _count_out(shots: Array) -> int:
	return shots.filter(func(j: Dictionary) -> bool: return j.out).size()


func _max_of(shots: Array, axis: String) -> float:
	var m := -INF
	for j in shots:
		if not j.out:
			m = maxf(m, j.end.x if axis == "x" else j.end.z)
	return m


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		failures += 1
