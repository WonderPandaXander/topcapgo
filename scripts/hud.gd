class_name Hud
extends CanvasLayer
## Debug HUD: Reset, Light/Heavy toggle, start spot, Debug shot, power meter, a banner and a readout.
## Kept inside the safe area.

signal reset_pressed
signal toggle_type_pressed
signal debug_shot_pressed
signal next_start_pressed

@export var min_margin: float = 16.0
@export var button_size: Vector2 = Vector2(180.0, 88.0)  ## >= 44 pt on device
@export var font_size: int = 26
@export var power_meter_width: float = 96.0

var readout_text: String = ""

@onready var _margin: MarginContainer = $Margin
@onready var _readout: Label = $Margin/Layout/Left/Readout
@onready var _buttons: VBoxContainer = $Margin/Layout/Buttons
@onready var _reset: Button = $Margin/Layout/Buttons/Reset
@onready var _toggle: Button = $Margin/Layout/Buttons/ToggleType
@onready var _debug: Button = $Margin/Layout/Buttons/DebugShot
@onready var _next_start: Button = $Margin/Layout/Buttons/NextStart
@onready var _banner: Label = $Margin/Banner
@onready var power_meter: PowerMeter = $Margin/Layout/Left/PowerMeter
@onready var _power_box: VBoxContainer = $Margin/PowerBox
@onready var _power_bar: ProgressBar = $Margin/PowerBox/PowerBar
@onready var _power_label: Label = $Margin/PowerBox/PowerLabel


func _ready() -> void:
	for b in [_reset, _toggle, _next_start, _debug]:
		var button := b as Button
		button.custom_minimum_size = button_size
		button.add_theme_font_size_override("font_size", font_size)
		button.focus_mode = Control.FOCUS_NONE
		button.add_to_group(&"hud_blocks_camera")
	_readout.add_theme_font_size_override("font_size", 20)
	_readout.add_theme_color_override("font_outline_color", Color.BLACK)
	_readout.add_theme_constant_override("outline_size", 6)
	_power_label.add_theme_font_size_override("font_size", 22)
	_power_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_power_label.add_theme_constant_override("outline_size", 6)
	_reset.pressed.connect(func() -> void: reset_pressed.emit())
	_toggle.pressed.connect(func() -> void: toggle_type_pressed.emit())
	_debug.pressed.connect(func() -> void: debug_shot_pressed.emit())
	_next_start.pressed.connect(func() -> void: next_start_pressed.emit())
	_banner.add_theme_font_size_override("font_size", 56)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 12)
	power_meter.add_to_group(&"hud_blocks_camera")
	power_meter.custom_minimum_size.x = power_meter_width
	_power_box.visible = false
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func set_type_label(type_name: String) -> void:
	_toggle.text = "Cap: %s" % type_name


func set_start_label(number: int) -> void:
	_next_start.text = "Start %d" % number


## Big message across the top (empty text hides it).
func show_banner(text: String) -> void:
	_banner.text = text
	_banner.visible = not text.is_empty()


func banner_text() -> String:
	return _banner.text if _banner.visible else ""


func set_readout(text: String) -> void:
	readout_text = text
	_readout.text = text


func show_power(active: bool, power: float, valid: bool) -> void:
	# The side meter shows the fill; this just shows the number in the middle of the screen.
	_power_box.visible = active
	_power_bar.visible = false
	_power_bar.value = power * 100.0
	_power_label.text = ("Power %d%%" % roundi(power * 100.0)) if valid else "Drag the meter down to shoot"


## Convert the screen-space safe area into viewport units and apply it as margins.
func _apply_safe_area() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var left := 0.0
	var top := 0.0
	var right := 0.0
	var bottom := 0.0
	var safe := DisplayServer.get_display_safe_area()
	var win_size := DisplayServer.window_get_size()
	if safe.size.x > 0 and win_size.x > 0:
		var win_pos := DisplayServer.window_get_position()
		var scale := vp_size / Vector2(win_size)
		left = maxf(float(safe.position.x - win_pos.x), 0.0) * scale.x
		top = maxf(float(safe.position.y - win_pos.y), 0.0) * scale.y
		right = maxf(float((win_pos.x + win_size.x) - (safe.position.x + safe.size.x)), 0.0) * scale.x
		bottom = maxf(float((win_pos.y + win_size.y) - (safe.position.y + safe.size.y)), 0.0) * scale.y
	_margin.add_theme_constant_override("margin_left", int(left + min_margin))
	_margin.add_theme_constant_override("margin_top", int(top + min_margin))
	_margin.add_theme_constant_override("margin_right", int(right + min_margin))
	_margin.add_theme_constant_override("margin_bottom", int(bottom + min_margin))
