class_name FlickTuning
extends Resource
## Every number the pull-back flick uses. Drag lengths are world units on the ground plane.

@export_group("Touch")
## How close (viewport px, 1280x720 base) a touch must start to the cap to grab it.
@export var hit_radius_px: float = 90.0
## Drags shorter than this cancel the shot.
@export var min_drag: float = 0.25
## Drags longer than this are clamped.
@export var max_drag: float = 2.5

@export_group("Pool-style aim view")
## Degrees the aim swings per pixel of sideways drag (drag anywhere away from the cap).
@export var aim_rotate_deg_per_px: float = 0.25
## A touch away from the cap that moves less than this (px) counts as a tap: back to bird's-eye.
@export var tap_max_move_px: float = 12.0
## Longest the always-on aim line is drawn (world units) when nothing is in the way.
@export var aim_line_max_length: float = 12.0
## While pulling in the aim view: degrees the aim turns per pixel the finger slides sideways (like pointing a gun).
## Negative flips it (slide right = aim left, like a slingshot).
@export var pull_steer_deg_per_px: float = 0.15
## While pulling in the aim view: screen pixels pulled straight down for zero and full power (1280x720 base).
@export var pull_min_px: float = 30.0
@export var pull_max_px: float = 220.0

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
@export var preview_max_dots: int = 48
## Multiplier on the predicted slide distance used for the dotted guide.
@export var preview_scale: float = 1.0

@export_group("Debug shot")
@export var debug_spawn: Vector3 = Vector3(-5.5, 0.0, 2.5)
@export var debug_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
@export var debug_impulse: float = 4.0


## 0..1 power from a ground-plane drag length. Returns -1 inside the dead zone.
func power_from_drag(drag: float) -> float:
	if drag < min_drag:
		return -1.0
	return clampf((drag - min_drag) / (max_drag - min_drag), 0.0, 1.0)


## 0..1 power from pixels pulled down the screen in the aim view. Returns -1 inside the dead zone.
func power_from_pull_px(px: float) -> float:
	if px < pull_min_px:
		return -1.0
	return clampf((px - pull_min_px) / (pull_max_px - pull_min_px), 0.0, 1.0)


func ease_curve(t: float) -> float:
	return pow(clampf(t, 0.0, 1.0), ease_exponent)


func impulse_from_power(t: float) -> float:
	return lerpf(min_impulse, max_impulse, ease_curve(t))
