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

	var cam := _camera as CameraController
	_expect(cam.phase == CameraController.Phase.OVERHEAD, "game starts in the bird's-eye view")

	# 1. Tap the cap: camera glides behind it. Swing the aim by dragging away from the cap,
	#    then pull back on the cap along the line and release: cap travels along the aim.
	var start := _cap.global_position
	await _tap_cap()
	_expect(cam.phase == CameraController.Phase.AIM, "tapping the cap moves the camera behind it")
	await _ticks(60)
	_expect(cam.is_aim_view_ready(), "aim view arrives")
	_expect(not _flick.aiming, "the tap itself does not start aiming")
	var to_center := (cam.aim_look_target - start).slide(Vector3.UP).normalized()
	_expect(cam.get_heading().dot(to_center) > 0.99, "aim view faces the middle of the yard first")
	_expect(_flick._dots.multimesh.visible_instance_count > 0, "aim line is shown before pulling")
	var h0 := cam.get_heading()
	var side := _camera.unproject_position(start) + Vector2(-250, -150)
	_touch(side, true)
	await _ticks(1)
	for i in 10:
		_drag(side + Vector2(10.0 * (i + 1), 0))
		await _ticks(1)
	_touch(side + Vector2(100, 0), false)
	var turned := rad_to_deg(h0.signed_angle_to(cam.get_heading(), Vector3.UP))
	_expect(absf(absf(turned) - 25.0) < 0.5, "dragging 100 px sideways swings the aim 25 degrees (%.1f)" % turned)
	_expect(cam.phase == CameraController.Phase.AIM, "swinging the aim stays in the aim view")
	var guard := 0
	while not cam.is_aim_view_settled() and guard < 600:
		await _ticks(1)
		guard += 1
	_expect(cam.is_aim_view_settled(), "camera settles behind the new aim line (%d ticks)" % guard)
	if shots:
		await _screenshot("m1_aim_line.png")
	var heading := cam.get_heading()
	var cam_before := _camera.global_transform
	var cap_screen := _camera.unproject_position(start)
	var press := cap_screen + Vector2(10, 5)
	var pull_to := press + Vector2(0, 150)
	_touch(press, true)
	await _ticks(2)
	for i in 10:
		_drag(press.lerp(pull_to, float(i + 1) / 10.0))
		await _ticks(1)
	_expect(_flick.aiming, "aiming starts when pressing the cap in the aim view")
	_expect(_flick.aim_valid and _flick.aim_power > 0.5, "pulling 150 px down gives a valid power (%.2f)" % _flick.aim_power)
	_expect(_flick.aim_direction.dot(heading) > 0.9999, "a straight pull keeps the aim")
	_expect(_camera.global_transform.is_equal_approx(cam_before), "camera stays still during a straight pull")
	var power_before := _flick.aim_power
	# Steer like pointing a gun: slide 100 px right while still pulled.
	for i in 10:
		_drag(pull_to + Vector2(10.0 * (i + 1), 0))
		await _ticks(1)
	pull_to += Vector2(100, 0)
	heading = cam.get_heading()
	var steered := rad_to_deg(h0.signed_angle_to(heading, Vector3.UP)) - turned
	_expect(absf(steered + 15.0) < 0.5, "sliding 100 px right while pulling steers the aim 15 degrees right (%.1f)" % steered)
	_expect(_flick.aim_direction.dot(heading) > 0.9999, "shot direction follows the steered aim")
	_expect(is_equal_approx(_flick.aim_power, power_before), "steering does not change power")
	await _ticks(40)
	_expect(not _camera.global_transform.is_equal_approx(cam_before), "camera turns with the aim")
	if shots:
		await _screenshot("m1_aim_view.png")
	_touch(pull_to, false)
	await _ticks(2)
	_expect(_cap.is_shooting, "release fires the shot")
	_expect(cam.phase == CameraController.Phase.FOLLOW, "camera follows the shot")
	if shots:
		await _ticks(40)
		await _screenshot("m1_shot_follow.png")
	# Input is locked while moving.
	_touch(_camera.unproject_position(_cap.global_position), true)
	await _ticks(1)
	_expect(not _flick.aiming, "input locked while the cap moves")
	_touch(_camera.unproject_position(_cap.global_position), false)
	while _cap.is_shooting:
		await get_tree().physics_frame
	await _ticks(30)
	_expect(cam.phase == CameraController.Phase.HOLD, "camera stays on the cap right after it stops")
	var cam_a := _camera.global_position
	await _ticks(30)
	_expect(_camera.global_position.distance_to(cam_a) < 0.05, "camera is still once the cap has stopped (moved %.3f)" % _camera.global_position.distance_to(cam_a))
	await _until_settled()
	_expect(cam.phase == CameraController.Phase.OVERHEAD, "camera returns to the bird's-eye view after the shot")
	var moved := _cap.global_position - start
	moved.y = 0.0
	_expect(moved.length() > 0.5 and moved.normalized().dot(heading) > 0.97, "cap travelled along the aim line (moved %s, distance %.2f)" % [moved, _cap.last_distance])

	# 2. In the aim view, a short drag is a dead zone (no shot); tapping away goes back to bird's-eye.
	await _tap_cap()
	await _ticks(60)
	var here := _camera.unproject_position(_cap.global_position)
	_touch(here, true)
	await _ticks(1)
	_drag(here + Vector2(4, 0))
	await _ticks(1)
	_touch(here + Vector2(4, 0), false)
	await _ticks(3)
	_expect(not _cap.is_shooting, "drag inside dead zone does not shoot")
	_touch(here + Vector2(350, -250), true)
	await _ticks(1)
	_touch(here + Vector2(350, -250), false)
	await _ticks(300)
	_expect(cam.phase == CameraController.Phase.OVERHEAD, "tapping away from the cap returns to bird's-eye")

	# 3. In bird's-eye, a touch far from the cap does nothing.
	here = _camera.unproject_position(_cap.global_position)
	_touch(here + Vector2(300, 200), true)
	await _ticks(1)
	_touch(here + Vector2(300, 200), false)
	await _ticks(2)
	_expect(not _flick.aiming and cam.phase == CameraController.Phase.OVERHEAD, "touch far from cap is ignored")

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
	# 7. Camera: Still. One touch aims straight from bird's-eye and the camera never moves.
	_hud.camera_motion_pressed.emit()
	await _ticks(300)
	_expect(not cam.motion_enabled and cam.phase == CameraController.Phase.OVERHEAD, "Camera: Still keeps the bird's-eye view")
	var still_tf := _camera.global_transform
	var c2 := _camera.unproject_position(_cap.global_position)
	var p2 := _camera.unproject_position(_cap.global_position + Vector3(-1.0, 0.0, 0.0))
	_touch(c2, true)
	await _ticks(1)
	for i in 5:
		_drag(c2.lerp(p2, float(i + 1) / 5.0))
		await _ticks(1)
	_touch(p2, false)
	await _ticks(3)
	_expect(_cap.is_shooting, "Camera: Still aims with a single touch")
	await _ticks(30)
	_expect(_camera.global_transform.is_equal_approx(still_tf), "Camera: Still does not move during a shot")
	await _until_settled()
	_hud.camera_motion_pressed.emit()
	_expect(cam.motion_enabled, "camera motion can be turned back on")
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


func _tap_cap() -> void:
	var p := _camera.unproject_position(_cap.global_position)
	_touch(p, true)
	await _ticks(2)
	_touch(p, false)
	await _ticks(1)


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
