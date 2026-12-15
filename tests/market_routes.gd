extends "res://tests/course_harness.gd"
## Physical crossing checks use actual impulses, losses and collision. No aiming bot.
func _ready() -> void:
	course = COURSE.instantiate()
	course.build_visuals = false
	add_child(course)
	await _ticks(4)
	var shots: Array[Dictionary] = []
	for leg in [[9,0,9,7.9],[26.5,0,26.5,4.7],[26.5,4.7,29,4.7],[29,4.7,29,11.4],[29,4.7,33,4.7]]:
		var a := Vector3(leg[0],0,leg[1])
		var b := Vector3(leg[2],0,leg[3])
		for direction in [[a,b],[b,a]]:
			var delta: Vector3 = direction[1]-direction[0]
			var impulse := _impulse_for(LIGHT,delta.length())
			var shot := _shot(direction[0],rad_to_deg(atan2(delta.z,delta.x)),impulse,LIGHT)
			shot.target = direction[1]
			shots.append(shot)
	await _run(shots)
	for j in shots:
		_check(not j.out and j.end.distance_to(j.target) < 0.28,"cross %s to %s, stopped %s" % [j.start,j.target,j.end])
	var covered: Array[Dictionary] = [_shot(Vector3(26.5,0,5.65),0,5.0,LIGHT)]
	await _run(covered)
	_check(covered[0].end.x < 27.15, "the crate physically stops a direct shot")
	var hunter := Vector3(26.5,0,5.65)
	var targets: Array[Vector3] = [Vector3(29.5,0,5.65)]
	var aim: Vector3 = course.paths.chase(hunter,targets)
	_check(absf(aim.z-hunter.z) > 0.5, "hunt camera routes around cover %s" % aim)
	targets.assign([Vector3(9,0,9)])
	var turn: Vector3 = course.paths.chase(Vector3(13.5,0,0),targets)
	_check(absf(turn.z)<0.6 and turn.x < 10, "turns towards Lime instead of aiming over the drop %s" % turn)
	print("MARKET ROUTES ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
