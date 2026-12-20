class_name RouteStep
extends Resource
## One jump in a route. The step's rooftop is the destination; [member direction]
## and [member gap] describe how it sits relative to the previous rooftop.
## The first step of a route is the starting rooftop and ignores both.

@export var rooftop: RooftopDef
## Landing surface height in world units; main route uses zero.
@export_range(-1.0, 1.0, 0.05) var elevation: float = 0.0
## One of Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1).
@export var direction: Vector2i = Vector2i(1, 0)
## Edge-to-edge gap between the previous rooftop and this one, in ground units.
@export_range(0.2, 8.0, 0.05) var gap: float = 2.0
