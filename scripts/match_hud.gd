class_name MatchHud
extends Control
## Match controls and projected markers live in viewport coordinates.
signal map_pressed
signal swap_pressed
signal rematch_pressed

const INK := Color("10282f")
const PAPER := Color("fff6df")
const GOLD := Color("ffcd58")
const RED := Color("ff5446")
const PLAYER_COLORS := [Color("ffd04d"), Color("62e6cf"), Color("ffa489"), Color("c8adff")]

var meter := PowerMeter.new()
var _status := Label.new()
var _hint := Label.new()
var _toast := Label.new()
var _map := Button.new()
var _swap := Button.new()
var _reset := Button.new()
var _roster: Array[Label] = []
var _roster_box := HBoxContainer.new()
var _rules: RoundRules
var _caps: Array[CapPhysics]
var _hole: Hole
var _course: Course
var _area: Rect2
var _overview := false
var _tip := ""
var _confirm_time := 0.0
var _fade := ColorRect.new()
var _clock := 0.0
var _shown_seconds := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label(_status, 24)
	_label(_hint, 19)
	_label(_toast, 30)
	_toast.visible = false
	_button(_map, "Map")
	_button(_swap, "Light")
	_button(_reset, "Restart")
	_map.pressed.connect(func() -> void: map_pressed.emit())
	_swap.pressed.connect(func() -> void: swap_pressed.emit())
	_reset.pressed.connect(_restart)
	add_child(_roster_box)
	_roster_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_box.add_theme_constant_override("separation", 6)
	for i in RoundRules.PLAYERS:
		var label := Label.new()
		_label(label, 19, _roster_box)
		label.custom_minimum_size = Vector2(94, 54)
		_roster.append(label)
	add_child(meter)
	meter.add_to_group(&"hud_blocks_camera")
	meter.track_color = Color(INK, 0.9)
	meter.handle_color = GOLD
	meter.low_color = Color("62e6cf")
	meter.high_color = Color("ff924e")
	meter.travel_fraction = 0.77
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(INK, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var inset := Vector2(24, 20)
	_area = Rect2(inset, size - 2 * inset)
	var safe := DisplayServer.get_display_safe_area()
	var window := DisplayServer.window_get_size()
	if OS.get_name() == "iOS" and safe.has_area() and window.x > 0:
		var scale_factor := size / Vector2(window)
		_area = Rect2(Vector2(safe.position) * scale_factor, Vector2(safe.size) * scale_factor).grow(-16)
	var centre := _area.get_center()
	_status.position = _area.position
	_status.size = Vector2(258, 64) if _course == null else Vector2(400, 72)
	_roster_box.position = Vector2(centre.x - 197, _area.position.y + 5)
	_map.position = Vector2(_area.end.x - 245, _area.position.y)
	_reset.position = Vector2(_area.end.x - 132, _area.position.y)
	_map.size = Vector2(102, 64)
	_reset.size = Vector2(132, 64)
	_swap.position = _area.end - Vector2(172, 72)
	_swap.size = Vector2(172, 72)
	meter.size = Vector2(84, minf(380, _area.size.y - 210))
	meter.position = Vector2(_area.position.x, centre.y - meter.size.y * 0.5 + 18)
	_hint.size = Vector2(680, 50)
	_hint.position = Vector2(centre.x - 340, _area.end.y - 58)
	_toast.size = Vector2(660, 76)
	_toast.position = Vector2(centre.x - 330, _area.position.y + 88)


func _panel(color: Color) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = color
	panel.set_corner_radius_all(16)
	return panel


func _label(label: Label, font_size: int, parent: Node = self) -> void:
	parent.add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", PAPER)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_stylebox_override("normal", _panel(Color(INK, 0.93)))


func _button(button: Button, title: String) -> void:
	add_child(button)
	button.add_to_group(&"hud_blocks_camera")
	button.focus_mode = Control.FOCUS_NONE
	button.text = title
	button.add_theme_font_size_override("font_size", 21)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var color := INK if state == "normal" else INK.lightened(0.12)
		button.add_theme_stylebox_override(state, _panel(Color(color, 0.94)))
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", PAPER)


func _restart() -> void:
	if _rules.winner() >= 0 or _confirm_time > 0:
		rematch_pressed.emit()
	else:
		_confirm_time = 3.0
		_reset.text = "Confirm?"


func bind(rules: RoundRules, caps: Array[CapPhysics], hole: Hole, course: Course = null) -> void:
	_rules = rules
	_caps = caps
	_hole = hole
	_course = course
	if course != null:
		_status.add_theme_font_size_override("font_size", 20)
	_layout()
	_confirm_time = 0
	_reset.text = "Restart"
	announce("")
	update_turn()


func update_turn() -> void:
	var active := _rules.active
	_shown_seconds = ceili(_rules.killer_time) if _rules.killer >= 0 else -1
	var role := "Reach the hole" if _rules.killer < 0 else "Runner"
	if _rules.bonus:
		role = "Bonus shot" if _rules.bonus_for_title else "Extra shot"
	elif active == _rules.killer:
		role = "Killer  %ds" % ceili(_rules.killer_time)
	if _rules.winner() >= 0:
		role = "Winner"
		_reset.text = "Rematch"
		_confirm_time = 0
	_status.text = "P%d   /   %s" % [active + 1, role]
	if _course != null:
		var cap := _caps[active]
		var place := _course.place_at(cap.global_position)
		_status.text = "P%d   /   %s\n%s%d to go  ·  par %d" % [active + 1, role,
				(place + "  ·  ") if not place.is_empty() else "", roundi(_course.distance_to_hole(cap.global_position)), _course.par]
	_status.add_theme_color_override("font_color", PLAYER_COLORS[active])
	for i in _roster.size():
		var label := _roster[i]
		var count := str(_rules.shots[i]) if _rules.alive[i] else "Out"
		var prefix := "K" if i == _rules.killer else "P"
		label.text = "%s%d · %s" % [prefix, i + 1, count]
		if i == _rules.killer:
			label.text += " · %ds" % ceili(_rules.killer_time)
		var color: Color = PLAYER_COLORS[i] if _rules.alive[i] else Color("a1aaab")
		label.add_theme_stylebox_override("normal", _panel(color if active == i else INK))
		label.add_theme_color_override("font_color", INK if active == i else color)
	_swap.text = "Cap · " + _caps[active].cap_type.display_name
	_tip = "Drag to aim   /   Pull down on the left bar to shoot"
	if _rules.killer == active:
		_tip = "Touch a rival before your time runs out (+%ds a kill)" % roundi(_rules.settings.kill_bonus_seconds)
	elif _rules.killer >= 0:
		_tip = "Reach the hole to take the title from P%d" % (_rules.killer + 1)
	show_charge(false, 0, false)


func show_charge(charging: bool, power: float, valid: bool) -> void:
	_swap.disabled = charging
	_map.disabled = charging
	_reset.disabled = charging
	if charging:
		_hint.text = "Power   %d%%" % roundi(power * 100) if valid else "Pull down to shoot"
	elif _overview:
		var title := _course.course_name if _course != null else "Back Gate Bend"
		_hint.text = "%s   /   Reach the hole, then tag your rivals" % title
	else:
		_hint.text = _tip


func set_controls(ready: bool, overview: bool = false) -> void:
	_overview = overview
	var aiming := ready and not overview
	meter.enabled = aiming
	meter.visible = aiming
	_swap.visible = aiming
	_map.visible = ready
	_map.text = "Aim" if overview else "Map"
	_hint.visible = ready
	_reset.visible = ready or _rules.winner() >= 0
	show_charge(false, 0, false)


func announce(message: String) -> void:
	_toast.text = message
	_toast.visible = not message.is_empty()


func fade(alpha: float) -> void:
	_fade.color = Color(INK, alpha)


func _process(delta: float) -> void:
	_clock += delta
	if _rules != null and _rules.killer >= 0 and ceili(_rules.killer_time) != _shown_seconds:
		update_turn()
	if _confirm_time > 0:
		_confirm_time -= delta
		if _confirm_time <= 0:
			_reset.text = "Restart"
	queue_redraw()


func _draw() -> void:
	if _rules == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for i in _caps.size():
		var cap := _caps[i]
		if not cap.visible or camera.is_position_behind(cap.global_position):
			continue
		var p := camera.unproject_position(cap.global_position)
		var radius := p.distance_to(camera.unproject_position(cap.global_position + camera.global_basis.x * cap.radius))
		var color: Color = PLAYER_COLORS[i]
		# Only the Killer wears a halo (red). It blinks when their time is nearly up.
		if i == _rules.killer and not _rules.killer_blink_off(_clock):
			draw_arc(p, radius + 4, 0, TAU, 48, INK, 5, true)
			draw_arc(p, radius + 4, 0, TAU, 48, RED, 3, true)
		var badge := p + Vector2(0, radius + 24)
		if badge.y > _area.end.y - 70:
			badge.y = p.y - radius - 24
		draw_circle(badge, 17, INK, true, -1, true)
		draw_circle(badge, 14, color, true, -1, true)
		draw_string(ThemeDB.fallback_font, badge + Vector2(-14, 7), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 28, 19, INK)
	var target := _hole.global_position
	var point := camera.unproject_position(target)
	var bounds := _area.grow_individual(-106, -100, -106, -96)
	if camera.is_position_behind(target) or not bounds.has_point(point):
		var local := camera.to_local(target)
		var dir := Vector2(local.x, -local.y).normalized()
		var edge := bounds.get_center()
		var length := minf(bounds.size.x / maxf(absf(dir.x), 0.001), bounds.size.y / maxf(absf(dir.y), 0.001)) * 0.5
		point = edge + dir * length
		var side := dir.orthogonal() * 9
		draw_colored_polygon(PackedVector2Array([point + dir * 39, point + dir * 20 + side, point + dir * 20 - side]), GOLD)
	else:
		point.y -= 42
	draw_rect(Rect2(point - Vector2(32, 14), Vector2(64, 28)), INK)
	draw_string(ThemeDB.fallback_font, point + Vector2(-32, 6), "HOLE", HORIZONTAL_ALIGNMENT_CENTER, 64, 16, GOLD)
