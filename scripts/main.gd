extends Node3D
## M2 wiring: one cap in Concrete Alley. Pool-style aim (camera heading + side power meter), the hole, out-of-bounds
## placement, start spots, the camera and the HUD. Turns and more caps come in M3.

@export var cap_types: Array[CapType] = []
@export var tuning: FlickTuning
## Start spot used first (1-4).
@export var start_number: int = 1
## Physics ticks to wait after the debug-shot reset before firing.
@export var debug_shot_delay_ticks: int = 3

## Where Reset puts the cap: the current start spot (on the floor).
var reset_spawn: Vector3 = Vector3.ZERO
## This run (since the last reset): shots taken, near misses on the lip, shots that went out, and whether it's in.
var run_shots: int = 0
var run_lip_misses: int = 0
var run_outs: int = 0
var in_hole: bool = false
var last_result: String = ""

var _type_index: int = 0
var _start_index: int = 0
var _pending_debug_ticks: int = -1
var _shot_touched_lip: bool = false

@onready var yard: Yard = $Yard
@onready var cap: CapPhysics = $Cap
@onready var flick: FlickInput = $FlickInput
@onready var hud: Hud = $Hud
@onready var camera: CameraController = $Camera


func _ready() -> void:
	if not cap_types.is_empty():
		_type_index = maxi(cap_types.find(cap.cap_type), 0)
		cap.cap_type = cap_types[_type_index]
	if yard.hole != null:
		camera.aim_look_target = yard.hole.global_position
	_start_index = clampi(start_number - 1, 0, maxi(yard.starts.size() - 1, 0))
	_update_spawn()
	cap.reset_to(reset_spawn)
	cap.shot_started.connect(_on_shot_started)
	cap.shot_settled.connect(_on_shot_settled)
	hud.reset_pressed.connect(_on_reset)
	hud.toggle_type_pressed.connect(_on_toggle_type)
	hud.debug_shot_pressed.connect(_on_debug_shot)
	hud.next_start_pressed.connect(_on_next_start)
	flick.aim_changed.connect(hud.show_power)
	hud.power_meter.charge_started.connect(flick.begin_charge)
	hud.power_meter.charge_started.connect(func() -> void: hud.show_banner(""))
	hud.power_meter.charge_changed.connect(flick.set_charge)
	hud.power_meter.charge_released.connect(func(_p: float) -> void: flick.release_charge())
	hud.set_type_label(cap.cap_type.display_name)
	camera.face_towards(camera.aim_look_target)


func _update_spawn() -> void:
	if yard.starts.is_empty():
		reset_spawn = Vector3.ZERO
		hud.set_start_label(1)
		return
	var s := yard.starts[_start_index]
	reset_spawn = Vector3(s.global_position.x, yard.global_position.y, s.global_position.z)
	hud.set_start_label(s.number)


func _on_reset() -> void:
	flick.cancel()
	_pending_debug_ticks = -1
	cap.reset_to(reset_spawn)
	camera.face_towards(camera.aim_look_target)
	run_shots = 0
	run_lip_misses = 0
	run_outs = 0
	in_hole = false
	last_result = ""
	hud.show_banner("")


func _on_next_start() -> void:
	if yard.starts.is_empty():
		return
	_start_index = (_start_index + 1) % yard.starts.size()
	_update_spawn()
	_on_reset()


func _on_toggle_type() -> void:
	if cap_types.size() < 2 or not cap.is_settled():
		return
	_type_index = (_type_index + 1) % cap_types.size()
	cap.cap_type = cap_types[_type_index]
	hud.set_type_label(cap.cap_type.display_name)


func _on_debug_shot() -> void:
	_on_reset()
	cap.reset_to(tuning.debug_spawn)
	camera.set_heading(tuning.debug_direction)
	_pending_debug_ticks = debug_shot_delay_ticks


func _on_shot_started() -> void:
	run_shots += 1
	_shot_touched_lip = false
	last_result = ""
	hud.show_banner("")


func _on_shot_settled(_distance: float, _peak: float, _duration: float) -> void:
	var hole := yard.hole
	if hole != null and hole.is_captured(cap):
		in_hole = true
	if in_hole:
		last_result = "IN THE HOLE"
		hud.show_banner("IN THE HOLE in %d shot%s" % [run_shots, "" if run_shots == 1 else "s"])
		return
	if yard.place_back_if_out(cap):
		run_outs += 1
		last_result = "out: placed at the edge"
		hud.show_banner("OUT - back to the edge")
	elif _shot_touched_lip:
		run_lip_misses += 1
		last_result = "lip, not in"


func _physics_process(_delta: float) -> void:
	if cap.is_shooting and yard.hole != null:
		if yard.hole.is_captured(cap):
			in_hole = true
		elif yard.hole.overlaps_opening(cap):
			_shot_touched_lip = true
	if _pending_debug_ticks < 0:
		return
	_pending_debug_ticks -= 1
	if _pending_debug_ticks <= 0:
		_pending_debug_ticks = -1
		cap.shoot(tuning.debug_direction.normalized() * tuning.debug_impulse)


func _process(_delta: float) -> void:
	# The meter locks while the cap moves, and once it's in the hole (Reset starts a new run).
	hud.power_meter.enabled = cap.is_settled() and _pending_debug_ticks < 0 and not in_hole
	var state := "moving" if cap.is_shooting else ("in the hole" if in_hole else "ready")
	var surface := yard.surface_at(cap.global_position)
	hud.set_readout("Cap: %s (%s) on %s\nRun: %d shot%s | lip misses %d | outs %d%s\nLast impulse: %.2f\nLast distance: %.2f u (%.0f cm)\nPeak speed: %.2f u/s\nSettle time: %.2f s%s\nFPS: %d" % [
		cap.cap_type.display_name, state, surface.display_name.to_lower(),
		run_shots, "" if run_shots == 1 else "s", run_lip_misses, run_outs,
		(" | " + last_result) if not last_result.is_empty() else "",
		cap.last_impulse, cap.last_distance, cap.last_distance * 10.0,
		cap.last_peak_speed, cap.last_duration, " (TIMEOUT)" if cap.last_timed_out else "",
		Engine.get_frames_per_second()])
