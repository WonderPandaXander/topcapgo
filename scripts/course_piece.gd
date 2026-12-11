class_name CoursePiece
extends Node3D
## One stretch of a course's ground: a flat rectangle, axis-aligned, placed by its centre. A course is a chain of
## these laid edge to edge. Everything that isn't covered by an in-bounds piece is out of bounds.
## Pieces with `out_of_bounds` on (a gutter) are drawn with their own surface but still count as out.

@export var size: Vector2 = Vector2(10.0, 4.0)  ## X by Z
@export var surface: SurfaceType = preload("res://config/surfaces/smooth_concrete.tres")
## Shown in a banner when a cap first gets here ("The alley"). Empty: part of the place before it.
@export var place_name: String = ""
@export var out_of_bounds: bool = false
## Floor friction. The lower of this and the cap's friction counts, so below the caps' (0.25 / 0.32) the ground is
## slippery and caps run on further (polished tiles).
@export var friction: float = 1.0


func rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.z - size.y * 0.5, size.x, size.y)


## Inclusive containment of a course-local XZ point, grown by `grow` on every side (negative shrinks).
func has_point(p: Vector2, grow: float = 0.0) -> bool:
	var r := rect().grow(grow)
	return p.x >= r.position.x and p.x <= r.end.x and p.y >= r.position.y and p.y <= r.end.y


func distance_to(p: Vector2) -> float:
	var r := rect()
	return p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))
