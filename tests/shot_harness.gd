extends Node3D
## M1 repeatable shot harness. Runs headless and quits with 0 (pass) or 1 (fail).
##
## Every case is fired shots_per_case times, each on a fresh cap in its own copy of the yard
## (copies sit far apart in one physics world, so they never touch). All shots run at once so
## the harness finishes in about one max_settle_time of real time.

const CAP_SCENE := preload("res://scenes/actors/bottle_cap.tscn")
const YARD_SCENE := preload("res://scenes/yard.tscn")

@export var cap_types: Array[CapType] = [
	preload("res://config/caps/light.tres"),
	preload("res://config/caps/heavy.tres"),
]
@export var tuning: FlickTuning = preload("res://config/flick_tuning.tres")
@export var shots_per_case: int = 30
@export var power_names: PackedStringArray = ["low", "mid", "max"]
@export var power_levels: PackedFloat32Array = [0.15, 0.5, 1.0]
## Open lane along +X: no wall in the way until the far perimeter.
@export var lane_spawn: Vector3 = Vector3(-5.5, 0.0, 2.5)
@export var lane_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
## Max power straight into the inner wall.
@export var wall_spawn: Vector3 = Vector3(-1.0, 0.0, -2.0)
@export var wall_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
@export var yard_spacing: float = 30.0
@export var rest_ticks_before_shot: int = 30
## Hard stop for the whole run (seconds of physics time) in case something hangs.
@export var run_timeout: float = 30.0

@export_group("Pass thresholds")
@export var max_tilt_limit_deg: float = 2.0
@export var max_stddev_ratio: float = 0.03
@export var min_type_difference: float = 0.15

var _cases: Array[Dictionary] = []
var _caps: Array[CapPhysics] = []
var _ticks: int = 0
var _time: float = 0.0
var _fired: bool = false
var _done: bool = false


func _ready() -> void:
	var engine_name := str(ProjectSettings.get_setting("physics/3d/physics_engine"))
	print("TOPCAPGO M1 shot harness | Godot %s | physics engine: %s | %d Hz" % [
		Engine.get_version_info().string, engine_name, Engine.physics_ticks_per_second])
	var slot := 0
	for type in cap_types:
		for i in power_levels.size():
			_add_case(type, power_names[i], power_levels[i], lane_spawn, lane_direction, false, slot)
			slot += shots_per_case
		_add_case(type, "max_into_wall", 1.0, wall_spawn, wall_direction, true, slot)
		slot += shots_per_case
	print("Firing %d shots (%d cases x %d)..." % [_caps.size(), _cases.size(), shots_per_case])


func _add_case(type: CapType, power_name: String, power: float, spawn: Vector3, dir: Vector3, into_wall: bool, first_slot: int) -> void:
	var case_index := _cases.size()
	var impulse := tuning.impulse_from_power(power)
	_cases.append({
		"cap": type.display_name, "type": type, "power": power_name, "t": power, "impulse": impulse,
		"dir": dir.normalized(), "into_wall": into_wall, "shots": [] as Array[Dictionary],
	})
	var grid := ceili(sqrt(float(cap_types.size() * (power_levels.size() + 1) * shots_per_case)))
	for s in shots_per_case:
		var slot := first_slot + s
		var offset := Vector3(float(slot % grid) * yard_spacing, 0.0, float(slot / grid) * yard_spacing)
		var yard := YARD_SCENE.instantiate() as Yard
		yard.build_visuals = false
		yard.position = offset
		add_child(yard)
		var cap := CAP_SCENE.instantiate() as CapPhysics
		cap.build_visual = false
		cap.cap_type = type
		add_child(cap)
		cap.reset_to(offset + spawn)
		cap.set_meta("case", case_index)
		cap.set_meta("yard", yard)
		_caps.append(cap)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_ticks += 1
	_time += delta
	if not _fired and _ticks >= rest_ticks_before_shot:
		_fired = true
		for cap in _caps:
			var c: Dictionary = _cases[cap.get_meta("case")]
			cap.set_meta("start_tilt", cap.tilt_deg())
			cap.shoot((c["dir"] as Vector3) * float(c["impulse"]))
		return
	if not _fired:
		return
	var all_settled := true
	for cap in _caps:
		cap.set_meta("max_spin", maxf(float(cap.get_meta("max_spin", 0.0)), absf(cap.angular_velocity.y)))
		# Wall rebound: shot speed just before the cap turns back vs. speed just after.
		var along := cap.linear_velocity.dot(cap.last_shot_direction)
		if along > 0.0 and not cap.has_meta("rebound_out"):
			cap.set_meta("rebound_in", along)
		elif along < 0.0 and cap.has_meta("rebound_in"):
			cap.set_meta("rebound_out", maxf(float(cap.get_meta("rebound_out", 0.0)), -along))
		if cap.is_shooting:
			all_settled = false
	if all_settled or _time > run_timeout:
		_done = true
		_report(not all_settled)


func _report(run_timed_out: bool) -> void:
	for cap in _caps:
		var c: Dictionary = _cases[cap.get_meta("case")]
		var yard := cap.get_meta("yard") as Yard
		var local := cap.global_position - yard.position
		var tunnel := not yard.contains_local(local)
		if c["into_wall"]:
			# Past the inner wall's far face, or anywhere outside the yard, is a tunnel.
			tunnel = tunnel or local.x > yard.inner_wall_center.x
		(c["shots"] as Array).append({
			"distance": cap.last_distance,
			"settle": cap.last_duration,
			"tilt": maxf(cap.max_tilt_deg, float(cap.get_meta("start_tilt"))),
			"timeout": cap.last_timed_out or cap.is_shooting,
			"tunnel": tunnel,
			"spin": float(cap.get_meta("max_spin", 0.0)),
			"rebound": float(cap.get_meta("rebound_out", 0.0)) / maxf(float(cap.get_meta("rebound_in", 0.0)), 0.0001),
		})

	var rows: Array[Dictionary] = []
	for c in _cases:
		var shots: Array = c["shots"]
		var dists: Array[float] = []
		var settle_sum := 0.0
		var settle_max := 0.0
		var tilt_max := 0.0
		var timeouts := 0
		var tunnels := 0
		var spin_max := 0.0
		var rebound_sum := 0.0
		for s in shots:
			rebound_sum += float(s["rebound"])
			spin_max = maxf(spin_max, float(s["spin"]))
			dists.append(float(s["distance"]))
			settle_sum += float(s["settle"])
			settle_max = maxf(settle_max, float(s["settle"]))
			tilt_max = maxf(tilt_max, float(s["tilt"]))
			timeouts += 1 if s["timeout"] else 0
			tunnels += 1 if s["tunnel"] else 0
		var mean := _mean(dists)
		rows.append({
			"cap": c["cap"], "power": c["power"], "impulse": c["impulse"], "into_wall": c["into_wall"],
			"mean": mean, "std": _stddev(dists, mean), "mean_settle": settle_sum / maxf(shots.size(), 1),
			"max_settle": settle_max, "tilt": tilt_max, "timeouts": timeouts, "tunnels": tunnels,
			"spin": spin_max,
			"rebound": rebound_sum / maxf(shots.size(), 1),
			"guide": FlickInput.predict_slide_distance(c["type"], c["impulse"]) * tuning.preview_scale,
		})

	# Table.
	var header := "%-6s %-14s %8s %10s %10s %10s %10s %10s %9s %7s %10s %9s %8s" % [
		"cap", "power", "impulse", "mean_dist", "std_dist", "mean_set", "max_set", "max_tilt", "timeouts", "tunnels", "guide_pred", "max_spin", "rebound"]
	print("")
	print(header)
	print("-".repeat(header.length()))
	for r in rows:
		print("%-6s %-14s %8.2f %10.3f %10.4f %10.2f %10.2f %10.3f %9d %7d %10.3f %9.2f %8s" % [
			r["cap"], r["power"], r["impulse"], r["mean"], r["std"], r["mean_settle"], r["max_settle"],
			r["tilt"], r["timeouts"], r["tunnels"], r["guide"], r["spin"],
			("%.3f" % r["rebound"]) if r["into_wall"] else "-"])
	print("(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;")
	print(" rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)")

	_write_csv(rows)

	# Checks.
	var failures: PackedStringArray = []
	if run_timed_out:
		failures.append("run hit the %.0f s harness timeout" % run_timeout)
	var total_timeouts := 0
	var total_tunnels := 0
	var worst_tilt := 0.0
	for r in rows:
		total_timeouts += int(r["timeouts"])
		total_tunnels += int(r["tunnels"])
		worst_tilt = maxf(worst_tilt, float(r["tilt"]))
	var c1 := total_timeouts == 0
	var c2 := worst_tilt < max_tilt_limit_deg
	var c3 := true
	var c3_detail := ""
	for r in rows:
		if r["into_wall"]:
			continue  # Repeatability is judged on clean shots; wall shots are checked for tunnels.
		var ratio := float(r["std"]) / maxf(float(r["mean"]), 0.0001)
		if ratio >= max_stddev_ratio:
			c3 = false
			c3_detail += " %s/%s=%.2f%%" % [r["cap"], r["power"], ratio * 100.0]
	var c4 := total_tunnels == 0
	var c5 := true
	var c5_detail := ""
	for pname in power_names:
		var light := _find_row(rows, cap_types[0].display_name, pname)
		var heavy := _find_row(rows, cap_types[cap_types.size() - 1].display_name, pname)
		var a := float(light["mean"])
		var b := float(heavy["mean"])
		var diff := absf(a - b) / maxf(maxf(a, b), 0.0001)
		c5_detail += " %s=%.1f%%" % [pname, diff * 100.0]
		if diff < min_type_difference:
			c5 = false

	print("")
	_print_check(1, c1, "every shot settles before max_settle_time (timeouts: %d)" % total_timeouts)
	_print_check(2, c2, "max_tilt_deg < %.1f (worst: %.3f)" % [max_tilt_limit_deg, worst_tilt])
	_print_check(3, c3, "stddev_distance < %.0f%% of mean%s" % [max_stddev_ratio * 100.0, ("; failing:" + c3_detail) if not c3 else ""])
	_print_check(4, c4, "no shot ends up past a wall (tunnels: %d)" % total_tunnels)
	_print_check(5, c5, "light vs heavy differ >= %.0f%% at equal impulse:%s" % [min_type_difference * 100.0, c5_detail])
	if not c1: failures.append("check 1 (timeouts)")
	if not c2: failures.append("check 2 (tilt)")
	if not c3: failures.append("check 3 (repeatability)")
	if not c4: failures.append("check 4 (tunnels)")
	if not c5: failures.append("check 5 (light vs heavy)")

	print("")
	if failures.is_empty():
		print("HARNESS PASS")
		get_tree().quit(0)
	else:
		print("HARNESS FAIL: " + ", ".join(failures))
		get_tree().quit(1)


func _print_check(n: int, ok: bool, text: String) -> void:
	print("[%s] %d. %s" % ["PASS" if ok else "FAIL", n, text])


func _find_row(rows: Array[Dictionary], cap_name: String, power_name: String) -> Dictionary:
	for r in rows:
		if r["cap"] == cap_name and r["power"] == power_name:
			return r
	return {"mean": 0.0}


func _write_csv(rows: Array[Dictionary]) -> void:
	var dir := ProjectSettings.globalize_path("res://tests/results")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("m1_harness.csv")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Could not write %s" % path)
		return
	f.store_line("cap,power,mean_distance,stddev_distance,mean_settle_s,max_settle_s,max_tilt_deg,timeouts,tunnels")
	for r in rows:
		f.store_line("%s,%s,%.4f,%.5f,%.3f,%.3f,%.4f,%d,%d" % [
			r["cap"], r["power"], r["mean"], r["std"], r["mean_settle"], r["max_settle"], r["tilt"], r["timeouts"], r["tunnels"]])
	f.close()
	print("Saved %s" % path)


static func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var s := 0.0
	for v in values:
		s += v
	return s / float(values.size())


static func _stddev(values: Array[float], mean: float) -> float:
	if values.size() < 2:
		return 0.0
	var s := 0.0
	for v in values:
		s += (v - mean) * (v - mean)
	return sqrt(s / float(values.size()))
