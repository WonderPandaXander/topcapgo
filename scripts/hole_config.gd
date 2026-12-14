class_name HoleConfig
extends Resource
## The hole: a real opening in the floor with a shallow pit. A cap is IN when all three hold:
##   1. its whole footprint is inside the opening (seen from above),
##   2. its centre is more than capture_depth below the floor surface,
##   3. it is moving slower than capture_speed.

@export_group("Shape (1 unit = 10 cm)")
## Radius of the opening. The cap radius is 0.25, so the cap's centre must be within radius - 0.25 to drop.
@export var radius: float = 0.45
## How deep the pit floor is below the yard floor. Deeper than a cap is tall, so a cap in the pit can't slide out.
@export var pit_depth: float = 0.16
## Rounded-off lip: a bevel round the top of the opening, this deep. A cap skimming fast over the hole dips less
## than this, rides up the bevel and carries on. A slower cap drops below it and hits the pit wall.
## A cap resting with its edge only on the bevel slides in.
@export var lip_bevel: float = 0.04
## How far the bevel reaches out from the pit wall. The opening at floor level is radius + lip_bevel_width.
@export var lip_bevel_width: float = 0.04
## Collision sides used to build the round opening (inner faces of a ring of boxes).
@export var segments: int = 32
## Odd-shaped hole: the opening's corners in the hole's local XZ plane (a convex polygon round the centre, any
## winding). Empty = a round hole of `radius`. The cap only drops where its whole footprint fits inside.
@export var shape: PackedVector2Array = PackedVector2Array()
## Build a shaped hole's collision from convex wedges (sharp-cornered shapes like a trapezium, whose triangle mesh
## caught sliding caps) instead of one triangle mesh (round-ish shapes: wedges throw caps back out sideways).
@export var convex_wedges: bool = false
## How far the hole's collision sits below the floor top. Caps sink about 1.4 mm into box floors but less into the
## hole's triangle mesh, so a flush hole left a tiny step at the square's edge that stopped caps dead and threw
## them back. Only used when the floor is boxes (courses).
@export var seam_drop: float = 0.0
## Pit walls and bevel soak up bounce (absorbent material), so caps don't spring back out of the hole.
@export var wall_bounce: float = 0.3
## Width of the painted band round the top of the opening, outside the bevel (visual only).
@export var rim_width: float = 0.04

@export_group("Capture")
@export var capture_depth: float = 0.06
@export var capture_speed: float = 0.5
## Slack on the footprint test for floating-point error when the cap touches the pit wall.
@export var footprint_tolerance: float = 0.012

@export_group("Look")
@export var pit_color: Color = Color(0.07, 0.06, 0.05)
@export var rim_color: Color = Color(0.85, 0.84, 0.8)
