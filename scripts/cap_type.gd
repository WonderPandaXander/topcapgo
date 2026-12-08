class_name CapType
extends Resource
## One kind of bottle cap. Values are provisional until playtested; the shot harness
## measures what they actually do.

@export var display_name: String = "Cap"
@export var mass: float = 1.0
@export_range(0.0, 2.0, 0.01) var friction: float = 0.3
@export_range(0.0, 1.0, 0.01) var bounce: float = 0.1
@export var linear_damp: float = 0.3
@export var angular_damp: float = 1.0
@export var color: Color = Color(0.85, 0.15, 0.12)
## Colour of the coin that sits inside the open cap (cosmetic, for later customisation).
@export var insert_color: Color = Color(0.85, 0.68, 0.25)
