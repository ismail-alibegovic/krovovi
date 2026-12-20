extends RefCounted
## All tokens use the same silhouette, including on the timing track.
const MINT := Color("6BF1DB")
const TEAL := Color("19595f")
const DEEP := Color("112034")
const LIGHT := Color("DAFFF6")

static func draw(c: CanvasItem, p: Vector2, s: float, col: Color, glass: bool = false, dir: float = 1.0) -> void:
	c.draw_set_transform(p,0.0,Vector2(s*dir,s))
	var ink := DEEP
	var tail := PackedVector2Array([Vector2(-6,0),Vector2(-20,-9),Vector2(-17,0),Vector2(-20,9)])
	var body := PackedVector2Array()
	for i in 30:
		var a := TAU*i/30.0
		body.append(Vector2(3.0 + 14.0*cos(a), 9.5*sin(a)))
	c.draw_colored_polygon(tail,col)
	c.draw_colored_polygon(body,col)
	if glass:
		c.draw_colored_polygon(PackedVector2Array([Vector2(-6,1),Vector2(3,0),Vector2(-4,7)]), TEAL)
		c.draw_line(Vector2(-3,-5.5),Vector2(5,-6.4),LIGHT,1.8,true)
		c.draw_arc(Vector2(15,0),9,-3.94,-2.34,14,Pal.with_alpha(TEAL,0.48),1.4,true)
	c.draw_circle(Vector2(11,-1.5),2.25,ink,true,-1,true)
	c.draw_set_transform(Vector2.ZERO)

static func mark(c: CanvasItem, p: Vector2, time: float) -> void:
	var bob := sin(time*4.5)
	var center := p - Vector2(0.0,49.0+4.5*bob)
	c.draw_set_transform(p,0.0,Vector2(1.0,0.45))
	c.draw_circle(Vector2.ZERO,20.0,Pal.with_alpha(DEEP,0.74))
	c.draw_arc(Vector2.ZERO,18,0,TAU,36,MINT,4.0,true)
	c.draw_circle(Vector2.ZERO,7.0,LIGHT)
	c.draw_set_transform(Vector2.ZERO)
	for i in 4:
		c.draw_circle(center,30.0+i*6.0,Pal.with_alpha(MINT,0.055))
	c.draw_line(center,p,Pal.with_alpha(MINT,0.82),2.2,true)
	c.draw_circle(center,28.0,DEEP,true,-1,true)
	c.draw_arc(center,27.0,0,TAU,48,MINT,2.8,true)
	draw(c,center,1.07,MINT,true)
	UiDraw.sparkle(c,center+Vector2(23,-21),6.0+2.0*bob,LIGHT)
	UiDraw.sparkle(c,center+Vector2(-22,17),4.6-1.5*bob,MINT)

static func heart(c: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	var points := PackedVector2Array()
	for i in range(48):
		var t := TAU*i/48.0
		points.append(p+Vector2(16.0*pow(sin(t),3),-13*cos(t)+5*cos(2*t)+2*cos(3*t)+cos(4*t))*s)
	c.draw_colored_polygon(points,col)
