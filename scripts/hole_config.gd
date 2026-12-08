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
## Collision sides used to build the round opening (inner faces of a ring of boxes).
@export var segments: int = 24
## Width of the painted rim ring around the opening (visual only).
@export var rim_width: float = 0.07

@export_group("Capture")
@export var capture_depth: float = 0.06
@export var capture_speed: float = 0.5
## Slack on the footprint test for floating-point error when the cap touches the pit wall.
@export var footprint_tolerance: float = 0.012

@export_group("Look")
@export var pit_color: Color = Color(0.07, 0.06, 0.05)
@export var rim_color: Color = Color(0.85, 0.84, 0.8)
