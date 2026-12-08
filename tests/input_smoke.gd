extends Node
## Drives the real main scene with synthetic touch events (the same events a mouse produces with
## emulate_touch_from_mouse) and checks flick, reset, cap swap and debug shot. Quits 0 on pass, 1 on fail.
## Optional: pass `-- --screenshot` (windowed run) to save tests/results/m1_*.png.

const MAIN_SCENE := preload("res://scenes/main.tscn")

var _failures: PackedStringArray = []
var _main: Node3D
var _cap: CapPhysics
var _camera: Camera3D
var _hud: Hud
var _flick: FlickInput


func _ready() -> void:
	_main = MAIN_SCENE.instantiate() as Node3D
	add_child(_main)
	_cap = _main.get_node("Cap") as CapPhysics
	_camera = _main.get_node("Camera") as Camera3D
	_hud = _main.get_node("Hud") as Hud
	_flick = _main.get_node("FlickInput") as FlickInput
	_run.call_deferred()


func _run() -> void:
	var shots := "--screenshot" in OS.get_cmdline_user_args()
	await _ticks(30)
	print("Input smoke test | viewport %s | physics %s" % [get_viewport().get_visible_rect().size,
		ProjectSettings.get_setting("physics/3d/physics_engine")])

	# 1. Pull back (towards -X on the ground) and release: cap should travel +X.
	var start := _cap.global_position
	var cap_screen := _camera.unproject_position(start)
	var pull_to := _camera.unproject_position(start + Vector3(-1.5, 0.0, 0.0))
	_touch(cap_screen + Vector2(10, 5), true)
	await _ticks(2)
	for i in 10:
		_drag(cap_screen.lerp(pull_to, float(i + 1) / 10.0))
		await _ticks(1)
	_expect(_flick.aiming, "aiming starts when touching near the cap")
	_expect(_flick.aim_valid and _flick.aim_power > 0.3, "pull-back gives a valid power (%.2f)" % _flick.aim_power)
	_expect(_flick.aim_direction.x > 0.95, "aim points away from the pull (dir %s)" % _flick.aim_direction)
	if shots:
		await _screenshot("m1_aiming.png")
	_touch(pull_to, false)
	await _ticks(2)
	_expect(_cap.is_shooting, "release fires the shot")
	if shots:
		await _ticks(40)
		await _screenshot("m1_shot_camera_behind.png")
	# Input is locked while moving.
	_touch(_camera.unproject_position(_cap.global_position), true)
	await _ticks(1)
	_expect(not _flick.aiming, "input locked while the cap moves")
	var cam := _camera as CameraController
	_expect(cam.phase != CameraController.Phase.IDLE, "shot camera leaves the default view on a shot")
	_touch(_camera.unproject_position(_cap.global_position), false)
	while _cap.is_shooting:
		await get_tree().physics_frame
	await _ticks(30)
	_expect(cam.phase == CameraController.Phase.SETTLED_HOLD, "camera stays on the cap right after it stops")
	var cam_a := _camera.global_position
	await _ticks(30)
	_expect(_camera.global_position.distance_to(cam_a) < 0.05, "camera is still once the cap has stopped (moved %.3f)" % _camera.global_position.distance_to(cam_a))
	if shots:
		await _screenshot("m1_shot_camera_stopped.png")
	await _until_settled()
	_expect(cam.phase == CameraController.Phase.IDLE, "camera returns to the full-yard view for the next aim")
	var moved := _cap.global_position - start
	_expect(moved.x > 0.5 and absf(moved.z) < 0.2 * moved.x, "cap travelled +X (moved %s, distance %.2f)" % [moved, _cap.last_distance])

	# 2. Short drag is a dead zone: no shot.
	var here := _camera.unproject_position(_cap.global_position)
	_touch(here, true)
	await _ticks(1)
	_drag(here + Vector2(4, 0))
	await _ticks(1)
	_touch(here + Vector2(4, 0), false)
	await _ticks(3)
	_expect(not _cap.is_shooting, "drag inside dead zone does not shoot")

	# 3. Touch far from the cap does nothing.
	_touch(here + Vector2(300, 200), true)
	await _ticks(1)
	_expect(not _flick.aiming, "touch far from cap is ignored")
	_touch(here + Vector2(300, 200), false)

	# 4. Swap type in place.
	var before := _cap.global_position
	var type_before := _cap.cap_type.display_name
	_hud.toggle_type_pressed.emit()
	await _ticks(5)
	_expect(_cap.cap_type.display_name != type_before, "toggle swaps cap type (%s -> %s)" % [type_before, _cap.cap_type.display_name])
	_expect(_cap.global_position.distance_to(before) < 0.001, "swap keeps position")
	_expect(is_equal_approx(_cap.mass, _cap.cap_type.mass), "swap applies mass")

	# 5. Reset.
	_hud.reset_pressed.emit()
	await _ticks(3)
	var spawn: Vector3 = _main.get("reset_spawn")
	_expect(Vector2(_cap.global_position.x, _cap.global_position.z).distance_to(Vector2(spawn.x, spawn.z)) < 0.01, "reset returns cap to spawn")

	# 6. Debug shot twice: same result.
	var dists: Array[float] = []
	for n in 2:
		_hud.debug_shot_pressed.emit()
		await _ticks(10)
		_expect(_cap.is_shooting, "debug shot fires (%d)" % (n + 1))
		await _until_settled()
		dists.append(_cap.last_distance)
		if shots and n == 0:
			await _screenshot("m1_after_debug_shot.png")
	_expect(dists[0] > 0.1 and absf(dists[0] - dists[1]) < 0.01 * dists[0], "debug shot repeats (%.3f vs %.3f)" % [dists[0], dists[1]])
	print("HUD readout:\n" + _hud.readout_text)

	print("")
	if _failures.is_empty():
		print("INPUT SMOKE PASS")
		get_tree().quit(0)
	else:
		print("INPUT SMOKE FAIL:\n - " + "\n - ".join(_failures))
		get_tree().quit(1)


func _expect(ok: bool, what: String) -> void:
	print("[%s] %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures.append(what)


func _touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	get_viewport().push_input(e, true)


func _drag(pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = pos
	get_viewport().push_input(e, true)


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _until_settled() -> void:
	var guard := 0
	while _cap.is_shooting and guard < 2000:
		await get_tree().physics_frame
		guard += 1
	await _ticks(360)  # hold on the stopped cap, then ease back to the full yard


func _screenshot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://tests/results")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(file))
	print("Saved screenshot %s" % file)
