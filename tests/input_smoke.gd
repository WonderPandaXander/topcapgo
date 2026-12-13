extends Node
## Drives the real main scene with synthetic touch and mouse events and checks the pool-style controls:
## camera orbit/tilt/pinch, aim line, side power meter, shot follow, cap swap, reset and debug shot.
## Quits 0 on pass, 1 on fail. Optional: pass `-- --screenshot` (windowed run) to save tests/results/m1_*.png.

const MAIN_SCENE := preload("res://scenes/main.tscn")

var _failures: PackedStringArray = []
var _main: Node3D
var _cap: CapPhysics
var _camera: CameraController
var _hud: Hud
var _flick: FlickInput


func _ready() -> void:
	_main = MAIN_SCENE.instantiate() as Node3D
	add_child(_main)
	_cap = _main.get_node("Cap") as CapPhysics
	_camera = _main.get_node("Camera") as CameraController
	_hud = _main.get_node("Hud") as Hud
	_flick = _main.get_node("FlickInput") as FlickInput
	_run.call_deferred()


func _run() -> void:
	var shots := "--screenshot" in OS.get_cmdline_user_args()
	await _ticks(30)
	await _until_view_settled()
	print("Input smoke test | viewport %s | physics %s" % [get_viewport().get_visible_rect().size,
		ProjectSettings.get_setting("physics/3d/physics_engine")])
	var cam := _camera
	var start := _cap.global_position

	# 1. Start: the camera sits behind the cap facing the yard centre, and the aim line is shown.
	var to_center := (cam.aim_look_target - start).slide(Vector3.UP).normalized()
	_expect(cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "camera is a perspective (3D) view")
	_expect(cam.get_heading().dot(to_center) > 0.999, "camera starts behind the cap, facing the yard centre")
	_expect(_flick._arrow.visible and _flick._dots.multimesh.visible_instance_count == 0, "short aim pointer shown, no long guide line")
	if shots:
		await _screenshot("m1_start_view.png")

	# 2. One finger, sideways: orbit round the cap (this is the aim).
	var h0 := cam.get_heading()
	var free := Vector2(700, 300)
	await _finger_drag(0, free, free + Vector2(100, 0))
	var turned := rad_to_deg(h0.signed_angle_to(cam.get_heading(), Vector3.UP))
	_expect(absf(turned + 25.0) < 0.5, "dragging 100 px right swings the aim 25 degrees right (%.1f)" % turned)

	# 3. One finger, up/down: tilt.
	var tilt0 := cam.tilt_offset
	await _finger_drag(0, free, free + Vector2(0, 60))
	_expect(cam.tilt_offset > tilt0 + 5.0, "dragging down tilts the camera (%.1f -> %.1f)" % [tilt0, cam.tilt_offset])
	await _finger_drag(0, free, free + Vector2(0, -60))

	# 4. Pinch: fingers apart zooms in, together zooms out. Mouse wheel works in the editor.
	var z0 := cam.zoom
	await _pinch(Vector2(500, 360), 80.0, 240.0)
	_expect(cam.zoom < z0 - 0.1, "pinching apart zooms in (%.2f -> %.2f)" % [z0, cam.zoom])
	var z1 := cam.zoom
	await _pinch(Vector2(500, 360), 240.0, 60.0)
	_expect(cam.zoom > z1 + 0.2, "pinching together zooms out (%.2f -> %.2f)" % [z1, cam.zoom])
	var z2 := cam.zoom
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	await _ticks(2)
	_expect(cam.zoom < z2, "mouse wheel zooms (editor)")
	await _until_view_settled()
	if shots:
		await _screenshot("m1_zoomed_out.png")
	cam.zoom = cam.start_zoom
	await _until_view_settled()

	# 5. A touch that starts on the power meter doesn't move the camera.
	var h1 := cam.get_heading()
	var meter := _hud.power_meter
	var m_top := meter.get_global_rect().position + Vector2(meter.size.x * 0.5, 20.0)
	await _finger_drag(3, m_top, m_top + Vector2(120, 0))
	_expect(cam.get_heading().is_equal_approx(h1), "touches on the power meter don't swing the camera")

	# 6. Power meter: press, drag down, release = shot along the aim.
	await _until_view_settled()
	var heading := cam.get_heading()
	var cam_tf := cam.global_transform
	_mouse_button(m_top, true)
	await _ticks(2)
	_expect(_flick.aiming, "pressing the power meter starts charging")
	var pull := meter.size.y * meter.travel_fraction * 0.5
	for i in 10:
		_mouse_move(m_top + Vector2(0, pull * float(i + 1) / 10.0))
		await _ticks(1)
	_expect(absf(_flick.aim_power - 0.5) < 0.02, "dragging the meter half way gives half power (%.2f)" % _flick.aim_power)
	_expect(_flick.aim_valid and _flick._arrow.visible, "power arrow and guide show while charging")
	_expect(cam.global_transform.is_equal_approx(cam_tf), "camera doesn't move while charging")
	if shots:
		await _screenshot("m1_charging.png")
	_mouse_button(m_top + Vector2(0, pull), false)
	await _ticks(2)
	_expect(_cap.is_shooting, "letting go of the meter fires the shot")
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(not meter.enabled, "power meter is locked while the cap moves")
	var focus_before := _camera.global_position
	await _ticks(30)
	_expect(_camera.global_position.distance_to(focus_before) > 0.2, "camera auto-pans with the moving cap")
	_expect(cam.get_heading().is_equal_approx(heading), "camera never turns by itself during the shot")
	if shots:
		await _screenshot("m1_shot_follow.png")
	while _cap.is_shooting:
		await get_tree().physics_frame
	await _until_view_settled()
	var moved := _cap.global_position - start
	moved.y = 0.0
	_expect(moved.length() > 0.5 and moved.normalized().dot(heading) > 0.97, "cap travelled along the aim (moved %s, %.2f)" % [moved, _cap.last_distance])
	var cap_screen := cam.unproject_position(_cap.global_position)
	_expect(get_viewport().get_visible_rect().has_point(cap_screen), "camera ends on the stopped cap (on screen at %s)" % cap_screen)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(meter.enabled, "power meter unlocks once the cap stops")

	# 7. Tiny meter pull is a dead zone: no shot.
	_mouse_button(m_top, true)
	await _ticks(1)
	_mouse_move(m_top + Vector2(0, 5))
	await _ticks(1)
	_mouse_button(m_top + Vector2(0, 5), false)
	await _ticks(3)
	_expect(not _cap.is_shooting, "a tiny meter pull does not shoot")

	# 8. Swap type in place.
	var before := _cap.global_position
	var type_before := _cap.cap_type.display_name
	_hud.toggle_type_pressed.emit()
	await _ticks(5)
	_expect(_cap.cap_type.display_name != type_before, "toggle swaps cap type (%s -> %s)" % [type_before, _cap.cap_type.display_name])
	_expect(_cap.global_position.distance_to(before) < 0.001, "swap keeps position")
	_expect(is_equal_approx(_cap.mass, _cap.cap_type.mass), "swap applies mass")

	# 9. Reset.
	_hud.reset_pressed.emit()
	await _ticks(3)
	var spawn: Vector3 = _main.get("reset_spawn")
	_expect(Vector2(_cap.global_position.x, _cap.global_position.z).distance_to(Vector2(spawn.x, spawn.z)) < 0.01, "reset returns cap to spawn")
	_expect(cam.get_heading().dot(to_center) > 0.999, "reset faces the camera back at the yard centre")

	# 10. Debug shot twice: same result.
	var dists: Array[float] = []
	for n in 2:
		_hud.debug_shot_pressed.emit()
		await _ticks(10)
		_expect(_cap.is_shooting, "debug shot fires (%d)" % (n + 1))
		while _cap.is_shooting:
			await get_tree().physics_frame
		await _ticks(30)
		dists.append(_cap.last_distance)
	_expect(dists[0] > 0.1 and absf(dists[0] - dists[1]) < 0.01 * dists[0], "debug shot repeats (%.3f vs %.3f)" % [dists[0], dists[1]])
	print("HUD readout:\n" + _hud.readout_text)

	# 11. M2: the Start button moves to the next start spot and faces the hole.
	var yard := _main.get_node("Yard") as Yard
	_hud.next_start_pressed.emit()
	await _ticks(3)
	var s2 := yard.starts[1].global_position
	_expect(Vector2(_cap.global_position.x, _cap.global_position.z).distance_to(Vector2(s2.x, s2.z)) < 0.01, "Start button moves the cap to start 2")
	var to_hole := (yard.hole.global_position - _cap.global_position).slide(Vector3.UP).normalized()
	_expect(cam.get_heading().dot(to_hole) > 0.999, "camera faces the hole from the new start")
	if shots:
		cam.zoom = 1.0
		await _until_view_settled()
		await _screenshot("m2_alley_overview.png")
		cam.zoom = cam.start_zoom
		await _until_view_settled()

	# 12. M2: a gentle shot into the hole from inside the court ends the run: banner, meter locked.
	_hud.reset_pressed.emit()
	await _ticks(2)
	_cap.reset_to(yard.hole.global_position + Vector3(-1.0, 0.0, 0.0))
	await _ticks(5)
	_cap.shoot(Vector3.RIGHT * 2.3 * _cap.mass / 0.833)
	while _cap.is_shooting:
		await get_tree().physics_frame
	await _ticks(3)
	_expect(bool(_main.get("in_hole")), "a slow shot over the hole drops in (in_hole)")
	_expect(_hud.banner_text().begins_with("IN THE HOLE"), "hole banner shows (%s)" % _hud.banner_text())
	_expect(not meter.enabled, "power meter is locked once the cap is in the hole")
	_expect(_hud.readout_text.contains("Run: 1 shot"), "readout counts the shots this run")
	if shots:
		cam.zoom = 0.15
		await _until_view_settled()
		await _screenshot("m2_in_hole.png")
		cam.zoom = cam.start_zoom

	# 13. M2: a shot off the edge is placed back at the edge once it settles, and still counts.
	_hud.reset_pressed.emit()
	await _ticks(2)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(meter.enabled and not bool(_main.get("in_hole")), "Reset starts a new run and unlocks the meter")
	_cap.reset_to(yard.to_global(Vector3(3.0, 0.0, -4.0)))
	await _ticks(5)
	_cap.shoot(Vector3.FORWARD * 6.0)
	while _cap.is_shooting:
		await get_tree().physics_frame
	await _ticks(3)
	var local := yard.to_local(_cap.global_position)
	_expect(yard.contains_local(local, _cap.radius) and absf(local.z + yard.size.y * 0.5 - _cap.radius - yard.edge_padding) < 0.02,
		"cap that left is placed back on the edge (at %.2f, %.2f)" % [local.x, local.z])
	_expect(int(_main.get("run_outs")) == 1 and int(_main.get("run_shots")) == 1, "the out shot still counts (shots %d, outs %d)" % [_main.get("run_shots"), _main.get("run_outs")])
	_expect(_hud.banner_text().begins_with("OUT"), "out banner shows (%s)" % _hud.banner_text())
	print("HUD readout:\n" + _hud.readout_text)

	print("")
	if _failures.is_empty():
		print("INPUT SMOKE PASS")
		get_tree().quit(0)
	else:
		print("INPUT SMOKE FAIL:\n - " + "\n - ".join(_failures))
		get_tree().quit(1)


func _finger_drag(index: int, from: Vector2, to: Vector2) -> void:
	_touch_i(index, from, true)
	await _ticks(1)
	for i in 10:
		_drag_i(index, from.lerp(to, float(i + 1) / 10.0))
		await _ticks(1)
	_touch_i(index, to, false)
	await _ticks(1)


func _pinch(center: Vector2, from_gap: float, to_gap: float) -> void:
	_touch_i(0, center - Vector2(from_gap * 0.5, 0), true)
	_touch_i(1, center + Vector2(from_gap * 0.5, 0), true)
	await _ticks(1)
	for i in 10:
		var gap := lerpf(from_gap, to_gap, float(i + 1) / 10.0)
		_drag_i(0, center - Vector2(gap * 0.5, 0))
		_drag_i(1, center + Vector2(gap * 0.5, 0))
		await _ticks(1)
	_touch_i(0, center - Vector2(to_gap * 0.5, 0), false)
	_touch_i(1, center + Vector2(to_gap * 0.5, 0), false)
	await _ticks(1)


func _touch_i(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	get_viewport().push_input(e, true)


func _drag_i(index: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	get_viewport().push_input(e, true)


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	e.global_position = pos
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(e, true)


func _mouse_move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(e, true)


func _wheel(button: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = Vector2(640, 360)
	e.pressed = true
	get_viewport().push_input(e, true)


func _until_view_settled() -> void:
	var guard := 0
	while not _camera.is_view_settled() and guard < 600:
		await _ticks(1)
		guard += 1


func _expect(ok: bool, what: String) -> void:
	print("[%s] %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures.append(what)


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _screenshot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://tests/results")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(file))
	print("Saved screenshot %s" % file)
