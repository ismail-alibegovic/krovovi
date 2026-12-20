extends Node2D
## Decorative roofs are pitched to distinguish them from jump targets.
## Cached in view space, below the playable world, gently tracking its pan.
var span := Vector2.ZERO
var night := 0.0
var rng := RandomNumberGenerator.new()

func configure(view: Vector2, stage: int) -> void:
	var tint := smoothstep(1.5,5.7,stage)
	if span==view and night==tint: return
	span = view
	night = tint
	queue_redraw()

func follow(focus: Vector2) -> void:
	var factor := clampf(span.y/1500.0,0.82,1.15)
	scale = Vector2(factor,factor)
	position = Vector2(span.x*0.5-0.14*focus.x,span.y+28-clampf(0.034*focus.y,-12,26))

func _face(a: Vector2,b: Vector2,c: Vector2,d: Vector2,tint: Color,foot: Color) -> void:
	draw_polygon(PackedVector2Array([a,b,c,d]),PackedColorArray([tint,tint,foot,foot]))

func _lantern(p: Vector2, sz: float) -> void:
	for i in range(3,0,-1):
		draw_circle(p,sz*(2+i),Color(1.0,0.6,0.22,0.032+night*0.016),true,-1,true)
	draw_circle(p,sz,Color("ffcf80"),true,-1,true)
	draw_circle(p,sz*0.54,Color("fff4cc"),true,-1,true)

func _house(c: Vector2, w: float, depth: float, ridge: float, tint: Color) -> void:
	var left := c+Vector2(-w,-w*0.278)
	var right := c+Vector2(depth,-depth*0.278)
	var dark := Color("242437").lerp(Color("11182c"),night)
	for end in [left,right]:
		var wall := tint.lerp(dark,0.29 if end==left else 0.58)
		_face(c,end,end+Vector2(0,255),c+Vector2(0,255),wall,dark)
		draw_line(c+Vector2(0,5),end+Vector2(0,5),Color(dark,0.8),8)
		var count := roundi(absf(c.x-end.x)/30.0)
		for k in range(1,count):
			var v := c.lerp(end,float(k)/count)
			for level in 3:
				var p := v+Vector2(0,28+level*45)
				var dx := Vector2(6,1.7 if end==left else -1.7)
				var dy := Vector2(0,9)
				var light := rng.randf()<0.38+night*0.28
				if light: draw_circle(p,16,Color("ffad60",0.09))
				var glass := Color("ffb96d") if light else dark
				_face(p-dx-dy,p+dx-dy,p+dx+dy,p-dx+dy,glass,glass.darkened(0.38))
				draw_line(p-dx,p+dx,dark,1.9)
				draw_line(p-dy,p+dy,dark,1.6)
				draw_line(p-dx+dy,p+dx+dy,dark,2.8)
	var top := c.lerp(right,0.5)-Vector2(0,ridge)
	var back := top+(left-c)*0.76
	var clay := tint.lerp(Color("b46955"),0.32-night*0.16)
	_face(left-Vector2(7,0),c+Vector2(0,3),top,back,clay,clay.lightened(0.10))
	draw_colored_polygon(PackedVector2Array([c+Vector2(0,3),right+Vector2(7,0),top]),clay.darkened(0.34))
	for i in range(1,10):
		var f := i/10.0
		draw_line(left.lerp(back,f),c.lerp(top,f),Color(dark,0.24),1.2)
		draw_line(c.lerp(top,f),right.lerp(top,f),Color(dark,0.24),1.2)
	draw_polyline(PackedVector2Array([left-Vector2(7,0),c+Vector2(0,3),right+Vector2(7,0)]),dark,4.0,true)
	draw_line(top,back,clay.lightened(0.2),3.0,true)
	var chimney := back.lerp(top,0.31)+Vector2(0,12)
	draw_rect(Rect2(chimney-Vector2(10,39),Vector2(18,39)),dark)
	draw_rect(Rect2(chimney-Vector2(10,39),Vector2(11,39)),clay.darkened(0.32))
	draw_rect(Rect2(chimney-Vector2(14,44),Vector2(26,6)),dark)

func _draw() -> void:
	rng.seed = 44
	_face(Vector2(-1300,-530),Vector2(1300,-530),Vector2(1300,0),Vector2(-1300,0),Color("1d2135",0),Color("161e36",0.79))
	var color := Color("745356").lerp(Color("3f394e"),night)
	for i in range(-4,5):
		var c := Vector2(i*219-74,-118-absf(sin(i*0.89))*87)
		_house(c,132,90,36,color.lerp(Color("2f2d44"),rng.randf_range(0.2,0.55)))
	for i in range(-3,4):
		var c := Vector2(i*310+30,-42-absf(sin(i*1.42))*70)
		_house(c,191,124,47,color.darkened(0.26))
	for j in range(-2,3):
		var start := Vector2(j*516-302,-281)
		var last := start
		for i in range(1,49):
			var t := i/48.0
			var p := start+Vector2(516*t,258*t*(1-t))
			draw_line(last,p,Color("171a2c"),2.2,true)
			if i%4==2:
				draw_line(p,p+Vector2(0,7),Color("171a2c"),2.0)
				_lantern(p+Vector2(0,8),3.0)
			last = p
		draw_line(start-Vector2(0,12),start+Vector2(0,174),Color("202237"),4.0)
