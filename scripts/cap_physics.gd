class_name CapPhysics
extends RigidBody3D
## A bottle cap that slides and spins flat like a puck. It only moves through impulses;
## reset_to() is the only teleport: used for reset and out-of-bounds edge placement.

signal shot_started
signal shot_settled(distance: float, peak_speed: float, duration: float)

@export var cap_type: CapType:
	set(value):
		cap_type = value
		if is_node_ready():
			apply_cap_type()

@export_group("Shape (provisional, 1 unit = 10 cm)")
@export var radius: float = 0.25
@export var height: float = 0.08

@export_group("Settling")
## Sliding speed (horizontal) below which the cap counts as stopped. Vertical speed is left out: a cap resting on
## the floor keeps a tiny up/down solver jitter that isn't motion.
@export var settle_speed: float = 0.05
## ...as long as it isn't falling (into the hole or off the world) faster than this.
@export var settle_fall_speed: float = 0.5
@export var settle_time: float = 0.3
@export var max_settle_time: float = 8.0
## A cap that drops below this height has fallen off the world: the shot ends at once (the yard then puts it back).
@export var fall_limit_y: float = -2.0

@export_group("Visual")
@export var build_visual: bool = true

var is_shooting: bool = false
var last_impulse: float = 0.0
## Horizontal direction of the most recent shot (unit vector).
var last_shot_direction: Vector3 = Vector3.RIGHT
var last_distance: float = 0.0
var last_peak_speed: float = 0.0
var last_duration: float = 0.0
var last_timed_out: bool = false
## Largest tilt from upright seen since the last shot started (degrees).
var max_tilt_deg: float = 0.0

var _start_position: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _slow_time: float = 0.0
var _peak_speed: float = 0.0

@onready var _collider: CollisionShape3D = $Collider
@onready var _visual: CapVisual = $Visual


func _ready() -> void:
	add_to_group(&"caps")
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	continuous_cd = true
	# Combine: the cap's own damping plus any surface zone it is on (rough concrete, sand).
	# The project's default damping is 0, so on plain floor this is exactly the cap's value.
	linear_damp_mode = RigidBody3D.DAMP_MODE_COMBINE
	angular_damp_mode = RigidBody3D.DAMP_MODE_COMBINE
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_collider.shape = shape
	_visual.visible = build_visual
	if build_visual:
		_visual.build(radius, height)
	apply_cap_type()


## Swap mass/friction/damping/colour in place. Position and velocity are untouched.
func apply_cap_type() -> void:
	if cap_type == null:
		return
	mass = cap_type.mass
	var mat := PhysicsMaterial.new()
	mat.friction = cap_type.friction
	mat.bounce = cap_type.bounce
	physics_material_override = mat
	linear_damp = cap_type.linear_damp
	angular_damp = cap_type.angular_damp
	if build_visual and _visual != null:
		_visual.set_colors(cap_type.color, cap_type.insert_color)


## The ground under the cap can be slippery (polished tiles on a course). The lower of the cap's and the floor's
## friction counts, so the course lowers the cap's own friction while it is on such ground. Only the friction
## changes; it is a surface property, not a push.
func set_ground_friction(floor_friction: float) -> void:
	if cap_type == null or physics_material_override == null:
		return
	var f := minf(cap_type.friction, floor_friction)
	if not is_equal_approx(physics_material_override.friction, f):
		physics_material_override.friction = f


func is_settled() -> bool:
	return not is_shooting


func rest_height() -> float:
	return height * 0.5


## Fire a horizontal impulse. Returns false if a shot is already running (input is locked).
func shoot(impulse: Vector3) -> bool:
	if is_shooting:
		return false
	var flat := Vector3(impulse.x, 0.0, impulse.z)
	_start_position = global_position
	_elapsed = 0.0
	_slow_time = 0.0
	_peak_speed = 0.0
	max_tilt_deg = 0.0
	last_impulse = flat.length()
	if last_impulse > 0.0:
		last_shot_direction = flat / last_impulse
	is_shooting = true
	sleeping = false
	apply_central_impulse(flat)
	shot_started.emit()
	return true


## Teleport to a spot on the floor and stop. Allowed teleport: reset.
func reset_to(floor_point: Vector3) -> void:
	is_shooting = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis.IDENTITY, Vector3(floor_point.x, floor_point.y + rest_height(), floor_point.z))
	max_tilt_deg = 0.0


func tilt_deg() -> float:
	return rad_to_deg(global_basis.y.normalized().angle_to(Vector3.UP))


func _physics_process(delta: float) -> void:
	max_tilt_deg = maxf(max_tilt_deg, tilt_deg())
	if not is_shooting:
		return
	_elapsed += delta
	var speed := linear_velocity.length()
	_peak_speed = maxf(_peak_speed, speed)
	var sliding := Vector2(linear_velocity.x, linear_velocity.z).length()
	# A body the engine has put to sleep has stopped, even if it still reports the velocity it had (a cap that came
	# to rest perched on a rock went to sleep showing 0.18 and never "settled").
	if sleeping or (sliding < settle_speed and absf(linear_velocity.y) < settle_fall_speed):
		_slow_time += delta
	else:
		_slow_time = 0.0
	if _slow_time >= settle_time or global_position.y < fall_limit_y:
		_finish(false)
	elif _elapsed >= max_settle_time:
		push_warning("Cap did not settle within %.1f s (speed %.3f); force-stopping." % [max_settle_time, speed])
		_finish(true)


func _finish(timed_out: bool) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	is_shooting = false
	var moved := global_position - _start_position
	moved.y = 0.0
	last_distance = moved.length()
	last_peak_speed = _peak_speed
	last_duration = _elapsed
	last_timed_out = timed_out
	shot_settled.emit(last_distance, last_peak_speed, last_duration)
