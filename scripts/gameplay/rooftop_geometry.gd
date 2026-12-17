class_name RooftopGeometry
extends RefCounted
## Runtime placement of a rooftop: a definition plus its ground-plane position.
## Landing logic and camera framing both work from this object.

var def: RooftopDef
var step_index: int = 0
var elevation: float = 0.0
## Centre of the full visual top surface, in ground coordinates.
var center: Vector2 = Vector2.ZERO
## Landable surface in ground coordinates.
var landing_rect: Rect2 = Rect2()
## Centre of the landing surface in ground coordinates.
var landing_center: Vector2 = Vector2.ZERO


func _init(p_def: RooftopDef = null, p_center: Vector2 = Vector2.ZERO, p_index: int = 0, p_elevation: float = 0.0) -> void:
	elevation = p_elevation
	def = p_def
	center = p_center
	step_index = p_index
	if def != null:
		var local := def.landing_rect_local()
		landing_rect = Rect2(center + local.position, local.size)
		landing_center = landing_rect.get_center()


func to_world(p_ground: Vector2, z: float = 0.0) -> Vector2:
	## World position of a ground point relative to this rooftop's local frame.
	return center + p_ground


func landing_half_extent(axis_dir: Vector2i) -> float:
	return landing_rect.size.x * 0.5 if absi(axis_dir.x) == 1 else landing_rect.size.y * 0.5
