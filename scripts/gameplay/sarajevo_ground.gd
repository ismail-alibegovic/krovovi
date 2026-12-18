extends Node2D
## Finishing detail for Classic Sarajevo only. The ground is projected by the
## same Iso transform as the approved roofs. This is not a renderer or route.
const GRADE := -2.62
const PAVING := Color("67615b")
const JOINT := Color("544e4b")
const CURB := Color("84766a")
const CORE := Color("3b393e")
var houses: Array[Dictionary] = []
var passages: Array[Rect2] = []
var junctions: Array[Rect2] = []


func configure(roofs: Array[RooftopGeometry]) -> void:
	if roofs.is_empty():
		return
	for r in roofs:
		var size := Vector2(r.def.width,r.def.depth)
		var foot := Rect2(r.center-size*.5,size)
		houses.append({"foot":foot, "depth":r.def.facade_depth, "height":r.elevation, "stone":r.def.wall_color})
	for i in range(1, houses.size()):
		var a: Rect2 = houses[i-1].foot
		var b: Rect2 = houses[i].foot
		var shift := b.get_center()-a.get_center()
		var cross := absf(shift.x) > absf(shift.y)
		if cross and absf(shift.y) < .1:
			var right := b if shift.x>0 else a
			var left := a if shift.x>0 else b
			var gap := right.position.x-left.end.x
			if gap > .28 and gap < 4.25:
				var start := maxf(left.position.y,right.position.y)-.23
				var end := maxf(left.end.y,right.end.y)
				var width := minf(gap-.12,1.25)
				var x := left.end.x+(gap-width)*.5
				passages.append(Rect2(x,start,width,end-start+.92))
				junctions.append(Rect2(left.position.x,end+.23,right.end.x-left.position.x,.69))
		elif not cross and absf(shift.x) < .1:
			var front := b if shift.y>0 else a
			var back := a if shift.y>0 else b
			var gap := front.position.y-back.end.y
			if gap > .28 and gap < 4.25:
				var start := maxf(front.position.x,back.position.x)-.23
				var end := maxf(front.end.x,back.end.x)
				var width := minf(gap-.12,1.25)
				var y := back.end.y+(gap-width)*.5
				passages.append(Rect2(start,y,end-start+.92,width))
				junctions.append(Rect2(end+.23,back.position.y,.69,front.end.y-back.position.y))
	queue_redraw()


func _p(p: Vector2, z: float = GRADE) -> Vector2:
	return Iso.project(p,z)


func _corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([_p(r.position),_p(Vector2(r.end.x,r.position.y)),_p(r.end),_p(Vector2(r.position.x,r.end.y))])


func _tile(r: Rect2, c: Color) -> void:
	draw_colored_polygon(_corners(r),c)


func _draw() -> void:
	if houses.is_empty():
		return
	# Soft terrain apron, connecting the same contiguous plots to the hillside.
	# Alpha belongs to the outer margin only; the passages have no floating sides.
	for d in houses:
		var f: Rect2 = d.foot
		_plot(f.grow(.55),1.45)
	for r in passages:
		_plot(r.grow(.48),.63)
	for r in junctions:
		_plot(r.grow(.33),.49)
	for d in houses:
		var f: Rect2 = d.foot
		_paving(Rect2(Vector2(f.position.x,f.end.y-.12),Vector2(f.size.x+.28,.47)),false)
		_paving(Rect2(Vector2(f.end.x-.12,f.position.y),Vector2(.46,f.size.y+.25)),false)
	for r in junctions:
		_paving(r,false)
	for r in passages:
		_paving(r,true)
	for d in houses:
		_at_foot(d)


func _plot(r: Rect2, feather: float) -> void:
	# Broad feather wraps all four sides, so no outlines terminate over empty sky.
	var inner := _corners(r)
	var out := _corners(r.grow(feather))
	draw_colored_polygon(inner,CORE)
	var clear := Color(CORE,0)
	for i in 4:
		var j := (i+1)%4
		draw_polygon(PackedVector2Array([inner[i],inner[j],out[j],out[i]]),
			PackedColorArray([CORE,CORE,clear,clear]))


func _paving(r: Rect2, primary: bool) -> void:
	_tile(r,JOINT)
	var step := Vector2(.39,.47)
	for row in ceili(r.size.y/step.y):
		var y := r.position.y+row*step.y
		for col in range(-1,ceili(r.size.x/step.x)):
			var x := r.position.x+col*step.x+(step.x*.5 if row%2 else 0.0)
			var left := maxf(x,r.position.x)
			var right := minf(x+step.x,r.end.x)
			var h := minf(step.y,r.end.y-y)
			if right-left < .06 or h < .06:
				continue
			var tint := float(posmod(row*41+col*23+row*col*9,19))/18.0
			var colr := PAVING.darkened(.05).lerp(CURB,tint*.34)
			if not primary:
				colr = colr.darkened(.14)
			_tile(Rect2(left+.015,y+.023,right-left-.032,h-.038),colr)
	if primary:
		var c := _corners(r)
		for i in [1,3] if r.size.y>r.size.x else [0,2]:
			draw_line(c[i],c[(i+1)%4],Color(CURB,.57),1.65,true)


func _at_foot(d: Dictionary) -> void:
	var f: Rect2 = d.foot
	var drop := minf(float(d.depth),-GRADE)
	var top := maxf(GRADE, float(d.height)-drop*.77)
	var l := Vector2(f.position.x,f.end.y)
	var b := f.end
	var r := Vector2(f.end.x,f.position.y)
	_tile(Rect2(f.position+Vector2(.08,.08),f.size+Vector2(.25,.24)),Color(.08,.07,.09,.30))
	var wall: Color = d.stone
	var plinth := Color("70635a").lerp(wall,.14)
	_wall(l,b,top,plinth)
	_wall(b,r,top,plinth.darkened(.18))


func _wall(a: Vector2,b: Vector2,top: float,c: Color) -> void:
	draw_polygon(PackedVector2Array([_p(a,top),_p(b,top),_p(b),_p(a)]),
		PackedColorArray([Color(c,0.66),Color(c,0.66),c.darkened(.30),c.darkened(.30)]))
	var z := minf(GRADE+.16,top)
	draw_line(_p(a,z),_p(b,z),Color(c.darkened(.25),.84),1.05,true)
