extends Node2D
## E1 look development only. No input, collisions, RNG or route mutation.
var variant := 0
var roofs: Array[RooftopGeometry]
var focus := Vector2.ZERO
var palette: Array[Color]
var level := -3.55


func pt(u: float, v: float, z: float = 0.0) -> Vector2:
	return Iso.project(focus + Vector2(u, v), level + z)


func tile(u: float, v: float, w: float, h: float, col: Color, z: float = 0.0) -> void:
	draw_colored_polygon(PackedVector2Array([pt(u,v,z),pt(u+w,v,z),pt(u+w,v+h,z),pt(u,v+h,z)]),col)


func line_ground(a: Vector2, b: Vector2, col: Color, thick: float = 1.0, z: float = 0.0) -> void:
	draw_line(pt(a.x,a.y,z),pt(b.x,b.y,z),col,thick,true)


func block(u: float, v: float, w: float, d: float, h: float, col: Color) -> void:
	var l := pt(u,v+d)
	var b := pt(u+w,v+d)
	var r := pt(u+w,v)
	var high := Vector2(0, -h*Iso.Z_SCALE)
	draw_colored_polygon(PackedVector2Array([l,b,b+high,l+high]),col.darkened(0.22))
	draw_colored_polygon(PackedVector2Array([b,r,r+high,b+high]),col.darkened(0.37))
	tile(u,v,w,d,col,h)


func cobbles(rect: Rect2, step: Vector2, value: Color) -> void:
	tile(rect.position.x,rect.position.y,rect.size.x,rect.size.y,value.darkened(0.19))
	for j in ceili(rect.size.y / step.y):
		var v := rect.position.y + float(j) * step.y
		for i in range(-1, ceili(rect.size.x / step.x)):
			var x := rect.position.x + (float(i) + float(j%2)*0.5)*step.x
			var u := maxf(x,rect.position.x)
			var w := minf(x+step.x,rect.end.x)-u
			var h := minf(step.y,rect.end.y-v)
			if w > .04 and h > .04:
				var f := float(posmod(i*73+j*53+i*j*13,19))/19.0
				tile(u+.018,v+.018,w-.036,h-.036,value.lerp(value.lightened(.20),f*.68))


func lamp(u: float, v: float, lit: bool = true) -> void:
	var p := pt(u,v)
	var t := p + Vector2(0,-29)
	if lit:
		for i in range(5,0,-1):
			draw_set_transform(p,0.0,Vector2(1,0.38))
			draw_circle(Vector2.ZERO,float(i)*8.2,Color(0.93,0.58,0.25,0.054),true,-1,true)
			draw_set_transform(Vector2.ZERO)
	draw_line(p,p+Vector2(10,2),Color(0.07,0.09,0.13,0.30),3,true)
	draw_line(p,t,palette[3].darkened(.32),2.8,true)
	var cc := palette[4] if lit else palette[2]
	draw_rect(Rect2(t-Vector2(3.8,4),Vector2(7.6,7.2)),cc)
	draw_colored_polygon(PackedVector2Array([t+Vector2(-5,-4),t+Vector2(0,-9),t+Vector2(5,-4)]),palette[3])


func tree(u: float, v: float, size_factor: float) -> void:
	var p := pt(u,v)
	draw_set_transform(p,0.0,Vector2(1.0,.41))
	draw_circle(Vector2(3,2),24*size_factor,Color(0.05,0.08,0.11,.32),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	draw_line(p,p+Vector2(0,-34)*size_factor,palette[3],3.6*size_factor,true)
	for n in 15:
		var a := float(n)*2.4
		var center := p + Vector2(cos(a)*sqrt(float(n))*4,-34+sin(a)*sqrt(float(n))*3)*size_factor
		draw_circle(center,(13-float(n%4))*size_factor,palette[5].lerp(palette[2],float((n*7)%11)*.039),true,-1,true)


func passer(u: float, v: float) -> void:
	var p := pt(u,v)
	draw_line(p,p+Vector2(10,2),Color(0.06,0.08,0.12,.36),2.5,true)
	draw_line(p+Vector2(-2,0),p+Vector2(1,-7),palette[3],2,true)
	draw_line(p+Vector2(3,0),p+Vector2(1,-7),palette[3],2,true)
	draw_line(p+Vector2(0,-5),p+Vector2(2,-16),palette[4].lerp(palette[3],.52),4.4,true)
	draw_circle(p+Vector2(2,-18.5),2.8,palette[4].lerp(palette[2],.37),true,-1,true)


func _draw() -> void:
	var colors: Array = [
		["242c37","535251","797367","383736","c59556","425a51"],
		["1c293a","34465a","596a79","2c3643","bb9368","344f55"],
		["302b3b","57505e","807474","413a49","baa47d","58625a"]]
	palette.clear()
	for raw in colors[variant]:
		palette.append(Color(raw))
	if roofs.is_empty():
		return
	# An unbroken ground plane occupies the valley; it never moves relative to the game world.
	# Rear edge deliberately extends under the existing skyline so the warm sky stays intact.
	var a := pt(-10, 1.7)
	var b := pt(3.2, -7.4)
	var c := pt(17.0, -3.3)
	var left := Vector2(a.x-200,a.y+45)
	var right := Vector2(c.x+250,c.y+25)
	draw_colored_polygon(PackedVector2Array([left,a,b,c,right,right+Vector2(0,600),left+Vector2(0,600)]),Color(palette[0],.86))
	if variant == 0:
		# Narrow, kinked cobbled sokak and an enclosed avlija at the bend.
		cobbles(Rect2(-10,1.6,18.4,2.1),Vector2(.33,.46),palette[1])
		cobbles(Rect2(3.2,-8.5,2.1,17.6),Vector2(.46,.33),palette[1])
		cobbles(Rect2(5.27,3.70,3.5,3.08),Vector2(.65,.66),palette[2].darkened(.22))
		for v in [1.57,3.73]:
			line_ground(Vector2(-10,v),Vector2(3.1,v),palette[2],2.4)
			line_ground(Vector2(5.3,v),Vector2(8.7,v),palette[2],2.4)
		block(5.42,6.84,3.35,.15,.44,palette[2])
		block(8.7,4.87,.14,2.1,.44,palette[2])
		block(7.52,4.7,.6,.51,.4,palette[2])
		tile(7.62,4.78,.4,.33,palette[3],.401)
		tree(7.8,6.3,.87)
		lamp(4.99,4.56)
		lamp(-1.16,3.8,false)
		passer(4.02,5.82)
	elif variant == 1:
		# Long dark contours and stone stairs down toward a single amber doorway.
		cobbles(Rect2(-11,2.3,23,2.9),Vector2(.63,.85),palette[1])
		cobbles(Rect2(4.8,-11,1.68,21),Vector2(.56,.47),palette[1])
		for s in 10:
			var v := 4.8 + s*.34
			var h := .21 - float(s)*.018
			block(4.83,v,1.55,.33,h,palette[2].darkened(.19))
		block(6.52,5.4,.18,3.05,.55,palette[2].darkened(.19))
		tree(3.85,6.8,.94)
		tree(2.55,6.75,.79)
		lamp(6.4,5.42)
		passer(5.73,7.82)
	else:
		# Large calm slabs, terraced retaining walls, repeated low planted edges.
		cobbles(Rect2(-12,2.7,22,4.8),Vector2(1.04,.84),palette[1])
		cobbles(Rect2(1.9,-10,2.1,12.7),Vector2(.66,.82),palette[2].darkened(.2))
		for u in [1.1,5.55,8.36]:
			block(u,7.55,2.21,.43,.64,palette[2])
			block(u+.18,6.98,1.55,.42,.23,palette[5])
		for u in [2.8,5.33,8.38]:
			tree(u,6.88,.64)
		for v in [2.7,7.49]:
			line_ground(Vector2(-12,v),Vector2(10,v),palette[2],2.9)
		lamp(5.14,7.59,false)
		passer(6.71,6.08)
	# Foreground continues the already established side-street network. Keep it quieter
	# than the house fronts and crop the nearest parapet through the lower canvas edge.
	match variant:
		0:
			cobbles(Rect2(3.21,8.6,2.10,13.0),Vector2(.48,.51),palette[1].darkened(.11))
			cobbles(Rect2(5.30,7.17,8.4,2.25),Vector2(.78,.43),palette[1].darkened(.09))
			for x in [6.06,7.04,8.02,9.0,9.98,10.96]:
				block(x,9.56,.82,.39,.62,palette[2].darkened(.14))
			lamp(5.62,8.5)
			tree(9.05,8.94,1.29)
			tree(2.51,11.37,1.12)
			passer(4.24,9.1)
		1:
			cobbles(Rect2(4.79,9.94,1.68,12.0),Vector2(.56,.47),palette[1].darkened(.10))
			for s in 12:
				block(6.55,8.55+s*.49,.26,.47,.55,palette[2].darkened(.22))
			tree(7.29,8.45,1.43)
			tree(7.72,9.62,1.13)
			tree(3.33,10.1,1.22)
			lamp(6.4,10.23,true)
		2:
			cobbles(Rect2(3.6,7.9,10.6,3.1),Vector2(.92,.95),palette[1].darkened(.13))
			for x in [6.2,8.8,11.4]:
				block(x,11.15,2.6,1.75,.45,palette[2].darkened(.19))
				tree(x+1.23,11.85,1.06)
			lamp(7.25,10.5,true)
	# Attach low shadows to the real footprints; don't intercept the painted walls.
	for roof in roofs:
		if roof.center.distance_to(focus) > 14:
			continue
		var p := roof.center-focus
		var w := roof.def.width
		var d := roof.def.depth
		tile(p.x-w*.50+.08,p.y-d*.50+.12,w+.16,d+.18,Color(0.04,.05,.08,.19))
		# Test-only reveal of masonry where the old base fades into sky.
		# This never replaces the approved facade artwork or changes collision.
		var south := Vector2(p.x-w*.50,p.y+d*.50)
		var corner := Vector2(p.x+w*.50,p.y+d*.50)
		var east := Vector2(p.x+w*.50,p.y-d*.50)
		var facade_stop := minf(roof.def.facade_depth*.68,2.1)
		var top := roof.elevation - facade_stop - level
		if top > 0.0:
			var stone := palette[1].lerp(roof.def.wall_color,.12)
			footing(south,corner,top,stone)
			footing(corner,east,top,stone.darkened(.15))


func footing(a: Vector2, b: Vector2, h: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([pt(a.x,a.y),pt(b.x,b.y),
		pt(b.x,b.y,h),pt(a.x,a.y,h)]), col)
	for row in ceili(h/.20):
		var z := float(row)*.20
		line_ground(a,b,col.darkened(.15),1,z)
		for i in range(1,10):
			var offset := .042 if row%2 else 0.0
			var p := a.lerp(b,float(i)/10.0+offset)
			draw_line(pt(p.x,p.y,z),pt(p.x,p.y,minf(h,z+.19)),col.darkened(.15),1,true)
