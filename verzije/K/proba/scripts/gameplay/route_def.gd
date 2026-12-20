class_name RouteDef
extends Resource
## A handcrafted sequence of rooftops. Step 0 is the starting rooftop; every
## following step adds one jump.

@export var id: StringName = &"main"
@export var display_name: String = "Dusk over the old town"
@export var steps: Array[RouteStep] = []


func jump_count() -> int:
	return maxi(steps.size() - 1, 0)
