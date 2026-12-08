class_name FlickTuning
extends Resource
## Every number the shot uses: power meter, impulse range, aim visuals and the debug shot.
## Camera touch controls (orbit, tilt, zoom) are exported on the Camera node.

@export_group("Power meter")
## Meter travel below this (0..1) cancels the shot when you let go.
@export_range(0.0, 0.5) var meter_dead_zone: float = 0.06

@export_group("Power")
@export var min_impulse: float = 0.6
@export var max_impulse: float = 8.0
## Power curve: impulse = lerp(min, max, pow(t, ease_exponent)). Above 1 gives finer control at low power.
@export var ease_exponent: float = 1.6

@export_group("Aim visuals")
@export var arrow_min_length: float = 0.4
@export var arrow_max_length: float = 1.6
@export var arrow_width: float = 0.12
@export var preview_dot_spacing: float = 0.3
@export var preview_max_dots: int = 64
## Multiplier on the predicted slide distance used for the dotted guide while charging.
@export var preview_scale: float = 1.0
## Longest the aim line is drawn (world units) when nothing is in the way.
@export var aim_line_max_length: float = 16.0

@export_group("Debug shot")
@export var debug_spawn: Vector3 = Vector3(-5.5, 0.0, 2.5)
@export var debug_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
@export var debug_impulse: float = 4.0


func ease_curve(t: float) -> float:
	return pow(clampf(t, 0.0, 1.0), ease_exponent)


func impulse_from_power(t: float) -> float:
	return lerpf(min_impulse, max_impulse, ease_curve(t))
