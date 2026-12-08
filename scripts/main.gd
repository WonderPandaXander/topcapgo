extends Node3D
## M1 sandbox wiring: cap, pool-style aim (camera heading + side power meter), camera and HUD.

@export var cap_types: Array[CapType] = []
@export var tuning: FlickTuning
## Where Reset puts the cap (on the floor).
@export var reset_spawn: Vector3 = Vector3(-4.0, 0.0, 2.0)
## Physics ticks to wait after the debug-shot reset before firing.
@export var debug_shot_delay_ticks: int = 3

var _type_index: int = 0
var _pending_debug_ticks: int = -1

@onready var cap: CapPhysics = $Cap
@onready var flick: FlickInput = $FlickInput
@onready var hud: Hud = $Hud
@onready var camera: CameraController = $Camera


func _ready() -> void:
	if not cap_types.is_empty():
		_type_index = maxi(cap_types.find(cap.cap_type), 0)
		cap.cap_type = cap_types[_type_index]
	cap.reset_to(reset_spawn)
	hud.reset_pressed.connect(_on_reset)
	hud.toggle_type_pressed.connect(_on_toggle_type)
	hud.debug_shot_pressed.connect(_on_debug_shot)
	flick.aim_changed.connect(hud.show_power)
	hud.power_meter.charge_started.connect(flick.begin_charge)
	hud.power_meter.charge_changed.connect(flick.set_charge)
	hud.power_meter.charge_released.connect(func(_p: float) -> void: flick.release_charge())
	hud.set_type_label(cap.cap_type.display_name)
	camera.face_towards(camera.aim_look_target)


func _on_reset() -> void:
	flick.cancel()
	_pending_debug_ticks = -1
	cap.reset_to(reset_spawn)
	camera.face_towards(camera.aim_look_target)


func _on_toggle_type() -> void:
	if cap_types.size() < 2 or not cap.is_settled():
		return
	_type_index = (_type_index + 1) % cap_types.size()
	cap.cap_type = cap_types[_type_index]
	hud.set_type_label(cap.cap_type.display_name)


func _on_debug_shot() -> void:
	flick.cancel()
	cap.reset_to(tuning.debug_spawn)
	camera.set_heading(tuning.debug_direction)
	_pending_debug_ticks = debug_shot_delay_ticks


func _physics_process(_delta: float) -> void:
	if _pending_debug_ticks < 0:
		return
	_pending_debug_ticks -= 1
	if _pending_debug_ticks <= 0:
		_pending_debug_ticks = -1
		cap.shoot(tuning.debug_direction.normalized() * tuning.debug_impulse)


func _process(_delta: float) -> void:
	hud.power_meter.enabled = cap.is_settled() and _pending_debug_ticks < 0
	var state := "moving" if cap.is_shooting else "ready"
	hud.set_readout("Cap: %s (%s)\nLast impulse: %.2f\nLast distance: %.2f u (%.0f cm)\nPeak speed: %.2f u/s\nSettle time: %.2f s%s\nFPS: %d" % [
		cap.cap_type.display_name, state, cap.last_impulse, cap.last_distance, cap.last_distance * 10.0,
		cap.last_peak_speed, cap.last_duration, " (TIMEOUT)" if cap.last_timed_out else "",
		Engine.get_frames_per_second()])
