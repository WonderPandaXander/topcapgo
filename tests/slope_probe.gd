extends Node3D
## Physics probe for slopes with the flat-sliding (tilt-locked) cap. Builds a trimesh floor that is flat, then
## rises or falls at a given angle, then flat again, and fires caps along it. Reports tilt, creep at rest,
## snags at the joins and whether a soft shot slides back down. Run headless:
##   $GODOT --headless --path . res://tests/slope_probe.tscn

const CAP_SCENE := preload("res://scenes/actors/bottle_cap.tscn")
const LIGHT := preload("res://config/caps/light.tres")
const HEAVY := preload("res://config/caps/heavy.tres")

var lanes: Array[Dictionary] = []


func _ready() -> void:
	var z := 0.0
	# angle (deg, + = uphill in +X), floor friction, cap type, impulse, label
	for spec in [
		[3.0, 1.0, LIGHT, 8.0, "3 up max sharp", 0.0], [3.0, 1.0, LIGHT, 8.0, "3 up max curve1", 1.0],
		[3.0, 1.0, LIGHT, 8.0, "3 up max curve3", 3.0], [6.0, 1.0, LIGHT, 8.0, "6 up max curve3", 3.0],
		[12.0, 1.0, LIGHT, 8.0, "12 up max curve3", 3.0], [12.0, 0.1, LIGHT, 8.0, "12 slip max curve3", 3.0],
		[12.0, 0.1, HEAVY, 8.0, "12 slip heavy max curve3", 3.0], [12.0, 0.1, LIGHT, 3.0, "12 slip soft curve3", 3.0],
		[2.0, 1.0, LIGHT, 4.0, "2 up mid curve3", 3.0], [-3.0, 1.0, LIGHT, 8.0, "3 down max curve3", 3.0],
		[0.0, 1.0, LIGHT, 8.0, "flat max", 0.0],
	]:
		lanes.append(_lane(z, spec))
		z += 4.0
	for i in 1500:
		await get_tree().physics_frame
	var ok := true
	for l in lanes:
		var cap: CapPhysics = l.cap
		var p := cap.global_position
		var line := "%-28s x %6.2f -> %6.2f  y %6.3f  tilt %.2f  creep %.4f  timeout %s  min_x %.2f" % [
			l.label, l.start_x, p.x, p.y, l.max_tilt, l.creep, cap.last_timed_out, l.min_x] + "  v %.2f -> %.2f  max_x %.2f" % [l.get("v_before", -1.0), l.get("v_after", -1.0), l.get("max_x", 0.0)]
		print(line)
		if l.max_tilt > 2.0 or cap.last_timed_out:
			ok = false
	print("SLOPE PROBE ", "PASS" if ok else "CHECK")
	get_tree().quit(0)


func _lane(z: float, spec: Array) -> Dictionary:
	var angle: float = spec[0]
	var friction: float = spec[1]
	# Flat 4, slope 4 long, flat 4. Heights continuous.
	var curve: float = spec[5] if spec.size() > 5 else 0.0
	var faces := PackedVector3Array()
	var step := 0.1
	var x := -6.0
	while x < 8.0 - 1e-6:
		var x1 := x + step
		var a := Vector3(x, _h(x, angle, curve), z - 1.5)
		var b := Vector3(x1, _h(x1, angle, curve), z - 1.5)
		var c := Vector3(x1, _h(x1, angle, curve), z + 1.5)
		var d := Vector3(x, _h(x, angle, curve), z + 1.5)
		faces.append_array([a, b, c, a, c, d])
		x = x1
	var rise := _h(0.0, angle, curve)
	var body := StaticBody3D.new()
	var mat := PhysicsMaterial.new()
	mat.friction = friction
	body.physics_material_override = mat
	var col := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	col.shape = shape
	body.add_child(col)
	add_child(body)
	var cap: CapPhysics = CAP_SCENE.instantiate()
	cap.build_visual = false
	cap.cap_type = spec[2]
	add_child(cap)
	var mode := OS.get_environment("PROBE_SHAPE")
	if mode == "prism" or mode == "rounded":
		var pts := PackedVector3Array()
		var n := 24
		for i in n:
			var a := TAU * i / n
			var d := Vector3(cos(a), 0, sin(a))
			if mode == "rounded":
				pts.append(d * cap.radius + Vector3(0, cap.height * 0.5, 0))
				pts.append(d * cap.radius + Vector3(0, -cap.height * 0.1, 0))
				pts.append(d * (cap.radius - 0.03) + Vector3(0, -cap.height * 0.5, 0))
			else:
				pts.append(d * cap.radius + Vector3(0, cap.height * 0.5, 0))
				pts.append(d * cap.radius + Vector3(0, -cap.height * 0.5, 0))
		var conv := ConvexPolygonShape3D.new()
		conv.points = pts
		(cap.get_node("Collider") as CollisionShape3D).shape = conv
	var start_x := -5.0 if spec[3] > 0.0 else 0.0
	var start_h := 0.0 if start_x < -2.0 else rise
	cap.reset_to(Vector3(start_x, start_h + 0.005, z))
	var lane := {"cap": cap, "label": spec[4], "start_x": start_x, "max_tilt": 0.0, "creep": 0.0, "min_x": 99.0, "rest": Vector3.ZERO, "rest_t": 0}
	_run(lane, float(spec[3]))
	return lane


func _run(lane: Dictionary, impulse: float) -> void:
	var cap: CapPhysics = lane.cap
	for i in 30:
		await get_tree().physics_frame
	if impulse > 0.0:
		cap.shoot(Vector3.RIGHT * impulse)
	var rest_ticks := 0
	var rest_at := Vector3.ZERO
	for i in 1400:
		await get_tree().physics_frame
		lane.max_tilt = maxf(lane.max_tilt, cap.tilt_deg())
		lane.min_x = minf(lane.min_x, cap.global_position.x)
		lane["max_x"] = maxf(lane.get("max_x", -99.0), cap.global_position.x)
		var x := cap.global_position.x
		if x > -2.6 and not lane.has("v_before"):
			lane["v_before"] = cap.linear_velocity.length()
		if x > -1.4 and not lane.has("v_after"):
			lane["v_after"] = cap.linear_velocity.length()
		var v := cap.linear_velocity.length()
		if v < 0.02:
			if rest_ticks == 0:
				rest_at = cap.global_position
			rest_ticks += 1
			if rest_ticks > 240:
				lane.creep = maxf(lane.creep, cap.global_position.distance_to(rest_at))
		else:
			rest_ticks = 0


## Height: flat until x = -2, then the slope; the change of gradient is spread over `curve` units (a vertical curve).
func _h(x: float, angle: float, curve: float) -> float:
	var g := tan(deg_to_rad(angle))
	var u := x + 2.0
	if u <= 0.0:
		return 0.0
	if curve <= 0.0:
		return g * minf(u, 4.0)
	if u < curve:
		return g * u * u / (2.0 * curve)
	return g * (curve * 0.5 + minf(u - curve, 4.0))
