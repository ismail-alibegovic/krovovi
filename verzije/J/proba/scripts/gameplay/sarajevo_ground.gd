extends Node2D
## Decor only. No input or references to the route, player or random generator.
## Sarajevo ground: a continuous cobbled street floor under the whole view plus
## the mahala details around the existing roofs (eave walkways, cross-alleys,
## stone plinths, contact shadows, lamps and trees). It changes no gameplay
## data.
##
## Two canvas items share the world transform, both above the backdrop and
## below every rooftop (absolute z 0, drawn in this order):
##   this node paints the street floor: one quad covering the view, paved by
##   street_floor.gdshader in the un-rebased world frame (no tiles, no seams,
##   nothing streams in);
##   Details paints walkways, alley lanes, plinths and props per house.
## Both dissolve into dusk haze at the horizon line (see set_horizon).

const GRADE := -2.58
const STEP := 0.42
const INSET := 0.032
const EARTH := Color("504a48")
const GROUND_DARK := Color("2a2d3a")
const SETT := Color("7a6d60")
const MORTAR := Color("4b443f")
const CURB := Color("978472")
## The floor quad reaches this far (screen pixels) past every view edge.
const FLOOR_MARGIN := 96.0
const FLOOR_SHADER := preload("res://scripts/gameplay/street_floor.gdshader")
const BLEND_SHADER := preload("res://scripts/gameplay/ground_blend.gdshader")
const WEAR_SCALE := 0.23
const DAMP_SCALE := 0.11

class DetailsLayer extends Node2D:
	var ground: Node2D

	func _ready() -> void:
		z_as_relative = false
		z_index = 0
		# Discs and glows are mipmapped textured quads (see _disc).
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var mat := ShaderMaterial.new()
		mat.shader = BLEND_SHADER
		material = mat

	var ambient_only := false

	func _draw() -> void:
		if ground == null:
			return
		if ambient_only:
			ground._draw_ambient_props(self)
		else:
			ground._draw_details(self)

var houses: Array[Dictionary] = []
var streets: Dictionary = {}
var walkways: Dictionary = {}
## Street-level overlay cells: key -> 1 (alley lane) or 2 (eave walkway).
## Everything else is the continuous floor.
var tiles: Dictionary = {}
var trees: Array[Vector2] = []
var lamps: Array[Vector2] = []
var limits: Rect2
## Accumulated Endless rebase shift (kept as two doubles). Tile keys, cobble
## colours and the floor lattice are computed in this un-rebased frame so a
## rebase never re-quantizes or recolours the paving. Classic always uses zero.
var origin_x := 0.0
var origin_y := 0.0
## Horizon band in screen fractions: the floor and details are invisible
## above [member horizon_top] and solid below [member horizon_solid].
var horizon_top := 0.30
var horizon_solid := 0.37
## Last floor rectangle drawn, in local (world) pixels.
var floor_rect := Rect2()
var _details: DetailsLayer
## Ambient squares have their own layer: when the camera brings new cells in,
## only this layer is redrawn, never the paving.
var _ambient_layer: DetailsLayer
var _floor_material: ShaderMaterial

## Ambient street life on the open squares between blocks: one candidate per
## world cell of AMBIENT_CELL x AMBIENT_CELL lattice steps, decided once when
## the cell first comes near the view and kept while it stays near (bounded:
## cells far outside the view are forgotten). Positions are world-anchored
## (un-rebased), so rebase and streaming never move or swap them.
const AMBIENT_CELL := 5
const AMBIENT_CHANCE := 23
const AMBIENT_CLEARANCE := 1.2
## Decision per world cell: {} or {"kind": String, "world": Vector2, "seed": int}.
var ambient: Dictionary = {}
const AMBIENT_DECIDE := 200.0
var _ambient_centre := Vector2(INF, INF)
var _ambient_zoom := 0.0
## Screen silhouettes of the houses (roof + walls to the street) in local
## pixels: street furniture is never placed where a facade would cut it.
var _occluders: Array[PackedVector2Array] = []


func _init() -> void:
	z_as_relative = false
	z_index = 0
	_floor_material = ShaderMaterial.new()
	_floor_material.shader = FLOOR_SHADER
	material = _floor_material
	for key: String in _floor_params():
		_floor_material.set_shader_parameter(key, _floor_params()[key])
	_apply_horizon()


## Floor look per city; subclasses override. Keys are shader uniforms.
func _floor_params() -> Dictionary:
	return {
		"pattern": 0,
		"stone_dark": SETT.darkened(.27),
		"stone_light": SETT.lerp(CURB, .18),
		"joint": MORTAR.darkened(.32),
		"worn": CURB,
		"tone_spread": .9,
		"density": Vector2i(2, 2),
		"inset": .03,
		"roundness": .06,
		"joint_strength": .62,
		"haze": Color("6b5a66"),
	}


func _ready() -> void:
	set_process(true)
	_update_floor_rect(true)


func _process(_delta: float) -> void:
	_update_floor_rect(false)
	_update_ambient()


## Keep one quad over the whole view (plus a margin). Only its corners move;
## the paving itself is computed per pixel in world space, so it cannot slide.
func _update_floor_rect(force: bool) -> void:
	if not is_inside_tree():
		return
	var view := get_viewport_rect()
	var inv := get_global_transform_with_canvas().affine_inverse()
	var a: Vector2 = inv * (view.position - Vector2(FLOOR_MARGIN, FLOOR_MARGIN))
	var b: Vector2 = inv * (view.end + Vector2(FLOOR_MARGIN, FLOOR_MARGIN))
	var want := Rect2(a, Vector2.ZERO).expand(b)
	if force or not floor_rect.encloses(want) or floor_rect.get_area() > want.get_area() * 2.2:
		floor_rect = want.grow(maxf(want.size.x, want.size.y) * .25)
		queue_redraw()


## True when the floor quad covers every pixel of the current view.
func covers_view() -> bool:
	var view := get_viewport_rect()
	var inv := get_global_transform_with_canvas().affine_inverse()
	return floor_rect.has_point(inv * view.position) and floor_rect.has_point(inv * view.end) \
		and floor_rect.has_point(inv * Vector2(view.end.x, view.position.y)) and floor_rect.has_point(inv * Vector2(view.position.x, view.end.y))


## Horizon band (screen fractions, 0 = top) shared by floor and details.
func set_horizon(top: float, solid: float) -> void:
	horizon_top = top
	horizon_solid = solid
	_apply_horizon()


func _apply_horizon() -> void:
	_floor_material.set_shader_parameter("horizon_top", horizon_top)
	_floor_material.set_shader_parameter("horizon_solid", horizon_solid)
	for layer: DetailsLayer in [_details, _ambient_layer]:
		if layer != null and layer.material is ShaderMaterial:
			var m := layer.material as ShaderMaterial
			m.set_shader_parameter("fade_start", horizon_top + .006)
			m.set_shader_parameter("fade_end", horizon_solid + .01)
			m.set_shader_parameter("haze", _floor_params()["haze"])


## Anchor the floor lattice and noise in the un-rebased frame (doubles on the
## CPU, split into whole cells plus a float remainder for the GPU).
func _apply_origin() -> void:
	var cx := floorf(origin_x / STEP)
	var cy := floorf(origin_y / STEP)
	_floor_material.set_shader_parameter("origin_cells", Vector2i(int(cx), int(cy)))
	_floor_material.set_shader_parameter("origin_rem", Vector2(origin_x - cx * STEP, origin_y - cy * STEP))
	for layer in [["wear", WEAR_SCALE], ["damp", DAMP_SCALE]]:
		var px := cx * float(layer[1])
		var py := cy * float(layer[1])
		_floor_material.set_shader_parameter(layer[0] + "_base", Vector2i(int(floorf(px)), int(floorf(py))))
		_floor_material.set_shader_parameter(layer[0] + "_off", Vector2(px - floorf(px), py - floorf(py)))


func configure(roofs: Array[RooftopGeometry], p_origin_x: float = 0.0, p_origin_y: float = 0.0) -> void:
	origin_x = p_origin_x
	origin_y = p_origin_y
	_apply_origin()
	houses.clear()
	streets.clear()
	walkways.clear()
	tiles.clear()
	trees.clear()
	lamps.clear()
	if roofs.is_empty():
		_occluders.clear()
		_redraw_layers()
		return
	for r in roofs:
		var size := Vector2(r.def.width,r.def.depth)
		var box := Rect2(r.center-size*.5,size)
		if houses.is_empty():
			limits = box
		else:
			limits = limits.merge(box)
		houses.append({"rect":box,"wall":r.def.wall_color,"depth":r.def.facade_depth,"z":r.elevation,"step":r.step_index})
	_occluders.clear()
	for data in houses:
		_occluders.append(_house_silhouette(data))
	# Connect each cross-alley to its two eaves. The eave strips connect to the
	# next corner on the same street; the floor joins every piece.
	for data in houses:
		var r: Rect2 = data.rect
		_raster(Rect2(r.position.x-.32, r.end.y+.06, r.size.x+.72, .54), walkways)
		_raster(Rect2(r.end.x+.06, r.position.y-.28, .53, r.size.y+.67), walkways)
	for h in range(1,houses.size()):
		# Props alternate by route step, not by list position, so a retiring
		# Endless roof never toggles lamps or trees on the visible block.
		var i := int(houses[h].step)
		if int(houses[h-1].step) != i-1:
			continue
		var a: Rect2 = houses[h-1].rect
		var b: Rect2 = houses[h].rect
		var shift := b.get_center()-a.get_center()
		if absf(shift.x)>absf(shift.y) and absf(shift.y)<.1:
			var l := a if shift.x>0 else b
			var r := b if shift.x>0 else a
			var space := r.position.x-l.end.x
			if space < .35:
				continue
			var y0 := minf(l.position.y,r.position.y)-.72
			var y1 := maxf(l.end.y,r.end.y)+1.48
			_raster(Rect2(l.end.x-.12,y0,space+.24,y1-y0),streets)
			_raster(Rect2(l.position.x-.26,y1-.98,r.end.x-l.position.x+.93,.82),streets)
			_prop(Vector2(l.end.x+.30, y1-.94), false, i)
			_prop(Vector2(r.position.x-.18, y1+.36), true, i)
		elif absf(shift.x)<.1:
			var n := a if shift.y>0 else b
			var s := b if shift.y>0 else a
			var space := s.position.y-n.end.y
			if space < .35:
				continue
			var x0 := minf(n.position.x,s.position.x)-.63
			var x1 := maxf(n.end.x,s.end.x)+1.50
			_raster(Rect2(x0,n.end.y-.13,x1-x0,space+.24),streets)
			_raster(Rect2(x1-.98,n.position.y-.24,.82,s.end.y-n.position.y+.92),streets)
			_prop(Vector2(x1-.92,n.end.y+.28), false, i)
			_prop(Vector2(x1+.30,s.position.y-.28), true, i)
	for key: Vector2i in streets:
		tiles[key] = 1
	for key: Vector2i in walkways:
		tiles[key] = 2
	if _details == null:
		_details = DetailsLayer.new()
		_details.name = "Details"
		_details.ground = self
		add_child(_details)
		_ambient_layer = DetailsLayer.new()
		_ambient_layer.name = "Ambient"
		_ambient_layer.ground = self
		_ambient_layer.ambient_only = true
		_ambient_layer.modulate = Color(0.82,0.78,0.90,0.79)
		add_child(_ambient_layer)
		_apply_horizon()
	_redraw_layers()


func _redraw_layers() -> void:
	queue_redraw()
	if _details != null:
		_details.queue_redraw()
	if _ambient_layer != null:
		_ambient_layer.queue_redraw()


func _prop(pos: Vector2, tree: bool, i: int) -> void:
	if tree and i%3 != 1:
		return
	if not tree and i%2 != 0:
		return
	if _inside_house(pos,.42):
		return
	if tree:
		trees.append(pos)
	else:
		lamps.append(pos)


func _inside_house(p: Vector2, margin: float = 0.0) -> bool:
	for h in houses:
		var r: Rect2 = h.rect
		if r.grow(margin).has_point(p):
			return true
	return false


## Local (rebased) position of a tile corner for a world-anchored tile key.
func _cell(key: Vector2i) -> Vector2:
	return Vector2(float(key.x)*STEP-origin_x, float(key.y)*STEP-origin_y)


func _raster(rect: Rect2, cells: Dictionary) -> void:
	for y in range(floori((rect.position.y+origin_y)/STEP), ceili((rect.end.y+origin_y)/STEP)):
		for x in range(floori((rect.position.x+origin_x)/STEP), ceili((rect.end.x+origin_x)/STEP)):
			var key := Vector2i(x,y)
			var pos := _cell(key)+Vector2(.5,.5)*STEP
			if rect.has_point(pos) and not _inside_house(pos,-.08):
				cells[key] = true


func _p(p: Vector2, z: float = GRADE) -> Vector2:
	return Iso.project(p,z)


# ---------------------------------------------------------------------------
# Street floor (one quad, paved by street_floor.gdshader)
# ---------------------------------------------------------------------------
func _draw() -> void:
	if floor_rect.size.x > 0.0 and floor_rect.size.y > 0.0:
		draw_rect(floor_rect, Color.WHITE)


# ---------------------------------------------------------------------------
# Near mahala block (above the backdrop, below the rooftops)
# ---------------------------------------------------------------------------
func _draw_details(ci: CanvasItem) -> void:
	if houses.is_empty():
		return
	_paving(ci)
	for data in houses:
		_foundation(ci, data)
	for pos in lamps:
		_lamp(ci, pos)
	for pos in trees:
		_tree(ci, pos)


func _batch_rect(ci: CanvasItem, rect: Rect2, col: Color) -> void:
	DrawBatch.rect(ci, rect, col)


func _batch_colored(ci: CanvasItem, points: PackedVector2Array, col: Color) -> void:
	DrawBatch.colored_polygon(ci, points, col)


func _batch_gradient(ci: CanvasItem, points: PackedVector2Array, colors: PackedColorArray) -> void:
	DrawBatch.polygon(ci, points, colors)


func _tile(ci: CanvasItem, rect: Rect2, col: Color) -> void:
	var a := rect.position
	var b := rect.end
	_batch_colored(ci, PackedVector2Array([_p(a),_p(Vector2(b.x,a.y)),_p(b),_p(Vector2(a.x,b.y))]), col)


## Alley lanes are worn paler by feet: a light glaze over the floor's own
## stones (same lattice), so the cobbles stay continuous underneath. Eave
## walkways are flatter slabs with a curb line toward the street.
func _paving(ci: CanvasItem) -> void:
	for key: Vector2i in tiles:
		var kind: int = tiles[key]
		var p := _cell(key)
		var hue := float(posmod(key.x*71+key.y*97+key.x*key.y*17,23))/22.0
		if kind == 1:
			_tile(ci,Rect2(p,Vector2(STEP,STEP)),Color(CURB.lightened(.1),.075+.035*hue))
			continue
		var stone := SETT.lerp(CURB,hue*.38)
		_tile(ci,Rect2(p+Vector2(INSET,INSET),Vector2(STEP-INSET*2,STEP-INSET*2)),stone)
		var right := key+Vector2i.RIGHT
		var down := key+Vector2i.DOWN
		if int(tiles.get(right,0)) != 2:
			ci.draw_line(_p(p+Vector2(STEP,0)),_p(p+Vector2(STEP,STEP)),Color(CURB,.62),1.2,true)
		if int(tiles.get(down,0)) != 2:
			ci.draw_line(_p(p+Vector2(0,STEP)),_p(p+Vector2(STEP,STEP)),Color(CURB,.62),1.2,true)


func _foundation(ci: CanvasItem, data: Dictionary) -> void:
	var r: Rect2 = data.rect
	# Slight eastward evening shadow attaches to actual footprint, not a screen rectangle.
	for layer in [2,1,0]:
		var pad := float(layer)*.105
		var shadow := Rect2(r.position+Vector2(.05,.065),r.size+Vector2(.36+pad,.30+pad))
		_tile(ci,shadow,Color(.065,.061,.072,.18))
	var bottom := GRADE
	var top := _plinth_top(data)
	var l := Vector2(r.position.x,r.end.y)
	var b := r.end
	var e := Vector2(r.end.x,r.position.y)
	var c: Color = Color("897462").lerp(data.wall,.27)
	_plinth(ci,l,b,top,bottom,c)
	_plinth(ci,b,e,top,bottom,c.darkened(.19))


## Top of the stone plinth: houses draw their walls down to Rooftop.PLINTH
## above the street (grounded walls); the plinth fills the rest, with a
## little overlap behind the wall.
func _plinth_top(data: Dictionary) -> float:
	return minf(float(data.z), GRADE + Rooftop.PLINTH + .04)


func _plinth(ci: CanvasItem, a: Vector2,b: Vector2,top: float,bottom: float,c: Color) -> void:
	_batch_gradient(ci, PackedVector2Array([_p(a,top),_p(b,top),_p(b,bottom),_p(a,bottom)]),
		PackedColorArray([c.darkened(.08),c.darkened(.08),c.darkened(.34),c.darkened(.34)]))
	for row in [0.08,.21]:
		var z := minf(bottom+row,top)
		ci.draw_line(_p(a,z),_p(b,z),Color(c.darkened(.31),.63),1.15,true)


func _lamp(ci: CanvasItem, g: Vector2) -> void:
	var pos := _p(g)
	_glow(ci,pos,22.4,Color(.91,.57,.27,.12),.31)
	var tip := _p(g,GRADE+.63)
	ci.draw_line(pos,tip,Color("514745"),2,true)
	_batch_rect(ci, Rect2(tip-Vector2(2.1,0.8),Vector2(4.2,4.7)),Color("bc9062"))
	_batch_colored(ci, PackedVector2Array([tip+Vector2(-3.6,-.4),tip+Vector2(3.6,-.4),tip+Vector2(0,-3.2)]),Color("4f4744"))


func _tree(ci: CanvasItem, g: Vector2) -> void:
	var pos := _p(g)
	_disc(ci,pos+Vector2(4,.6),16,Color(.10,.10,.14,.22),.3)
	var tip := _p(g,GRADE+.52)
	ci.draw_line(pos,tip,Color("615049"),2.8,true)
	for i in 8:
		var a := float(i)*2.40
		var p := tip+Vector2(cos(a),sin(a)*.72)*sqrt(float(i))*3.3
		_disc(ci,p,8.3-float(i%3),Color("48564a").lerp(Color("66705a"),float((i*7)%11)/16.0))


# ---------------------------------------------------------------------------
# Street furniture geometry (shared with the other cities)
# ---------------------------------------------------------------------------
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
	# Squares spread over the paving around their centre.
	var below := 3.0 if kind not in ["park", "terrace", "stalls"] else 22.0
	return PackedVector2Array([base + Vector2(-size.x * .5, below), base + Vector2(size.x * .5, below),
		base + Vector2(size.x * .5, -size.y), base + Vector2(-size.x * .5, -size.y)])


## Width/height in pixels of each prop kind; subclasses extend this.
func _prop_size(kind: String) -> Vector2:
	match kind:
		"lamp": return Vector2(12, 36)
		"tree": return Vector2(34, 44)
		"bench": return Vector2(28, 16)
		"planter": return Vector2(22, 20)
		"cesma": return Vector2(22, 34)
		"park": return Vector2(118, 64)
		"terrace": return Vector2(80, 40)
		"stalls": return Vector2(84, 42)
	return Vector2(16, 16)


# ---------------------------------------------------------------------------
# Ambient street life
# ---------------------------------------------------------------------------
func _update_ambient() -> void:
	if houses.is_empty() or not is_inside_tree():
		return
	var view := get_viewport_rect()
	var xf := get_global_transform_with_canvas()
	var inv := xf.affine_inverse()
	var shift := Vector2(origin_x, origin_y)
	var size := float(AMBIENT_CELL) * STEP
	# Hysteresis: re-decide only after the view has travelled about a cell
	# (or zoomed); cells are decided up to AMBIENT_DECIDE px beyond the view.
	var centre := Iso.unproject(inv * view.get_center(), GRADE) + shift
	var zoom := xf.get_scale().x
	if centre.distance_to(_ambient_centre) < size * .8 and absf(zoom - _ambient_zoom) < .01:
		return
	_ambient_centre = centre
	_ambient_zoom = zoom
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var grow := Vector2(AMBIENT_DECIDE, AMBIENT_DECIDE)
	var outer := Rect2(view.position - grow, view.size + grow * 2.0)
	var kept := Rect2(view.position - grow * 1.5, view.size + grow * 3.0)
	for corner: Vector2 in [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]:
		var g := Iso.unproject(inv * corner, GRADE) + shift
		lo = lo.min(g)
		hi = hi.max(g)
	var changed := false
	# Forget cells well outside the view: memory stays bounded and nothing
	# that could be on screen is ever dropped.
	for key: Vector2i in ambient.keys():
		if not kept.has_point(xf * _p((Vector2(key) + Vector2(.5, .5)) * size - shift)):
			changed = changed or not (ambient[key] as Dictionary).is_empty()
			ambient.erase(key)
	for y in range(floori(lo.y / size), floori(hi.y / size) + 1):
		for x in range(floori(lo.x / size), floori(hi.x / size) + 1):
			var key := Vector2i(x, y)
			if ambient.has(key):
				continue
			if not outer.has_point(xf * _p((Vector2(key) + Vector2(.5, .5)) * size - shift)):
				continue
			var decision := _ambient_decide(key, size)
			ambient[key] = decision
			changed = changed or not decision.is_empty()
	if changed and _ambient_layer != null:
		_ambient_layer.queue_redraw()


func _ambient_decide(key: Vector2i, size: float) -> Dictionary:
	var h := absi((key.x * 73856093) ^ (key.y * 19349663) ^ 0x2545F491)
	if h % 100 >= AMBIENT_CHANCE:
		return {}
	var jx := float((h / 100) % 997) / 997.0
	var jy := float((h / 99700) % 991) / 991.0
	var world := (Vector2(key) + Vector2(.22 + .56 * jx, .22 + .56 * jy)) * size
	var local := world - Vector2(origin_x, origin_y)
	var seed := h % 100003
	var kind := _ambient_kind(seed)
	if kind == "" or _inside_house(local, AMBIENT_CLEARANCE) or _near_furniture(local):
		return {}
	var foot := _footprint(kind, local)
	for shape in _occluders:
		if not Geometry2D.intersect_polygons(foot, shape).is_empty():
			return {}
	return {"kind": kind, "world": world, "seed": seed}


## Ambient props currently decided, with local (rebased) positions.
func ambient_props() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var shift := Vector2(origin_x, origin_y)
	for key: Vector2i in ambient:
		var d: Dictionary = ambient[key]
		if not d.is_empty():
			out.append({"kind": d.kind, "pos": (d.world as Vector2) - shift, "seed": d.seed})
	return out


## True when other street furniture already stands close to [param local].
func _near_furniture(local: Vector2) -> bool:
	for pos in lamps:
		if pos.distance_to(local) < 1.0:
			return true
	for pos in trees:
		if pos.distance_to(local) < 1.0:
			return true
	return false


## A seed picks a small square (park, terrace, stalls) or a single piece of
## street furniture.
func _ambient_kind(seed: int) -> String:
	var r := seed % 20
	if r < 5:
		return "park"
	if r < 8:
		return "terrace"
	if r < 10:
		return "stalls"
	return _ambient_single(seed / 20)


## Subclasses map a seed to a single ambient prop kind ("" for none).
func _ambient_single(seed: int) -> String:
	match seed % 10:
		0, 1, 2: return "tree"
		3, 4: return "lamp"
		5, 6: return "bench"
		7, 8: return "planter"
		9: return "cesma"
	return ""


## Tree drawn in the city's parks.
func _park_tree(ci: CanvasItem, g: Vector2, _seed: int) -> void:
	_tree(ci, g)


## Canopy colours for terraces and stalls: [main, stripe].
func _awnings() -> Array:
	return [[Color("c98f5b"), Color("f1dcc0")], [Color("a9573f"), Color("e9cfb1")], [Color("7f8a5c"), Color("e8dcc2")]]


func _draw_ambient_props(ci: CanvasItem) -> void:
	var list := ambient_props()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.pos as Vector2).x + (a.pos as Vector2).y < (b.pos as Vector2).x + (b.pos as Vector2).y)
	for prop in list:
		_draw_ambient(ci, str(prop.kind), prop.pos, int(prop.seed))


func _draw_ambient(ci: CanvasItem, kind: String, pos: Vector2, seed: int) -> void:
	match kind:
		"park": _park(ci, pos, seed)
		"terrace": _terrace(ci, pos, seed)
		"stalls": _stalls(ci, pos, seed)
		_: _draw_ambient_single(ci, kind, pos, seed)


func _draw_ambient_single(ci: CanvasItem, kind: String, pos: Vector2, seed: int) -> void:
	match kind:
		"lamp": _lamp(ci, pos)
		"tree": _tree(ci, pos)
		"bench": _bench_s(ci, pos, seed)
		"planter": _planter(ci, pos, seed)
		"cesma": _cesma(ci, pos)


func _iso_patch(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	_batch_colored(ci, PackedVector2Array([_p(a), _p(Vector2(b.x, a.y)), _p(b), _p(Vector2(a.x, b.y))]), col)


## Small lawn with a stone kerb, trees and a bench: breaks up wide squares.
func _park(ci: CanvasItem, g: Vector2, seed: int) -> void:
	var half := Vector2(.62 + float(seed % 3) * .08, .46 + float(seed / 3 % 3) * .06)
	var a := g - half
	var b := g + half
	_iso_patch(ci, a - Vector2(.06, .06), b + Vector2(.06, .06), Color("8f8378"))
	_iso_patch(ci, a, b, Color("4d5a45"))
	var lawn := Color("5a6a4d")
	for i in 5:
		var u := float((seed / 7 + i * 37) % 100) / 100.0
		var v := float((seed / 11 + i * 53) % 100) / 100.0
		var c := Vector2(lerpf(a.x + .15, b.x - .15, u), lerpf(a.y + .12, b.y - .12, v))
		_disc(ci, _p(c), 9.0 + float(i % 3) * 3.0, Color(lawn.lightened(.06 * float(i % 2)), .7), .5)
	# Path across the lawn.
	ci.draw_line(_p(Vector2(a.x, g.y)), _p(Vector2(b.x, g.y)), Color("a3968a"), 3.0, true)
	var spots: Array[Vector2] = [Vector2(-.32, -.22), Vector2(.3, -.24), Vector2(-.05, .26)]
	var n := 2 + seed % 2
	var items: Array[Vector2] = []
	for i in n:
		items.append(g + spots[(i + seed) % spots.size()] * (half / Vector2(.62, .46)))
	items.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x + p.y < q.x + q.y)
	for i in items.size():
		_park_tree(ci, items[i], seed + i * 13)
	if seed % 2 == 0:
		_bench_s(ci, Vector2(g.x + half.x * .35, b.y + .16), seed)


## Café or tea-house terrace: round tables under canopies, warm light.
func _terrace(ci: CanvasItem, g: Vector2, seed: int) -> void:
	var colours: Array = _awnings()[seed % _awnings().size()]
	_glow(ci, _p(g), 55.0, Color(.95, .66, .36, .17), .32)
	var spots: Array[Vector2] = [Vector2(-.34, -.1), Vector2(.12, -.3), Vector2(.3, .16), Vector2(-.1, .3)]
	var n := 3 + seed % 2
	var tables: Array[Vector2] = []
	for i in n:
		tables.append(g + spots[i])
	tables.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x + p.y < q.x + q.y)
	for t in tables:
		_contact(ci, t, 8.0, .2)
		for k in 3:
			var ang := float(k) * TAU / 3.0 + float(seed % 5)
			var chair := _p(t + Vector2(cos(ang), sin(ang)) * .13)
			_batch_rect(ci, Rect2(chair + Vector2(-1.6, -4.0), Vector2(3.2, 4.0)), Color("5b4a44"))
		var top := _p(t, GRADE + .17)
		ci.draw_line(_p(t), top, Color("4a403e"), 1.4, true)
		_disc(ci, top, 4.2, Color("d9c8b2"), .42)
		var tip := _p(t, GRADE + .46)
		ci.draw_line(top, tip, Color("4a403e"), 1.2, true)
		var rim := _p(t, GRADE + .34)
		var canopy := PackedVector2Array([tip, rim + Vector2(13, 3), rim + Vector2(0, 6), rim + Vector2(-13, 3)])
		_batch_colored(ci, canopy, colours[0])
		_batch_colored(ci, PackedVector2Array([tip, rim + Vector2(0, 6), rim + Vector2(-13, 3)]), (colours[0] as Color).darkened(.18))
		ci.draw_line(rim + Vector2(-13, 3), rim + Vector2(13, 3), colours[1], 1.0, true)


## A short row of market stalls with striped canopies.
func _stalls(ci: CanvasItem, g: Vector2, seed: int) -> void:
	var along := Vector2(1, 0) if seed % 2 == 0 else Vector2(0, 1)
	var colours: Array = _awnings()[(seed / 2) % _awnings().size()]
	var goods := [Color("d9a441"), Color("b5523f"), Color("7f9a4f"), Color("e3c27e")]
	var n := 2 + seed % 2
	for i in n:
		var c := g + along * (float(i) - float(n - 1) * .5) * .42
		_contact(ci, c, 12.0, .22)
		var a := c - Vector2(.16, .12)
		var b := c + Vector2(.16, .12)
		var h := GRADE + .26
		var wood := Color("7a5a45")
		_batch_colored(ci, PackedVector2Array([_p(Vector2(a.x, b.y)), _p(b), _p(b, h), _p(Vector2(a.x, b.y), h)]), wood)
		_batch_colored(ci, PackedVector2Array([_p(b), _p(Vector2(b.x, a.y)), _p(Vector2(b.x, a.y), h), _p(b, h)]), wood.darkened(.22))
		for k in 3:
			var q := _p(Vector2(lerpf(a.x, b.x, .25 + .25 * float(k)), b.y - .05), h + .03)
			_disc(ci, q, 2.3, goods[(seed + i + k) % goods.size()])
		var roof := GRADE + .5
		var top := PackedVector2Array([_p(a - Vector2(.05, .05), roof), _p(Vector2(b.x + .05, a.y - .05), roof), _p(b + Vector2(.08, .08), roof - .1), _p(Vector2(a.x - .05, b.y + .08), roof - .1)])
		_batch_colored(ci, top, colours[0])
		for k in 3:
			var t0 := float(k) / 3.0 + .08
			ci.draw_line(top[0].lerp(top[3], t0), top[1].lerp(top[2], t0), colours[1], 2.0, true)
		ci.draw_line(_p(Vector2(a.x, b.y), h), top[3], wood.darkened(.3), 1.0, true)
		ci.draw_line(_p(b, h), top[2], wood.darkened(.3), 1.0, true)


# ---------------------------------------------------------------------------
# Discs and light pools for street decor. draw_circle builds a 64-segment
# polygon plus an anti-aliasing feather on every call (about 190 triangles);
# the street draws hundreds of small discs, so they are textured quads
# instead: two triangles, one shared texture, and the mipmapped edge does the
# anti-aliasing (the layers sample with TEXTURE_FILTER_LINEAR_WITH_MIPMAPS).
const DISC_SIZE := 64
static var _disc_texture: ImageTexture
static var _glow_texture: ImageTexture


static func _radial_texture(glow: bool) -> ImageTexture:
	var img := Image.create(DISC_SIZE, DISC_SIZE, false, Image.FORMAT_RGBA8)
	var c := DISC_SIZE * 0.5
	var r := c - 1.0
	for y in DISC_SIZE:
		for x in DISC_SIZE:
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length()
			var a := clampf(1.0 - d / r, 0.0, 1.0) if glow else clampf(r - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Filled disc of [param radius] px at [param centre]; [param squash] < 1
## flattens it into a ground-plane ellipse.
func _disc(ci: CanvasItem, centre: Vector2, radius: float, col: Color, squash: float = 1.0) -> void:
	if _disc_texture == null:
		_disc_texture = _radial_texture(false)
	var half := Vector2(radius, radius * squash) * (DISC_SIZE * 0.5 / (DISC_SIZE * 0.5 - 1.0))
	ci.draw_texture_rect(_disc_texture, Rect2(centre - half, half * 2.0), false, col)


## Pool of light fading linearly from [param col] at the centre to nothing at
## [param radius] (replaces stacks of faint concentric circles).
func _glow(ci: CanvasItem, centre: Vector2, radius: float, col: Color, squash: float = 1.0) -> void:
	if _glow_texture == null:
		_glow_texture = _radial_texture(true)
	var half := Vector2(radius, radius * squash) * (DISC_SIZE * 0.5 / (DISC_SIZE * 0.5 - 1.0))
	ci.draw_texture_rect(_glow_texture, Rect2(centre - half, half * 2.0), false, col)


## Soft elliptical contact shadow under a prop.
func _contact(ci: CanvasItem, pos: Vector2, radius: float, alpha: float = .22) -> void:
	_disc(ci, _p(pos) + Vector2(2, .32), radius, Color(.07, .07, .10, alpha), .32)


## Wooden bench along the street axis, with a cast iron frame.
func _bench_s(ci: CanvasItem, g: Vector2, seed: int) -> void:
	var along := Vector2(1, 0) if seed % 2 == 0 else Vector2(0, 1)
	var a := g - along * .3
	var b := g + along * .3
	_contact(ci, g, 13.0, .2)
	var seat := GRADE + .16
	var wood := Color("8a6448")
	for p in [a, b]:
		ci.draw_line(_p(p), _p(p, seat), Color("3e3a3d"), 1.6, true)
	_batch_colored(ci, PackedVector2Array([_p(a, seat), _p(b, seat), _p(b + Vector2(.08, .08), seat), _p(a + Vector2(.08, .08), seat)]), wood)
	ci.draw_line(_p(a - Vector2(.02, .02), seat + .14), _p(b - Vector2(.02, .02), seat + .14), wood.darkened(.15), 2.2, true)
	ci.draw_line(_p(a, seat), _p(a - Vector2(.02, .02), seat + .14), Color("3e3a3d"), 1.2, true)
	ci.draw_line(_p(b, seat), _p(b - Vector2(.02, .02), seat + .14), Color("3e3a3d"), 1.2, true)


## Stone planter with geraniums.
func _planter(ci: CanvasItem, g: Vector2, seed: int) -> void:
	_contact(ci, g, 11.0, .2)
	var base := _p(g)
	var top := _p(g, GRADE + .2)
	var stone := Color("a8968a")
	_batch_colored(ci, PackedVector2Array([base + Vector2(-8, 0), base + Vector2(8, 0), top + Vector2(9, 0), top + Vector2(-9, 0)]), stone.darkened(.12))
	_disc(ci, top, 9.5, stone, .42)
	var leaf := Color("4c5d47")
	var bloom: Color = [Color("c4504a"), Color("d77a5a"), Color("e3a3a8")][seed % 3]
	for i in 7:
		var ang := float(i) * 2.39 + float(seed % 5)
		var p := top + Vector2(cos(ang) * 6.0, -3.0 + sin(ang) * 2.2)
		_disc(ci, p, 3.6, leaf.lerp(Color("617353"), float(i % 3) / 3.0))
	for i in 5:
		var ang := float(i) * 1.9 + float(seed % 7)
		_disc(ci, top + Vector2(cos(ang) * 5.0, -5.0 + sin(ang) * 1.8), 1.7, bloom)


## Small stone drinking fountain (cesma) with a copper spout.
func _cesma(ci: CanvasItem, g: Vector2) -> void:
	_contact(ci, g, 12.0, .22)
	var stone := Color("b9a999")
	var base := _p(g)
	var top := _p(g, GRADE + .62)
	_batch_colored(ci, PackedVector2Array([base + Vector2(-6, 0), base + Vector2(6, 0), top + Vector2(5, 0), top + Vector2(-5, 0)]), stone.darkened(.08))
	_batch_colored(ci, PackedVector2Array([top + Vector2(-6.5, 0), top + Vector2(6.5, 0), top + Vector2(0, -5.5)]), stone.darkened(.22))
	ci.draw_line(base + Vector2(-6, -2), base + Vector2(6, -2), stone.darkened(.3), 1.0, true)
	var spout := _p(g, GRADE + .3)
	ci.draw_line(spout, spout + Vector2(5, 1), Color("9b6a45"), 1.6, true)
	ci.draw_line(spout + Vector2(5, 1.5), spout + Vector2(5, 8), Color(.78, .86, .95, .55), 1.0, true)
	_disc(ci, base + Vector2(5, 1), 6.0, stone.darkened(.18), .4)
	_disc(ci, base + Vector2(5, 1), 4.2, Color("5d6b80"), .4)
