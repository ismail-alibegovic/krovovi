extends Node2D
## Decor only. No input or references to the route, player or random generator.
## Sarajevo ground: a full-bleed dusk ground plane (drawn behind the
## backdrop so the skyline dissolves into it) plus one connected, paved mahala
## block around the existing roofs. It changes no gameplay data.
##
## Two canvas layers share the world transform:
##   this node (absolute z -20) paints the unbounded ground plane + lattice;
##   Details (absolute z 0) paints paving, tiles, plinths, lamps and trees
##   above the backdrop and below every rooftop.

const GRADE := -2.58
const STEP := 0.42
const INSET := 0.032
const EARTH := Color("504a48")
const GROUND_DARK := Color("2a2d3a")
const SETT := Color("7a6d60")
const MORTAR := Color("4b443f")
const CURB := Color("978472")
const PLANE_PAD := 48.0
const BASE_GRID := 2.4
const PLANE_Z := -20
# World phase of the far-plane lattice. It equals the approved Classic layout
# (lines through the Classic plane corner), and stays fixed while Endless
# streams roofs, so the lattice no longer slides when the hull changes.
const GRID_PHASE := Vector2(2.2, 0.5)
const BLEND_SHADER := preload("res://scripts/gameplay/ground_blend.gdshader")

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
var tiles: Dictionary = {}
## Worn edge stones in the rim band: key -> strength (1 at the paving edge,
## 0 at FRINGE units out). Feathers the paving into the ground plane.
var fringe: Dictionary = {}
const FRINGE := 0.8
var trees: Array[Vector2] = []
var lamps: Array[Vector2] = []
var limits: Rect2
## Accumulated Endless rebase shift (kept as two doubles). Tile keys, cobble
## colours and the lattice are computed in this un-rebased frame so a rebase
## never re-quantizes or recolours the paving. Classic always uses zero.
var origin_x := 0.0
var origin_y := 0.0
var _base_rect := Rect2()
var _hull_rim := PackedVector2Array()
var _hull_paved := PackedVector2Array()
## Endless only: pave the union of hulls over each [member window] consecutive
## roofs instead of one hull over all of them, so a roof entering or leaving
## the stream only changes the paving next to that roof. 0 = one hull
## (Classic, the approved layout).
var window := 0
var _rims: Array[PackedVector2Array] = []
var _paveds: Array[PackedVector2Array] = []
var _paved_boxes: Array[Rect2] = []
var _details: DetailsLayer


func configure(roofs: Array[RooftopGeometry], p_origin_x: float = 0.0, p_origin_y: float = 0.0) -> void:
	origin_x = p_origin_x
	origin_y = p_origin_y
	z_as_relative = false
	z_index = PLANE_Z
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
	# next corner on the same street; the paved block below joins every piece.
	for data in houses:
		var r: Rect2 = data.rect
		_raster(Rect2(r.position.x-.32, r.end.y+.06, r.size.x+.72, .54), walkways)
		_raster(Rect2(r.end.x+.06, r.position.y-.28, .53, r.size.y+.67), walkways)
	for h in range(1,houses.size()):
		# Props alternate by route step, not by list position, so a retiring
		# Endless roof never toggles lamps or trees on the visible block.
		var i := int(houses[h].step)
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
	_build_ground()
	if _details == null:
		_details = DetailsLayer.new()
		_details.name = "Details"
		_details.ground = self
		add_child(_details)
	_redraw_layers()


func _redraw_layers() -> void:
	queue_redraw()
	if _details != null:
		_details.queue_redraw()


func _hull(grow: float, from: int = 0, count: int = -1) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var last := houses.size() if count < 0 else mini(houses.size(), from+count)
	for i in range(from, last):
		var data: Dictionary = houses[i]
		var box: Rect2 = (data.rect as Rect2).grow(grow)
		pts.append(box.position)
		pts.append(Vector2(box.end.x,box.position.y))
		pts.append(box.end)
		pts.append(Vector2(box.position.x,box.end.y))
	var out := Geometry2D.convex_hull(pts)
	if out.size() > 1:
		out.resize(out.size()-1)
	return out


func _build_ground() -> void:
	# The ground plane is huge and world-anchored, so Classic and nearby Endless
	# Sarajevo camera framings have ground behind and below the mahala. The backdrop's
	# sky fade decides where the horizon sits on screen.
	_base_rect = limits.grow(PLANE_PAD)
	_hull_rim = _hull(1.75)
	_hull_paved = _hull(1.05)
	_rims.clear()
	_paveds.clear()
	_paved_boxes.clear()
	tiles.clear()
	if window <= 0 or houses.size() <= window:
		if _hull_paved.size() < 3:
			return
		_rims.append(_hull_rim)
		_paveds.append(_hull_paved)
	else:
		for k in houses.size()-window+1:
			var paved := _hull(1.05, k, window)
			if paved.size() < 3:
				continue
			_rims.append(_hull(1.75, k, window))
			_paveds.append(paved)
	var min_p := Vector2(INF,INF)
	var max_p := Vector2(-INF,-INF)
	for hull in _paveds:
		var box := Rect2(hull[0], Vector2.ZERO)
		for p in hull:
			box = box.expand(p)
			min_p = Vector2(minf(min_p.x,p.x),minf(min_p.y,p.y))
			max_p = Vector2(maxf(max_p.x,p.x),maxf(max_p.y,p.y))
		_paved_boxes.append(box)
	for y in range(floori((min_p.y+origin_y)/STEP),ceili((max_p.y+origin_y)/STEP)):
		for x in range(floori((min_p.x+origin_x)/STEP),ceili((max_p.x+origin_x)/STEP)):
			var key := Vector2i(x,y)
			var pos := _cell(key)+Vector2(.5,.5)*STEP
			if _inside_house(pos,.02):
				continue
			if not _in_paving(pos):
				continue
			tiles[key] = 2 if walkways.has(key) else (1 if streets.has(key) else 0)
	_build_fringe(min_p, max_p)


func _build_fringe(min_p: Vector2, max_p: Vector2) -> void:
	fringe.clear()
	var pad := FRINGE+STEP
	for y in range(floori((min_p.y-pad+origin_y)/STEP),ceili((max_p.y+pad+origin_y)/STEP)):
		for x in range(floori((min_p.x-pad+origin_x)/STEP),ceili((max_p.x+pad+origin_x)/STEP)):
			var key := Vector2i(x,y)
			if tiles.has(key):
				continue
			var pos := _cell(key)+Vector2(.5,.5)*STEP
			if _inside_house(pos,.02):
				continue
			var d := _paving_distance(pos)
			if d >= FRINGE:
				continue
			var strength := 1.0-d/FRINGE
			var roll := float(posmod(key.x*92821+key.y*68917+key.x*key.y*31,101))/100.0
			if roll < strength*.85:
				fringe[key] = strength


func _paving_distance(pos: Vector2) -> float:
	var best := INF
	for i in _paveds.size():
		if not _paved_boxes[i].grow(FRINGE).has_point(pos):
			continue
		var hull := _paveds[i]
		for k in hull.size():
			var q := Geometry2D.get_closest_point_to_segment(pos,hull[k],hull[(k+1)%hull.size()])
			best = minf(best,pos.distance_to(q))
	return best


## Sparse, darker, smaller stones that thin out with distance from the paving.
func _draw_fringe(ci: CanvasItem, stone: Color) -> void:
	for key: Vector2i in fringe:
		var strength: float = fringe[key]
		var p := _cell(key)
		var inset := lerpf(.11,.045,strength)
		var hue := float(posmod(key.x*53+key.y*29,17))/16.0
		var c := stone.darkened(.18+.12*(1.0-strength)).lerp(EARTH,hue*.3)
		_tile(ci,Rect2(p+Vector2(inset,inset),Vector2(STEP-inset*2,STEP-inset*2)),Color(c,.35+.6*strength))


func _in_paving(pos: Vector2) -> bool:
	for i in _paveds.size():
		if _paved_boxes[i].has_point(pos) and Geometry2D.is_point_in_polygon(pos,_paveds[i]):
			return true
	return false


## Rim band, its outline and the mortar bed under the paving, for one hull
## (Classic) or the union of window hulls (Endless).
func _draw_paved_bed(ci: CanvasItem, rim: Color, mortar: Color, outline: Color) -> void:
	for hull in _rims:
		ci.draw_colored_polygon(_hull_points(hull),rim)
	for hull in _rims:
		var rim_line := _hull_points(hull)
		if rim_line.size() >= 3:
			rim_line.append(rim_line[0])
			ci.draw_polyline(rim_line,outline,1.6,true)
	for hull in _paveds:
		ci.draw_colored_polygon(_hull_points(hull),mortar)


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
# Far plane (behind the backdrop)
# ---------------------------------------------------------------------------
func _draw() -> void:
	if _base_rect.size.x <= 0.0 or _base_rect.size.y <= 0.0:
		return
	# Opaque warm-slate ground, slightly lighter toward the far edge and deeper
	# toward the viewer. The lattice is only a broad flagstone hint.
	var far := EARTH.lerp(GROUND_DARK,.46)
	var near := EARTH.lerp(GROUND_DARK,.80)
	var mid := far.lerp(near,.5)
	var r := _base_rect
	var a := _p(r.position)
	var b := _p(Vector2(r.end.x,r.position.y))
	var c := _p(r.end)
	var d := _p(Vector2(r.position.x,r.end.y))
	draw_polygon(PackedVector2Array([a,b,c,d]),PackedColorArray([far,mid,near,mid]))
	var joint := Color(GROUND_DARK,.30)
	var shine := Color(CURB,.055)
	var u := r.position.x+_grid_offset(r.position.x,origin_x,GRID_PHASE.x)
	while u <= r.end.x+.001:
		var off := _p(Vector2(u,r.position.y))
		var off2 := _p(Vector2(u+.045,r.position.y))-off
		draw_line(_p(Vector2(u,r.position.y))+off2,_p(Vector2(u,r.end.y))+off2,shine,1.0,true)
		draw_line(_p(Vector2(u,r.position.y)),_p(Vector2(u,r.end.y)),joint,1.1,true)
		u += BASE_GRID
	var v := r.position.y+_grid_offset(r.position.y,origin_y,GRID_PHASE.y)
	while v <= r.end.y+.001:
		var off := _p(Vector2(r.position.x,v))
		var off2 := _p(Vector2(r.position.x,v+.045))-off
		draw_line(_p(Vector2(r.position.x,v))+off2,_p(Vector2(r.end.x,v))+off2,shine,1.0,true)
		draw_line(_p(Vector2(r.position.x,v)),_p(Vector2(r.end.x,v)),joint,1.1,true)
		v += BASE_GRID


## Distance from [param start] to the first lattice line at or after it.
func _grid_offset(start: float, offset: float, phase: float) -> float:
	var k := fposmod(phase-offset-start, BASE_GRID)
	return 0.0 if k > BASE_GRID-.0005 or k < .0005 else k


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


func _hull_points(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(_p(p))
	return out


func _paving(ci: CanvasItem) -> void:
	var rim := EARTH.lerp(GROUND_DARK,.28).lightened(.035)
	_draw_paved_bed(ci,rim,MORTAR,Color(GROUND_DARK,.30))
	_draw_fringe(ci,SETT.darkened(.17))
	for key: Vector2i in tiles:
		var kind: int = tiles[key]
		var p := _cell(key)
		var hue := float(posmod(key.x*71+key.y*97+key.x*key.y*17,23))/22.0
		var stone: Color
		if kind == 2:
			stone = SETT.lerp(CURB,hue*.38)
		elif kind == 1:
			stone = SETT.darkened(.06).lerp(CURB,hue*.22)
		else:
			stone = SETT.darkened(.17).lerp(CURB,hue*.12)
		_tile(ci,Rect2(p+Vector2(INSET,INSET),Vector2(STEP-INSET*2,STEP-INSET*2)),stone)
		if kind == 2:
			var right := key+Vector2i.RIGHT
			var down := key+Vector2i.DOWN
			if tiles.has(right) and int(tiles[right]) != 2:
				ci.draw_line(_p(p+Vector2(STEP,0)),_p(p+Vector2(STEP,STEP)),Color(CURB,.62),1.2,true)
			if tiles.has(down) and int(tiles[down]) != 2:
				ci.draw_line(_p(p+Vector2(0,STEP)),_p(p+Vector2(STEP,STEP)),Color(CURB,.62),1.2,true)


func _foundation(ci: CanvasItem, data: Dictionary) -> void:
	var r: Rect2 = data.rect
	# Slight eastward evening shadow attaches to actual footprint, not a screen rectangle.
	for layer in [2,1,0]:
		var pad := float(layer)*.105
		var shadow := Rect2(r.position+Vector2(.05,.065),r.size+Vector2(.36+pad,.30+pad))
		_tile(ci,shadow,Color(.065,.061,.072,.18))
	var depth := minf(float(data.depth),-GRADE)
	var bottom := GRADE
	var top := maxf(bottom, float(data.z)-depth*.72)
	var l := Vector2(r.position.x,r.end.y)
	var b := r.end
	var e := Vector2(r.end.x,r.position.y)
	var c: Color = Color("897462").lerp(data.wall,.27)
	_plinth(ci,l,b,top,bottom,c)
	_plinth(ci,b,e,top,bottom,c.darkened(.19))


func _plinth(ci: CanvasItem, a: Vector2,b: Vector2,top: float,bottom: float,c: Color) -> void:
	ci.draw_polygon(PackedVector2Array([_p(a,top),_p(b,top),_p(b,bottom),_p(a,bottom)]),
		PackedColorArray([Color(c,.52),Color(c,.52),c.darkened(.37),c.darkened(.37)]))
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
