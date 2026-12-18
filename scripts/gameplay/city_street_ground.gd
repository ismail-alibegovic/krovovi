extends "res://scripts/gameplay/sarajevo_ground.gd"
## Decor only. Shared street layer for the non-Sarajevo cities.
##
## Reuses the approved Sarajevo system unchanged (continuous street floor,
## cross-alleys, eave walkways, plinths, world-anchored lattice) and adds city
## materials plus small street furniture. Subclasses choose the floor pattern
## and colours (_floor_params) and draw their own props.
##
## Street furniture is placed only where no building can be drawn over it:
## every candidate's screen footprint is tested against the screen silhouette
## of each house (roof top + visible walls down to the ground), so a lamp is
## never cut by a facade, and nothing is ever placed on a roof or landing area.

const PROP_SPACING := 0.95
const PROPS_PER_HOUSE := 4

## Street furniture: {"kind": String, "pos": Vector2 (local ground), "seed": int}
var props: Array[Dictionary] = []
var _occluders: Array[PackedVector2Array] = []
var _corner_props: Array[Dictionary] = []


## Collects the inherited street-corner lamps/trees with their route step
## instead of drawing them directly (see configure).
func _prop(pos: Vector2, tree: bool, i: int) -> void:
	_corner_props.append({"pos": pos, "tree": tree, "step": i})


func configure(roofs: Array[RooftopGeometry], p_origin_x: float = 0.0, p_origin_y: float = 0.0) -> void:
	_corner_props.clear()
	super.configure(roofs, p_origin_x, p_origin_y)
	_occluders.clear()
	props.clear()
	for data in houses:
		_occluders.append(_house_silhouette(data))
	# Placement runs strictly in route order: a roof's street-corner lamp or
	# tree, then the furniture along its own street. Roofs streamed in later
	# can therefore never take the place of furniture already on screen; they
	# can only hide it behind their own walls (the occlusion test).
	lamps.clear()
	trees.clear()
	for data in houses:
		for corner in _corner_props:
			if int(corner.step) == int(data.step):
				_try_prop("tree" if corner.tree else "lamp", corner.pos, _seed_at(corner.pos))
		_place_house_props(data)
	_corner_props.clear()
	props.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.pos as Vector2).x + (a.pos as Vector2).y < (b.pos as Vector2).x + (b.pos as Vector2).y)
	_redraw_layers()


## Stable per-position seed in the un-rebased frame.
func _seed_at(pos: Vector2) -> int:
	var key := Vector2i(floori((pos.x+origin_x)/STEP), floori((pos.y+origin_y)/STEP))
	return absi(key.x*73856093 ^ key.y*19349663) % 100003


func _house_silhouette(data: Dictionary) -> PackedVector2Array:
	var r: Rect2 = data.rect
	var z := float(data.z)
	var pts := PackedVector2Array([
		_p(r.position, z), _p(Vector2(r.end.x, r.position.y), z), _p(r.end, z), _p(Vector2(r.position.x, r.end.y), z),
		_p(Vector2(r.position.x, r.end.y)), _p(r.end), _p(Vector2(r.end.x, r.position.y)),
	])
	# A little headroom for chimneys, parapets and rooftop gardens.
	pts.append(_p(r.get_center(), z + 1.1))
	return Geometry2D.convex_hull(pts)


## Screen footprint (world pixels) of a prop standing at [param pos].
func _footprint(kind: String, pos: Vector2) -> PackedVector2Array:
	var size := _prop_size(kind)
	var base := _p(pos)
	return PackedVector2Array([base + Vector2(-size.x * .5, 3), base + Vector2(size.x * .5, 3),
		base + Vector2(size.x * .5, -size.y), base + Vector2(-size.x * .5, -size.y)])


## Width/height in pixels of each prop kind; subclasses extend this.
func _prop_size(kind: String) -> Vector2:
	match kind:
		"lamp": return Vector2(12, 36)
		"tree": return Vector2(34, 44)
	return Vector2(16, 16)


func _try_prop(kind: String, pos: Vector2, seed: int) -> bool:
	if _inside_house(pos, .30):
		return false
	for other in props:
		if (other.pos as Vector2).distance_to(pos) < PROP_SPACING:
			return false
	var foot := _footprint(kind, pos)
	for shape in _occluders:
		if not Geometry2D.intersect_polygons(foot, shape).is_empty():
			return false
	props.append({"kind": kind, "pos": pos, "seed": seed})
	return true


## Candidate spots on the open (south and east) sides of a house, where the
## camera actually sees street. Selection is hashed in the un-rebased frame,
## so the same house always gets the same furniture while Endless streams.
func _place_house_props(data: Dictionary) -> void:
	var r: Rect2 = data.rect
	var placed := 0
	for d in [0.62, 1.15, 1.7, 2.3]:
		for t in [0.22, 0.5, 0.78]:
			for side in 2:
				if placed >= PROPS_PER_HOUSE:
					return
				var pos := Vector2(lerpf(r.position.x, r.end.x, t), r.end.y + d) if side == 0 \
					else Vector2(r.end.x + d, lerpf(r.position.y, r.end.y, t))
				var seed := _seed_at(pos)
				if seed % 5 == 4:
					continue
				var kind := _choose_prop(seed, d)
				if kind != "" and _try_prop(kind, pos, seed):
					placed += 1


## Subclasses map a seed to a prop kind ("" for none).
func _choose_prop(_seed: int, _distance: float) -> String:
	return ""


func _draw_details(ci: CanvasItem) -> void:
	if houses.is_empty():
		return
	_paving(ci)
	for data in houses:
		_foundation(ci, data)
	for prop in props:
		_draw_prop(ci, str(prop.kind), prop.pos, int(prop.seed))


func _draw_prop(ci: CanvasItem, kind: String, pos: Vector2, _seed: int) -> void:
	match kind:
		"lamp": _lamp(ci, pos)
		"tree": _tree(ci, pos)


## Soft elliptical contact shadow under a prop.
func _contact(ci: CanvasItem, pos: Vector2, radius: float, alpha: float = .22) -> void:
	ci.draw_set_transform(_p(pos), 0, Vector2(1, .32))
	ci.draw_circle(Vector2(2, 1), radius, Color(.07, .07, .10, alpha), true, -1, true)
	ci.draw_set_transform(Vector2.ZERO)


## Warm pool of light on the paving.
func _light_pool(ci: CanvasItem, pos: Vector2, radius: float, col: Color) -> void:
	ci.draw_set_transform(_p(pos), 0, Vector2(1, .31))
	for i in range(4, 0, -1):
		ci.draw_circle(Vector2.ZERO, float(i) * radius * .25, Color(col, .032), true, -1, true)
	ci.draw_set_transform(Vector2.ZERO)
