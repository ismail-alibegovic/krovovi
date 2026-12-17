class_name UiDraw
extends RefCounted
## Small immediate-mode helpers shared by the procedural UI controls.


static func round_rect(ci: CanvasItem, rect: Rect2, radius: int, fill: Color, border_col: Color = Color(0, 0, 0, 0), border_w: int = 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	if border_w > 0 and border_col.a > 0.0:
		sb.border_color = border_col
		sb.set_border_width_all(border_w)
	ci.draw_style_box(sb, rect)


## A soft drop shadow made from stacked translucent rounded rects.
static func soft_shadow(ci: CanvasItem, rect: Rect2, radius: int, color: Color, spread: float = 18.0, layers: int = 4) -> void:
	for i in layers:
		var k := float(i + 1) / float(layers)
		var grow := spread * k
		var r := rect.grow(grow)
		r.position.y += spread * 0.35 * k
		round_rect(ci, r, radius + int(grow * 0.6), Color(color.r, color.g, color.b, color.a * (1.0 - k * 0.72) / float(layers) * 1.5))


static func diamond(ci: CanvasItem, center: Vector2, r: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)]), col)


## A four-point sparkle star.
static func sparkle(ci: CanvasItem, center: Vector2, r: float, col: Color, pinch: float = 0.28) -> void:
	# Avoid a degenerate polygon at the start of a fade-in.
	if r < 0.25 or col.a <= 0.0:
		return
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0 - PI * 0.5
		var rr := r if i % 2 == 0 else r * pinch
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)


## Five-point star used for score and celebration accents.
static func star(ci: CanvasItem, center: Vector2, r: float, col: Color, inner: float = 0.46) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * float(i) / 10.0 - PI * 0.5
		var rr := r if i % 2 == 0 else r * inner
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)


static func paw(ci: CanvasItem, center: Vector2, r: float, col: Color) -> void:
	# A tiny cat paw print: one pad and four toes.
	ci.draw_circle(center + Vector2(0, r * 0.22), r * 0.5, col)
	ci.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-r * 0.62, r * 0.2), center + Vector2(-r * 0.3, -r * 0.12),
		center + Vector2(r * 0.3, -r * 0.12), center + Vector2(r * 0.62, r * 0.2),
		center + Vector2(r * 0.42, r * 0.5), center + Vector2(-r * 0.42, r * 0.5)]), col)
	for t in [Vector2(-0.62, -0.42), Vector2(-0.22, -0.7), Vector2(0.22, -0.7), Vector2(0.62, -0.42)]:
		ci.draw_circle(center + t * r, r * 0.24, col)
