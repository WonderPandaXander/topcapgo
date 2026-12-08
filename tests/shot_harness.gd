extends Node3D
## Repeatable shot harness (M1 + M2). Runs headless and quits with 0 (pass) or 1 (fail).
##
## M1: every case is fired shots_per_case times, each on a fresh cap in its own copy of the sandbox yard.
## M2: surfaces, hole capture, out of bounds, routes into the hole court and the "no one-shot hole" sweep.
##     M2 caps share yard copies but don't collide with each other (collision mask = world only), so thousands
##     of shots run at once. Yard copies sit far apart in one physics world, so they never touch.

const CAP_SCENE := preload("res://scenes/actors/bottle_cap.tscn")
const SANDBOX_SCENE := preload("res://scenes/yards/sandbox_yard.tscn")
const ALLEY_SCENE := preload("res://scenes/yards/concrete_alley.tscn")

@export var cap_types: Array[CapType] = [
	preload("res://config/caps/light.tres"),
	preload("res://config/caps/heavy.tres"),
]
@export var tuning: FlickTuning = preload("res://config/flick_tuning.tres")
@export var yard_spacing: float = 30.0
@export var rest_ticks_before_shot: int = 30
## Hard stop for the whole run (seconds of physics time) in case something hangs.
@export var run_timeout: float = 40.0

@export_group("M1 cases (sandbox yard)")
@export var shots_per_case: int = 30
@export var power_names: PackedStringArray = ["low", "mid", "max"]
@export var power_levels: PackedFloat32Array = [0.15, 0.5, 1.0]
## Open lane along +X: no wall in the way until the far perimeter.
@export var lane_spawn: Vector3 = Vector3(-5.5, 0.0, 2.5)
@export var lane_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
## Max power straight into the inner wall, whose near face is at x = 1.85 and far face at wall_far_x.
@export var wall_spawn: Vector3 = Vector3(-1.0, 0.0, -2.0)
@export var wall_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
@export var wall_far_x: float = 2.0

@export_group("M2 surfaces (sandbox lane, mid power)")
@export var surfaces: Array[SurfaceType] = [
	preload("res://config/surfaces/smooth_concrete.tres"),
	preload("res://config/surfaces/rough_concrete.tres"),
	preload("res://config/surfaces/sand.tres"),
]
@export var surface_power: float = 0.5
## Each surface down the list must stop the same shot at least this much shorter than the one before.
@export var min_surface_difference: float = 0.10

@export_group("M2 hole (inside the court, hole at the yard origin)")
## Gentle shots start this far from the hole centre and aim straight at it.
@export var approach_distance: float = 1.0
## Predicted slide past the hole centre for the gentle shots that must drop in.
@export var gentle_overshoots: PackedFloat32Array = [0.0, 0.5]
## Sideways offset of the lip-graze shots: the cap's edge stays on the flat floor past the bevel.
@export var graze_offset: float = 0.40
## Caps placed at rest with their centre this far from the hole centre, hanging over the lip. Must stay out.
@export var lip_rest_offsets: PackedFloat32Array = [0.38, 0.45]
## Info only: rest offsets scanned to show where the lip stops holding a cap.
@export var lip_scan_offsets: PackedFloat32Array = [0.24, 0.27, 0.3, 0.33, 0.36, 0.39]
## Power ladder for the pass-over table (info), the top one must pass over.
@export var pass_powers: PackedFloat32Array = [0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]

@export_group("M2 no one-shot sweep")
@export var sweep_angle_step_deg: float = 2.5
@export var sweep_powers: PackedFloat32Array = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]

@export_group("M2 routes into the court (spawn outside each entry, aim in)")
@export var route_names: PackedStringArray = ["east", "south", "west", "north"]
@export var route_spawns: PackedVector3Array = [Vector3(3.0, 0, -1.05), Vector3(1.05, 0, 3.0), Vector3(-3.0, 0, 1.05), Vector3(-1.05, 0, -3.0)]
@export var route_directions: PackedVector3Array = [Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1)]
@export var route_powers: PackedFloat32Array = [0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 1.0]
## Half size of the court's open inside (around the hole).
@export var court_half: float = 1.5
@export var min_routes: int = 2

@export_group("Pass thresholds")
@export var max_tilt_limit_deg: float = 2.0
@export var max_stddev_ratio: float = 0.03
@export var min_type_difference: float = 0.15
## How far a placed cap may sit from the expected edge spot.
@export var edge_tolerance: float = 0.08

var _cases: Array[Dictionary] = []
var _caps: Array[CapPhysics] = []
## Every M2 shot or placed cap: {cap, yard, group, ...}.
var _jobs: Array[Dictionary] = []
var _next_slot: int = 0
var _grid: int = 1
var _ticks: int = 0
var _time: float = 0.0
var _fired: bool = false
var _done: bool = false


func _ready() -> void:
	var engine_name := str(ProjectSettings.get_setting("physics/3d/physics_engine"))
	print("TOPCAPGO shot harness (M1 + M2) | Godot %s | physics engine: %s | %d Hz" % [
		Engine.get_version_info().string, engine_name, Engine.physics_ticks_per_second])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sweep-step="):
			sweep_angle_step_deg = float(arg.get_slice("=", 1))
	var sweep_angles := int(round(360.0 / sweep_angle_step_deg))
	_grid = ceili(sqrt(float(cap_types.size() * (power_levels.size() + 1) * shots_per_case + surfaces.size() + 4 + sweep_angles)))
	_add_m1_cases()
	_add_surface_jobs()
	_add_hole_jobs()
	_add_out_of_bounds_jobs()
	_add_route_jobs()
	_add_sweep_jobs(sweep_angles)
	var m2_shots := 0
	for j in _jobs:
		if j.has("impulse"):
			m2_shots += 1
	print("M1: %d shots (%d cases x %d). M2: %d shots + %d placed caps, in %d yard copies..." % [
		_caps.size(), _cases.size(), shots_per_case, m2_shots, _jobs.size() - m2_shots, _next_slot])


# --- Setup -------------------------------------------------------------------------------------------------------

func _slot_offset() -> Vector3:
	var slot := _next_slot
	_next_slot += 1
	return Vector3(float(slot % _grid) * yard_spacing, 0.0, float(slot / _grid) * yard_spacing)


func _new_yard(scene: PackedScene, extra: Array[Node] = []) -> Yard:
	var yard := scene.instantiate() as Yard
	yard.build_visuals = false
	yard.edge_query_mask = 1
	yard.position = _slot_offset()
	for n in extra:
		yard.add_child(n)
	add_child(yard)
	return yard


func _new_cap(type: CapType, at: Vector3, shared: bool) -> CapPhysics:
	var cap := CAP_SCENE.instantiate() as CapPhysics
	cap.build_visual = false
	cap.cap_type = type
	if shared:
		cap.collision_mask = 1  # world only: caps sharing a yard pass through each other
	add_child(cap)
	cap.reset_to(at)
	return cap


func _add_m1_cases() -> void:
	for type in cap_types:
		for i in power_levels.size():
			_add_case(type, power_names[i], power_levels[i], lane_spawn, lane_direction, false)
		_add_case(type, "max_into_wall", 1.0, wall_spawn, wall_direction, true)


func _add_case(type: CapType, power_name: String, power: float, spawn: Vector3, dir: Vector3, into_wall: bool) -> void:
	var case_index := _cases.size()
	_cases.append({
		"cap": type.display_name, "type": type, "power": power_name, "t": power, "impulse": tuning.impulse_from_power(power),
		"dir": dir.normalized(), "into_wall": into_wall, "shots": [] as Array[Dictionary],
	})
	for s in shots_per_case:
		var yard := _new_yard(SANDBOX_SCENE)
		var cap := _new_cap(type, yard.position + spawn, false)
		cap.set_meta("case", case_index)
		cap.set_meta("yard", yard)
		_caps.append(cap)


func _add_job(group: String, label: String, yard: Yard, type: CapType, local_spawn: Vector3, dir: Vector3, power: float, extra: Dictionary = {}) -> Dictionary:
	var cap := _new_cap(type, yard.to_global(local_spawn), true)
	var job := {
		"group": group, "label": label, "yard": yard, "cap": cap, "type": type.display_name,
		"spawn": local_spawn, "captured": false, "lip": false, "out": false, "settled": false,
		"first_pass_captured": false, "passed": false,
	}
	if power >= 0.0:
		job["dir"] = dir.normalized()
		job["impulse"] = tuning.impulse_from_power(power) if not extra.has("impulse") else float(extra["impulse"])
		job["power"] = power
	job.merge(extra, true)
	cap.shot_settled.connect(func(_d: float, _p: float, _t: float) -> void: _on_job_settled(job))
	_jobs.append(job)
	return job


func _add_surface_jobs() -> void:
	for surface in surfaces:
		var zone := SurfaceZone.new()
		zone.surface = surface
		zone.size = Vector2(14.0, 8.0)
		var extra: Array[Node] = [zone]
		var yard := _new_yard(SANDBOX_SCENE, extra)
		for type in cap_types:
			_add_job("surface", surface.display_name, yard, type, lane_spawn, lane_direction, surface_power, {"surface": surface.display_name})


## Impulse whose straight slide on smooth concrete is `distance` (binary search on the guide's prediction).
func _impulse_for_slide(type: CapType, distance: float) -> float:
	var lo := 0.0
	var hi := tuning.max_impulse * 2.0
	for i in 40:
		var mid := (lo + hi) * 0.5
		if FlickInput.predict_slide_distance(type, mid) < distance:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


func _add_hole_jobs() -> void:
	var yard := _new_yard(ALLEY_SCENE)
	var h := Vector3.ZERO  # hole at the alley origin
	for type in cap_types:
		for over in gentle_overshoots:
			_add_job("gentle", "stop %.1f past centre" % over, yard, type, h + Vector3(-approach_distance, 0, 0), Vector3.RIGHT, 0.0,
				{"impulse": _impulse_for_slide(type, approach_distance + over)})
		for over in [0.0, 0.5]:
			_add_job("graze", "offset %.2f, stop %.1f past" % [graze_offset, over], yard, type, h + Vector3(-approach_distance, 0, graze_offset),
				Vector3.RIGHT, 0.0, {"impulse": _impulse_for_slide(type, approach_distance + over)})
		for off in lip_rest_offsets:
			_add_job("lip_rest", "rest %.2f from centre" % off, yard, type, h + Vector3(off, 0, 0), Vector3.ZERO, -1.0)
		for off in lip_scan_offsets:
			_add_job("lip_scan", "%.2f" % off, yard, type, h + Vector3(off, 0, 0), Vector3.ZERO, -1.0)
		for p in pass_powers:
			_add_job("pass", "power %.1f" % p, yard, type, h + Vector3(-1.2, 0, 0), Vector3.RIGHT, p)


func _add_out_of_bounds_jobs() -> void:
	var yard := _new_yard(ALLEY_SCENE)
	var half := yard.size * 0.5
	for type in cap_types:
		var inset := 0.25 + yard.edge_padding
		for p in [0.7, 1.0]:
			_add_job("out", "north edge, power %.1f" % p, yard, type, Vector3(3.0, 0, -4.0), Vector3.FORWARD, p,
				{"expect": Vector3(3.0, 0, -half.y + inset)})
		_add_job("out", "corner, max", yard, type, Vector3(6.0, 0, 3.0), Vector3(1, 0, 1), 1.0,
			{"expect": Vector3(half.x - inset, 0, half.y - inset)})
		_add_job("out", "off the world, from the apron", yard, type, Vector3(half.x + yard.apron_width - 0.2, 0, 0.0), Vector3.RIGHT, 0.6,
			{"expect": Vector3(half.x - inset, 0, 0.0)})
	# A block on the edge line: the nearest edge spot is taken, so the cap goes to the nearest free one beside it.
	var blocker := Block.new()
	blocker.name = "EdgeBlocker"
	blocker.size = Vector3(1.2, 0.5, 0.6)
	blocker.position = Vector3(0.0, 0.0, -4.6)
	var extra: Array[Node] = [blocker]
	var yard2 := _new_yard(ALLEY_SCENE, extra)
	for type in cap_types:
		_add_job("out", "nearest spot blocked", yard2, type, Vector3(0.3, 0, -6.0), Vector3.FORWARD, 0.4,
			{"expect_x_min": 0.6 + 0.25 + yard2.edge_padding})


func _add_route_jobs() -> void:
	var yard := _new_yard(ALLEY_SCENE)
	for r in route_names.size():
		for type in cap_types:
			for p in route_powers:
				_add_job("route", route_names[r], yard, type, route_spawns[r], route_directions[r], p)


func _add_sweep_jobs(angles: int) -> void:
	for a in angles:
		var yard := _new_yard(ALLEY_SCENE)
		var ang := deg_to_rad(float(a) * sweep_angle_step_deg)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		for s in yard.starts:
			for type in cap_types:
				for p in sweep_powers:
					_add_job("sweep", "start %d" % s.number, yard, type, s.position, dir, p, {"angle": rad_to_deg(ang)})


# --- Run ---------------------------------------------------------------------------------------------------------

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
		for j in _jobs:
			if j.has("impulse"):
				var cap := j["cap"] as CapPhysics
				j["start_tilt"] = cap.tilt_deg()
				cap.shoot((j["dir"] as Vector3) * float(j["impulse"]))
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
	for j in _jobs:
		var cap := j["cap"] as CapPhysics
		if not cap.is_shooting:
			continue
		all_settled = false
		_track_hole(j)
	if all_settled or _time > run_timeout:
		_done = true
		_report(not all_settled)


func _track_hole(j: Dictionary) -> void:
	var cap := j["cap"] as CapPhysics
	var hole := (j["yard"] as Yard).hole
	if hole == null:
		return
	if hole.is_captured(cap):
		j["captured"] = true
		if not j["passed"]:
			j["first_pass_captured"] = true
	elif hole.overlaps_opening(cap):
		j["lip"] = true
	# Pass-over: the cap's centre is beyond the far side of the opening along the shot.
	if j.has("dir") and not j["passed"]:
		var along := (cap.global_position - hole.global_position).dot(j["dir"] as Vector3)
		if along > hole.config.radius + cap.radius:
			j["passed"] = true


func _on_job_settled(j: Dictionary) -> void:
	var cap := j["cap"] as CapPhysics
	var yard := j["yard"] as Yard
	_track_hole(j)
	if yard.hole != null and yard.hole.is_captured(cap):
		j["captured"] = true
	if not j["captured"]:
		j["out"] = yard.place_back_if_out(cap)
	j["settled"] = true


# --- Report ------------------------------------------------------------------------------------------------------

func _report(run_timed_out: bool) -> void:
	print("")
	print("Physics time %.1f s, %d ticks" % [_time, _ticks])
	var failures: PackedStringArray = []
	if run_timed_out:
		failures.append("run hit the %.0f s harness timeout" % run_timeout)
	# Caps placed at rest (never shot) are judged where they ended up.
	for j in _jobs:
		var hole := (j["yard"] as Yard).hole
		if not j.has("impulse") and hole != null:
			j["captured"] = hole.is_captured(j["cap"] as CapPhysics)
		var cap := j["cap"] as CapPhysics
		if j.has("impulse") and (cap.last_timed_out or cap.is_shooting):
			var p := (j["yard"] as Yard).to_local(cap.global_position)
			print("TIMEOUT: %s %s %s power %.2f angle %.1f, ended at (%.2f, %.3f, %.2f) on %s" % [j["group"], j["label"], j["type"],
				float(j.get("power", -1.0)), float(j.get("angle", 0.0)), p.x, p.y, p.z, (j["yard"] as Yard).surface_at(cap.global_position).display_name])
	_report_m1(failures)
	_report_m2(failures)
	print("")
	if failures.is_empty():
		print("HARNESS PASS")
		get_tree().quit(0)
	else:
		print("HARNESS FAIL: " + ", ".join(failures))
		get_tree().quit(1)


func _report_m1(failures: PackedStringArray) -> void:
	for cap in _caps:
		var c: Dictionary = _cases[cap.get_meta("case")]
		var yard := cap.get_meta("yard") as Yard
		var local := cap.global_position - yard.position
		var tunnel := not yard.contains_local(local) or local.y < -0.2
		if c["into_wall"]:
			# Past the inner wall's far face, or anywhere outside the yard, is a tunnel.
			tunnel = tunnel or local.x > wall_far_x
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

	print("")
	print("== M1: sandbox yard ==")
	var header := "%-6s %-14s %8s %10s %10s %10s %10s %10s %9s %7s %10s %9s %8s" % [
		"cap", "power", "impulse", "mean_dist", "std_dist", "mean_set", "max_set", "max_tilt", "timeouts", "tunnels", "guide_pred", "max_spin", "rebound"]
	print(header)
	print("-".repeat(header.length()))
	for r in rows:
		print("%-6s %-14s %8.2f %10.3f %10.4f %10.2f %10.2f %10.3f %9d %7d %10.3f %9.2f %8s" % [
			r["cap"], r["power"], r["impulse"], r["mean"], r["std"], r["mean_settle"], r["max_settle"],
			r["tilt"], r["timeouts"], r["tunnels"], r["guide"], r["spin"],
			("%.3f" % r["rebound"]) if r["into_wall"] else "-"])
	print("(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;")
	print(" rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)")

	_write_m1_csv(rows)

	var total_timeouts := 0
	var total_tunnels := 0
	var worst_tilt := 0.0
	for r in rows:
		total_timeouts += int(r["timeouts"])
		total_tunnels += int(r["tunnels"])
		worst_tilt = maxf(worst_tilt, float(r["tilt"]))
	# Checks 1 and 2 cover every M2 shot too.
	var m2_timeouts := 0
	var m2_worst_tilt := 0.0
	for j in _jobs:
		var cap := j["cap"] as CapPhysics
		if j.has("impulse") and (cap.last_timed_out or cap.is_shooting or not j["settled"]):
			m2_timeouts += 1
		m2_worst_tilt = maxf(m2_worst_tilt, maxf(cap.max_tilt_deg, float(j.get("start_tilt", 0.0))))
	var c1 := total_timeouts == 0 and m2_timeouts == 0
	var c2 := worst_tilt < max_tilt_limit_deg and m2_worst_tilt < max_tilt_limit_deg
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
	_print_check(1, c1, "every shot settles before max_settle_time (M1 timeouts: %d, M2 timeouts: %d)" % [total_timeouts, m2_timeouts])
	_print_check(2, c2, "max_tilt_deg < %.1f (M1 worst: %.3f, M2 worst: %.3f)" % [max_tilt_limit_deg, worst_tilt, m2_worst_tilt])
	_print_check(3, c3, "stddev_distance < %.0f%% of mean%s" % [max_stddev_ratio * 100.0, ("; failing:" + c3_detail) if not c3 else ""])
	_print_check(4, c4, "no shot ends up past a wall (tunnels: %d)" % total_tunnels)
	_print_check(5, c5, "light vs heavy differ >= %.0f%% at equal impulse:%s" % [min_type_difference * 100.0, c5_detail])
	if not c1: failures.append("check 1 (timeouts)")
	if not c2: failures.append("check 2 (tilt)")
	if not c3: failures.append("check 3 (repeatability)")
	if not c4: failures.append("check 4 (tunnels)")
	if not c5: failures.append("check 5 (light vs heavy)")


func _report_m2(failures: PackedStringArray) -> void:
	var csv: PackedStringArray = ["group,label,cap,power,impulse,captured,first_pass_captured,lip,out,end_x,end_z,end_y,distance"]
	for j in _jobs:
		if j["group"] == "sweep":
			continue
		var cap := j["cap"] as CapPhysics
		var p := (j["yard"] as Yard).to_local(cap.global_position)
		csv.append("%s,%s,%s,%.2f,%.3f,%s,%s,%s,%s,%.3f,%.3f,%.3f,%.3f" % [j["group"], j["label"], j["type"], float(j.get("power", -1.0)),
			float(j.get("impulse", 0.0)), j["captured"], j["first_pass_captured"], j["lip"], j["out"], p.x, p.z, p.y, cap.last_distance])

	# 6. Surfaces: the same shot stops shorter on each rougher surface.
	print("")
	print("== M2: Concrete Alley ==")
	print("Surfaces (power %.2f, same lane):" % surface_power)
	var c6 := true
	for type in cap_types:
		var prev := -1.0
		var line := "  %-6s" % type.display_name
		for s in surfaces:
			var d := 0.0
			for j in _jobs:
				if j["group"] == "surface" and j["surface"] == s.display_name and j["type"] == type.display_name:
					d = (j["cap"] as CapPhysics).last_distance
			line += "  %s %.3f" % [s.display_name.to_lower(), d]
			if prev >= 0.0 and d > prev * (1.0 - min_surface_difference):
				c6 = false
			prev = d
		print(line)
	_print_check(6, c6, "each surface stops the same shot >= %.0f%% shorter: smooth > rough > sand" % [min_surface_difference * 100.0])
	if not c6: failures.append("check 6 (surfaces)")

	# 7. Hole capture: gentle shots at the centre drop in; lip grazes and caps resting on the lip don't.
	var c7 := true
	print("Hole capture:")
	for j in _jobs:
		var g: String = j["group"]
		if g != "gentle" and g != "graze" and g != "lip_rest":
			continue
		var cap := j["cap"] as CapPhysics
		var want := g == "gentle"
		var ok: bool = j["captured"] == want
		if g == "lip_rest":
			ok = ok and cap.global_position.y > 0.0  # still up on the lip
		c7 = c7 and ok
		print("  [%s] %-8s %-6s %-26s captured=%s lip=%s end y=%.3f" % ["ok" if ok else "XX", g, j["type"], j["label"], j["captured"], j["lip"], cap.global_position.y])
	var scan := "  Lip scan (cap at rest, centre this far from the hole centre):"
	for j in _jobs:
		if j["group"] == "lip_scan" and j["type"] == cap_types[0].display_name:
			scan += "  %s %s" % [j["label"], "falls in" if j["captured"] else "holds"]
	print(scan + "  (info)")
	_print_check(7, c7, "dead-centre shots are IN; near misses on the lip (grazing or resting) are NOT")
	if not c7: failures.append("check 7 (hole capture)")

	# 8. Fast pass-over doesn't count. Only the light cap can go fast enough to skim the hole (heavy's top launch
	# speed is about 6.4 u/s), so the check uses the fastest light shot; the heavy row is info.
	var c8 := false
	print("Pass over the hole from 1.2 away (first pass only; later rebounds inside the court are info):")
	for type in cap_types:
		var line := "  %-6s" % type.display_name
		var top := -1.0
		var top_ok := false
		for j in _jobs:
			if j["group"] == "pass" and j["type"] == type.display_name:
				line += "  p%.1f %s" % [j["power"], "IN" if j["first_pass_captured"] else ("over" if j["passed"] else "short")]
				if float(j["power"]) > top:
					top = float(j["power"])
					top_ok = j["passed"] and not j["first_pass_captured"]
		print(line)
		if type == cap_types[0]:
			c8 = top_ok
	_print_check(8, c8, "a fast pass (%s cap, max power) skims over the hole and is NOT captured" % cap_types[0].display_name)
	if not c8: failures.append("check 8 (fast pass-over)")

	# 9. Out of bounds: placed at the nearest legal edge spot once settled, and the shot still counts.
	var c9 := true
	print("Out of bounds:")
	for j in _jobs:
		if j["group"] != "out":
			continue
		var cap := j["cap"] as CapPhysics
		var yard := j["yard"] as Yard
		var p := yard.to_local(cap.global_position)
		var flat := Vector3(p.x, 0.0, p.z)
		var inside := yard.contains_local(p, cap.radius)
		var half := yard.size * 0.5
		var to_edge := minf(half.x - absf(p.x), half.y - absf(p.z))
		var on_edge := absf(to_edge - (cap.radius + yard.edge_padding)) < 0.02
		var near := true
		if j.has("expect"):
			near = flat.distance_to(j["expect"] as Vector3) < edge_tolerance
		if j.has("expect_x_min"):
			near = absf(p.x) >= float(j["expect_x_min"]) - 0.001 and absf(p.x) < float(j["expect_x_min"]) + edge_tolerance
		var ok: bool = j["out"] and j["settled"] and inside and on_edge and near and not cap.is_shooting
		c9 = c9 and ok
		print("  [%s] %-6s %-30s out=%s placed at (%.2f, %.2f) y=%.3f on_edge=%s near=%s" % [
			"ok" if ok else "XX", j["type"], j["label"], j["out"], p.x, p.z, p.y, on_edge, near])
	_print_check(9, c9, "caps that leave are placed at the nearest legal edge spot after settling (no rebound, shot counts)")
	if not c9: failures.append("check 9 (out of bounds)")

	# 10. Routes into the hole court.
	var open_routes := 0
	print("Routes into the hole court (ends inside the court, any power):")
	for r in route_names:
		var wins := 0
		var tries := 0
		for j in _jobs:
			if j["group"] == "route" and j["label"] == r:
				tries += 1
				var p := (j["yard"] as Yard).to_local((j["cap"] as CapPhysics).global_position)
				if j["captured"] or (absf(p.x) < court_half and absf(p.z) < court_half):
					wins += 1
		print("  %-6s %d/%d shots end inside" % [r, wins, tries])
		if wins > 0:
			open_routes += 1
	var c10 := open_routes >= min_routes
	_print_check(10, c10, "at least %d routes into the hole court (open: %d)" % [min_routes, open_routes])
	if not c10: failures.append("check 10 (routes)")

	# 11. No one-shot hole from any start.
	var sweep_total := 0
	var sweep_captures := 0
	var sweep_lips := 0
	var sweep_court := 0
	var sweep_outs := 0
	var capture_list: PackedStringArray = []
	for j in _jobs:
		if j["group"] != "sweep":
			continue
		sweep_total += 1
		var p := (j["yard"] as Yard).to_local((j["cap"] as CapPhysics).global_position)
		if j["captured"]:
			sweep_captures += 1
			capture_list.append("%s %s %.1f deg p%.1f" % [j["label"], j["type"], j["angle"], j["power"]])
		if j["lip"]:
			sweep_lips += 1
		if j["out"]:
			sweep_outs += 1
		if absf(p.x) < court_half and absf(p.z) < court_half:
			sweep_court += 1
	print("No one-shot sweep: %d shots (4 starts x %d angles every %.1f deg x %d powers x %d caps)" % [
		sweep_total, int(round(360.0 / sweep_angle_step_deg)), sweep_angle_step_deg, sweep_powers.size(), cap_types.size()])
	print("  captured %d | touched the lip %d | ended inside the court %d | went out %d" % [sweep_captures, sweep_lips, sweep_court, sweep_outs])
	for line in capture_list:
		print("  CAPTURE: " + line)
	var c11 := sweep_captures == 0 and sweep_total > 0
	_print_check(11, c11, "no one-shot hole from any start (captures: %d of %d)" % [sweep_captures, sweep_total])
	if not c11: failures.append("check 11 (one-shot hole)")
	csv.append("sweep,summary,all,-1,0,%d,0,%d,%d,0,0,0,%d" % [sweep_captures, sweep_lips, sweep_outs, sweep_total])
	_write_lines("m2_harness.csv", csv)


func _print_check(n: int, ok: bool, text: String) -> void:
	print("[%s] %d. %s" % ["PASS" if ok else "FAIL", n, text])


func _find_row(rows: Array[Dictionary], cap_name: String, power_name: String) -> Dictionary:
	for r in rows:
		if r["cap"] == cap_name and r["power"] == power_name:
			return r
	return {"mean": 0.0}


func _write_m1_csv(rows: Array[Dictionary]) -> void:
	var lines: PackedStringArray = ["cap,power,mean_distance,stddev_distance,mean_settle_s,max_settle_s,max_tilt_deg,timeouts,tunnels"]
	for r in rows:
		lines.append("%s,%s,%.4f,%.5f,%.3f,%.3f,%.4f,%d,%d" % [
			r["cap"], r["power"], r["mean"], r["std"], r["mean_settle"], r["max_settle"], r["tilt"], r["timeouts"], r["tunnels"]])
	_write_lines("m1_harness.csv", lines)


func _write_lines(file_name: String, lines: PackedStringArray) -> void:
	var dir := ProjectSettings.globalize_path("res://tests/results")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(file_name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Could not write %s" % path)
		return
	for l in lines:
		f.store_line(l)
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
