class_name CatShadow
extends Node2D
## Soft isometric contact shadow under the cat. The game keeps it on the
## ground plane while the cat is airborne so jumps read clearly in depth.

var amount: float = 1.0:
	set(v):
		amount = clampf(v, 0.0, 1.0)
		queue_redraw()
var foot_scale: float = 1.0:
	set(v):
		foot_scale = clampf(v, 0.3, 1.6)
		queue_redraw()
var facing: float = 1.0:
	set(v):
		var nf := 1.0 if v >= 0.0 else -1.0
		if nf != facing:
			facing = nf
			queue_redraw()


func _ready() -> void:
	# Strictly below Cat (1000) and above rooftops (<= 880) and destination markers (985).
	z_index = 990


func _draw() -> void:
	if amount <= 0.01:
		return
	# Subtle feathered isometric contact shadow centered under all four paws.
	var s := foot_scale * Cat.SPRITE_HEIGHT / 100.0
	var center := Vector2(-9.5 * facing * s, 2.0 * s)
	var max_rx := 38.0 * s
	var max_ry := 15.5 * s
	var steps := 14
	var base_col := Pal.mix(Pal.DEEP_NAVY, Pal.CHARCOAL, 0.55)
	for i in steps:
		var k := float(i) / float(steps - 1) # 0 = outer edge, 1 = tight core
		var rx := lerpf(max_rx, max_rx * 0.36, k)
		var ry := lerpf(max_ry, max_ry * 0.34, k)
		var a := (0.016 + 0.024 * k * k) * amount
		_draw_ellipse(center, rx, ry, Pal.with_alpha(base_col, a))


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs := 28
	for i in segs:
		var ang := TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	draw_colored_polygon(pts, col)
