class_name SurfaceType
extends Resource
## A floor surface. Grip comes from extra damping added on top of the cap's own damping while the cap is on it
## (a damping zone, so the floor stays one flat piece with no seams). Smooth concrete adds nothing: it is the M1 floor.

@export var display_name: String = "Smooth concrete"
## Added to the cap's linear damping while it is on this surface (per second).
@export var extra_linear_damp: float = 0.0
## Added to the cap's spin damping while it is on this surface (per second).
@export var extra_angular_damp: float = 0.0

@export_group("Look")
@export var color: Color = Color(0.56, 0.55, 0.53)
## How strong the generated grain is (0 = flat colour).
@export_range(0.0, 1.0) var grain: float = 0.16
## Grain size: higher = finer.
@export var grain_frequency: float = 0.02
@export var grain_seed: int = 7
## Hairline cracks drawn into the texture.
@export var cracks: int = 5
## Shine: lower is glossier (polished stoep paint).
@export_range(0.0, 1.0) var roughness: float = 0.95
