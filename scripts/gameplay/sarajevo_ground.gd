extends Node2D
## Decor only. No input or references to the camera, route, player or random generator.
## Keep the production configure signature, so this replaces only the existing ground.
const GRADE := -2.58
const STEP := 0.32
const EARTH := Color("504a48")
const GROUND_DARK := Color("2a2d3a")
const SETT := Color("7a6d60")
const MORTAR := Color("4f4b4b")
const CURB := Color("978472")
var houses: Array[Dictionary] = []
var streets: Dictionary = {}
var walkways: Dictionary = {}
var trees: Array[Vector2] = []
var lamps: Array[Vector2] = []
var limits: Rect2


func configure(roofs: Array[RooftopGeometry]) -> void:
	houses.clear()
	streets.clear()
	walkways.clear()
	trees.clear()
	lamps.clear()
	if roofs.is_empty():
		queue_redraw()
		return
	for r in roofs:
		var size := Vector2(r.def.width,r.def.depth)
		var box := Rect2(r.center-size*.5,size)
		if houses.is_empty():
			limits = box
		else:
			limits = limits.merge(box)
		houses.append({"rect":box,"wall":r.def.wall_color,"depth":r.def.facade_depth,"z":r.elevation})
	# Connect each cross-alley to its two eaves. The eave strips connect to the
	# next corner on the same street; no grey apron is painted per building.
	for data in houses:
		var r: Rect2 = data.rect
		_raster(Rect2(r.position.x-.32, r.end.y+.06, r.size.x+.72, .54), walkways)
		_raster(Rect2(r.end.x+.06, r.position.y-.28, .53, r.size.y+.67), walkways)
	for i in range(1,houses.size()):
		var a: Rect2 = houses[i-1].rect
		var b: Rect2 = houses[i].rect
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
	queue_redraw()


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


func _raster(rect: Rect2, cells: Dictionary) -> void:
	for y in range(floori(rect.position.y/STEP), ceili(rect.end.y/STEP)):
		for x in range(floori(rect.position.x/STEP), ceili(rect.end.x/STEP)):
			var key := Vector2i(x,y)
			var pos := (Vector2(key)+Vector2(.5,.5))*STEP
			if rect.has_point(pos) and not _inside_house(pos,-.08):
				cells[key] = true


func _p(p: Vector2, z: float = GRADE) -> Vector2:
	return Iso.project(p,z)


func _tile(rect: Rect2, col: Color) -> void:
	var a := rect.position
	var b := rect.end
	draw_colored_polygon(PackedVector2Array([_p(a),_p(Vector2(b.x,a.y)),_p(b),_p(Vector2(a.x,b.y))]), col)


func _draw() -> void:
	if houses.is_empty():
		return
	_terrain()
	for key: Vector2i in streets:
		_sett(key, false)
	for key: Vector2i in walkways:
		_sett(key, true)
	for data in houses:
		_foundation(data)
	for pos in lamps:
		_lamp(pos)
	for pos in trees:
		_tree(pos)


func _terrain() -> void:
	# A single continuous apron for the block: weighted edges let it recede, but
	# leave solid ground under and between the buildings, with no per-plot seams.
	var footprint := PackedVector2Array()
	for data in houses:
		var box: Rect2 = data.rect
		box = box.grow(.92)
		for uv in [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]:
			footprint.append(_p(uv))
	var outline := Geometry2D.convex_hull(footprint)
	if outline.size() < 4:
		return
	outline.resize(outline.size()-1)
	var middle := Vector2.ZERO
	for pt in outline:
		middle += pt / float(outline.size())
	var interior := Color(EARTH.lerp(GROUND_DARK,.43), .84)
	var clear := Color(GROUND_DARK,0)
	draw_colored_polygon(outline,interior)
	for i in outline.size():
		var j := (i+1)%outline.size()
		var a := outline[i]
		var b := outline[j]
		if a.distance_squared_to(b) < 0.001:
			continue
		var oa := middle + (a-middle)*1.25
		var ob := middle + (b-middle)*1.25
		draw_polygon(PackedVector2Array([a,b,ob,oa]),PackedColorArray([interior,interior,clear,clear]))
	# Small paved forecourts at door thresholds. Darker and less contrast than roofs.
	for data in houses:
		var r: Rect2 = data.rect
		_tile(Rect2(r.position.x+.16,r.end.y-.21,r.size.x*.69,.35),EARTH.lightened(.10))
		_tile(Rect2(r.end.x-.05,r.position.y+.23,.30,r.size.y*.64),EARTH.lightened(.032))


func _sett(key: Vector2i, sidewalk: bool) -> void:
	var p := Vector2(key)*STEP
	var hue := float(posmod(key.x*71+key.y*97+key.x*key.y*17,23))/22.0
	var stone := SETT.lerp(CURB,hue*.40) if sidewalk else SETT.darkened(.08).lerp(CURB,hue*.24)
	_tile(Rect2(p,Vector2(STEP,STEP)),MORTAR)
	var inset := .018 if sidewalk else .023
	_tile(Rect2(p+Vector2(inset,inset),Vector2(STEP-inset*1.7,STEP-inset*1.7)),stone)
	if sidewalk:
		var near_u := not walkways.has(key+Vector2i.RIGHT) and streets.has(key+Vector2i.RIGHT)
		var near_v := not walkways.has(key+Vector2i.DOWN) and streets.has(key+Vector2i.DOWN)
		if near_u:
			draw_line(_p(p+Vector2(STEP,0)),_p(p+Vector2(STEP,STEP)),Color(CURB,.72),1.2,true)
		if near_v:
			draw_line(_p(p+Vector2(0,STEP)),_p(p+Vector2(STEP,STEP)),Color(CURB,.67),1.2,true)


func _foundation(data: Dictionary) -> void:
	var r: Rect2 = data.rect
	# Slight eastward evening shadow attaches to actual footprint, not a screen rectangle.
	for layer in [2,1,0]:
		var pad := float(layer)*.105
		var shadow := Rect2(r.position+Vector2(.05,.065),r.size+Vector2(.36+pad,.30+pad))
		_tile(shadow,Color(.065,.061,.072,.18))
	var depth := minf(float(data.depth),-GRADE)
	var bottom := GRADE
	var top := maxf(bottom, float(data.z)-depth*.72)
	var l := Vector2(r.position.x,r.end.y)
	var b := r.end
	var e := Vector2(r.end.x,r.position.y)
	var c: Color = Color("897462").lerp(data.wall,.27)
	_plinth(l,b,top,bottom,c)
	_plinth(b,e,top,bottom,c.darkened(.19))


func _plinth(a: Vector2,b: Vector2,top: float,bottom: float,c: Color) -> void:
	draw_polygon(PackedVector2Array([_p(a,top),_p(b,top),_p(b,bottom),_p(a,bottom)]),
		PackedColorArray([Color(c,.52),Color(c,.52),c.darkened(.37),c.darkened(.37)]))
	for row in [0.08,.21]:
		var z := minf(bottom+row,top)
		draw_line(_p(a,z),_p(b,z),Color(c.darkened(.31),.63),1.15,true)


func _lamp(g: Vector2) -> void:
	var pos := _p(g)
	draw_set_transform(pos,0,Vector2(1,.31))
	for i in range(4,0,-1):
		draw_circle(Vector2.ZERO,i*5.6,Color(.91,.57,.27,.030),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	var tip := _p(g,GRADE+.63)
	draw_line(pos,tip,Color("514745"),2,true)
	draw_rect(Rect2(tip-Vector2(2.1,0.8),Vector2(4.2,4.7)),Color("bc9062"))
	draw_colored_polygon(PackedVector2Array([tip+Vector2(-3.6,-.4),tip+Vector2(3.6,-.4),tip+Vector2(0,-3.2)]),Color("4f4744"))


func _tree(g: Vector2) -> void:
	var pos := _p(g)
	draw_set_transform(pos,0,Vector2(1,.3))
	draw_circle(Vector2(4,2),16,Color(.10,.10,.14,.22),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	var tip := _p(g,GRADE+.52)
	draw_line(pos,tip,Color("615049"),2.8,true)
	for i in 8:
		var a := float(i)*2.40
		var p := tip+Vector2(cos(a),sin(a)*.72)*sqrt(float(i))*3.3
		draw_circle(p,8.3-float(i%3),Color("48564a").lerp(Color("66705a"),float((i*7)%11)/16.0),true,-1,true)
