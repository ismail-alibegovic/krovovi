extends Node2D
## A painted mid-distance below the old Sarajevo skyline. Geometry is drawn
## once per level/resize. Only the transform follows the camera in play.
var night := 0.0
var span := Vector2.ZERO

func configure(view: Vector2, stage: int) -> void:
	var tint := smoothstep(1.5,5.7,stage)
	if span == view and tint == night: return
	span = view
	night = tint
	queue_redraw()

func follow(focus: Vector2) -> void:
	position = Vector2(-focus.x*0.085,span.y*0.335-clampf(focus.y*0.019,-12,16))

func _quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,top: Color,base: Color) -> void:
	draw_polygon(PackedVector2Array([a,b,c,d]),PackedColorArray([top,top,base,base]))

func _draw() -> void:
	if span.x < 1: return
	var dusk := Color("a97269").lerp(Color("534764"),night)
	var base := Color("474052").lerp(Color("252942"),night)
	var rng := RandomNumberGenerator.new()
	rng.seed = 328
	var h := clampf(span.y/1500.0,0.80,1.19)
	for band in 3:
		var f := band*0.5
		var size_factor := (0.50+f*0.69)*h
		var x := -252.0
		while x<span.x+252.0:
			var w := rng.randf_range(27,59)*size_factor
			var y := (22+band*43+12*sin(x*0.014+band)+8*sin(x*0.023)+rng.randf_range(-10,11))*h
			var eave := Vector2(x,y)
			var r := Vector2(x+w,y)
			var height := rng.randf_range(32,57)*size_factor
			var ridge := rng.randf_range(7,16)*size_factor
			var shade := base.lerp(dusk,rng.randf_range(0.06,0.48)+(1-f)*0.28)
			var face := Color(shade,0.84)
			var end := Color(shade,0.0)
			var drop := Vector2(0,height*0.42)
			var far := Vector2(0,height*1.5)
			_quad(eave,r,r+drop,eave+drop,face,face)
			_quad(eave+drop,r+drop,r+far,eave+far,face,end)
			var top := eave+Vector2(w*0.32,-ridge)
			var other := r+Vector2(-w*0.23,-ridge)
			var clay := base.lerp(Color("bd7563").lerp(Color("60425c"),night),rng.randf_range(0.15,0.64))
			var lip := 3*size_factor*Vector2.RIGHT
			if rng.randf()<0.31:
				draw_rect(Rect2(other-Vector2(w*0.12,ridge*0.68),Vector2(4*size_factor,ridge)),Color(base,0.86))
			_quad(eave-lip,r+lip,other,top,clay,clay.lightened(0.10))
			draw_colored_polygon(PackedVector2Array([eave-lip,top,eave+Vector2(w*0.39,0)]),Color(base,0.43))
			draw_line(eave-lip,r+lip,base,1.45*size_factor)
			draw_line(top,other,Color("ffbd86",0.27-0.12*night),0.9*size_factor)
			for j in range(1,5):
				var win := eave+Vector2(w*j/5.0,5.7*size_factor)
				var lit := rng.randf()<0.27+night*0.23
				if lit:
					draw_circle(win,5.8*size_factor,Color("ffb367",0.11),true,-1,true)
				draw_rect(Rect2(win,Vector2(2.5,4.1)*size_factor),Color("ffcf8d",0.62+night*0.26) if lit else Color(base,0.67))
			if rng.randf()<0.26:
				var stem := r+Vector2(0,15*size_factor)
				var high := rng.randf_range(26,56)*size_factor
				var radius := rng.randf_range(4,8)*size_factor
				var shape := PackedVector2Array()
				for j in 14:
					var t := TAU*j/14
					shape.append(stem+Vector2((1+0.26*sin(t))*radius*cos(t),high*(sin(t)-1.0)*0.5))
				draw_colored_polygon(shape,Color(base.darkened(0.2),0.83))
			x+=w+rng.randf_range(-2,4)*size_factor
