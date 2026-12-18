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
		var mat := ShaderMaterial.new()
		mat.shader = BLEND_SHADER
		material = mat

	func _draw() -> void:
		if ground != null:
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
var _floor_material: ShaderMaterial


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
	if _details != null and _details.material is ShaderMaterial:
		var m := _details.material as ShaderMaterial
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
		_apply_horizon()
	_redraw_layers()


func _redraw_layers() -> void:
	queue_redraw()
	if _details != null:
		_details.queue_redraw()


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


func _tile(ci: CanvasItem, rect: Rect2, col: Color) -> void:
	var a := rect.position
	var b := rect.end
	ci.draw_colored_polygon(PackedVector2Array([_p(a),_p(Vector2(b.x,a.y)),_p(b),_p(Vector2(a.x,b.y))]), col)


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
	ci.draw_polygon(PackedVector2Array([_p(a,top),_p(b,top),_p(b,bottom),_p(a,bottom)]),
		PackedColorArray([c.darkened(.08),c.darkened(.08),c.darkened(.34),c.darkened(.34)]))
	for row in [0.08,.21]:
		var z := minf(bottom+row,top)
		ci.draw_line(_p(a,z),_p(b,z),Color(c.darkened(.31),.63),1.15,true)


func _lamp(ci: CanvasItem, g: Vector2) -> void:
	var pos := _p(g)
	ci.draw_set_transform(pos,0,Vector2(1,.31))
	for i in range(4,0,-1):
		ci.draw_circle(Vector2.ZERO,i*5.6,Color(.91,.57,.27,.030),true,-1,true)
	ci.draw_set_transform(Vector2.ZERO)
	var tip := _p(g,GRADE+.63)
	ci.draw_line(pos,tip,Color("514745"),2,true)
	ci.draw_rect(Rect2(tip-Vector2(2.1,0.8),Vector2(4.2,4.7)),Color("bc9062"))
	ci.draw_colored_polygon(PackedVector2Array([tip+Vector2(-3.6,-.4),tip+Vector2(3.6,-.4),tip+Vector2(0,-3.2)]),Color("4f4744"))


func _tree(ci: CanvasItem, g: Vector2) -> void:
	var pos := _p(g)
	ci.draw_set_transform(pos,0,Vector2(1,.3))
	ci.draw_circle(Vector2(4,2),16,Color(.10,.10,.14,.22),true,-1,true)
	ci.draw_set_transform(Vector2.ZERO)
	var tip := _p(g,GRADE+.52)
	ci.draw_line(pos,tip,Color("615049"),2.8,true)
	for i in 8:
		var a := float(i)*2.40
		var p := tip+Vector2(cos(a),sin(a)*.72)*sqrt(float(i))*3.3
		ci.draw_circle(p,8.3-float(i%3),Color("48564a").lerp(Color("66705a"),float((i*7)%11)/16.0),true,-1,true)
