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


# ---------------------------------------------------------------------------
# M5.5 visual identity: ink plates, hairlines and a small drawn icon set.
# ---------------------------------------------------------------------------
const INK := Color("111a2e")
const INK_RAISED := Color("1a2540")
const HAIRLINE := Color(0.957, 0.914, 0.843, 0.12)
# Matte paper pages (menus): cream page, sand cards, ink text, terracotta action.
const PAPER := Color("f3eee6")
const PAPER_CARD := Color("e9e0d3")
const PAPER_LINE := Color("d9cfc2")
const PAPER_INK := Color("26221e")
const PAPER_MUTED := Color("6f675f")
const CLAY := Color("9c4636")
const CLAY_DARK := Color("7f3729")
const COIN_DOT := Color("b9864a")


## A calm ink plate: flat fill, hairline border, no gloss.
static func ink_plate(ci: CanvasItem, rect: Rect2, radius: int = 22, alpha: float = 0.92, raised: bool = false) -> void:
	round_rect(ci, rect.grow(2.0), radius + 2, Color(0.02, 0.03, 0.07, 0.25 * alpha))
	round_rect(ci, rect, radius, Color(INK_RAISED if raised else INK, alpha), HAIRLINE, 1)


## The KROVOVI roofline chevron used as a small accent mark.
static func roofline(ci: CanvasItem, center: Vector2, w: float, col: Color, width: float = 2.0) -> void:
	ci.draw_polyline(PackedVector2Array([center + Vector2(-w * 0.5, w * 0.18), center + Vector2(0, -w * 0.18), center + Vector2(w * 0.5, w * 0.18)]), col, width, true)


static func coin(ci: CanvasItem, center: Vector2, r: float) -> void:
	ci.draw_circle(center, r, Color("e9b35f"))
	ci.draw_circle(center, r * 0.78, Color("f6cf86"))
	ci.draw_arc(center, r * 0.78, 0.0, TAU, 20, Color("c98d3f"), maxf(1.0, r * 0.12), true)
	# A tiny roof stamped on the coin.
	roofline(ci, center + Vector2(0, r * 0.08), r * 0.9, Color("b0782f"), maxf(1.2, r * 0.18))


## Line icons drawn in a square of size [param s] centred on [param c].
static func icon(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color, width: float = 2.4) -> void:
	var h := s * 0.5
	match kind:
		"home":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.8, -h * 0.05), c + Vector2(0, -h * 0.75), c + Vector2(h * 0.8, -h * 0.05)]), col, width, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.58, -h * 0.2), c + Vector2(-h * 0.58, h * 0.72), c + Vector2(h * 0.58, h * 0.72), c + Vector2(h * 0.58, -h * 0.2)]), col, width, true)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.16, h * 0.22), Vector2(h * 0.32, h * 0.5)), col)
		"worlds":
			# Three rooftops of different heights: a skyline.
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.9, h * 0.7), c + Vector2(-h * 0.9, -h * 0.1), c + Vector2(-h * 0.55, -h * 0.45), c + Vector2(-h * 0.2, -h * 0.1), c + Vector2(-h * 0.2, -h * 0.75), c + Vector2(h * 0.25, -h * 0.75), c + Vector2(h * 0.25, h * 0.05), c + Vector2(h * 0.55, -h * 0.25), c + Vector2(h * 0.9, h * 0.05), c + Vector2(h * 0.9, h * 0.7), c + Vector2(-h * 0.9, h * 0.7)]), col, width, true)
		"cat":
			var pts := PackedVector2Array([c + Vector2(-h * 0.75, h * 0.62), c + Vector2(-h * 0.8, -h * 0.15), c + Vector2(-h * 0.62, -h * 0.78), c + Vector2(-h * 0.22, -h * 0.38), c + Vector2(h * 0.22, -h * 0.38), c + Vector2(h * 0.62, -h * 0.78), c + Vector2(h * 0.8, -h * 0.15), c + Vector2(h * 0.75, h * 0.62), c + Vector2(-h * 0.75, h * 0.62)])
			ci.draw_polyline(pts, col, width, true)
			ci.draw_circle(c + Vector2(-h * 0.3, h * 0.08), width * 0.75, col)
			ci.draw_circle(c + Vector2(h * 0.3, h * 0.08), width * 0.75, col)
		"wardrobe":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.85, -h * 0.25), c + Vector2(h * 0.85, -h * 0.25), c + Vector2(h * 0.55, h * 0.2), c + Vector2(h * 0.7, h * 0.75)]), col, width, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.55, -h * 0.25), c + Vector2(-h * 0.2, h * 0.75)]), col, width, true)
		"flag":
			ci.draw_line(c + Vector2(-h * 0.6, h * 0.85), c + Vector2(-h * 0.6, -h * 0.8), col, width, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.6, -h * 0.8), c + Vector2(h * 0.75, -h * 0.45), c + Vector2(-h * 0.6, -h * 0.05)]), col)
		"gear":
			ci.draw_arc(c, h * 0.42, 0.0, TAU, 24, col, width, true)
			for i in 8:
				var a := TAU * float(i) / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * h * 0.62, c + Vector2(cos(a), sin(a)) * h * 0.86, col, width * 1.3, true)
			ci.draw_circle(c, h * 0.14, col)
		"lock":
			ci.draw_arc(c + Vector2(0, -h * 0.12), h * 0.36, PI, TAU, 14, col, width, true)
			ci.draw_line(c + Vector2(-h * 0.36, -h * 0.12), c + Vector2(-h * 0.36, h * 0.05), col, width, true)
			ci.draw_line(c + Vector2(h * 0.36, -h * 0.12), c + Vector2(h * 0.36, h * 0.05), col, width, true)
			round_rect(ci, Rect2(c + Vector2(-h * 0.56, h * 0.02), Vector2(h * 1.12, h * 0.78)), int(h * 0.14), col)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.6, 0), c + Vector2(-h * 0.15, h * 0.45), c + Vector2(h * 0.65, -h * 0.45)]), col, width * 1.2, true)
		"back":
			ci.draw_polyline(PackedVector2Array([c + Vector2(h * 0.25, -h * 0.6), c + Vector2(-h * 0.35, 0), c + Vector2(h * 0.25, h * 0.6)]), col, width * 1.2, true)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.45, -h * 0.65), c + Vector2(h * 0.65, 0), c + Vector2(-h * 0.45, h * 0.65)]), col)
		"restart":
			ci.draw_arc(c, h * 0.6, -PI * 0.35, PI * 1.45, 24, col, width, true)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * h * 0.6
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-h * 0.05, -h * 0.35), tip + Vector2(h * 0.35, h * 0.08), tip + Vector2(-h * 0.25, h * 0.2)]), col)
		"share":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.55, -h * 0.05), c + Vector2(-h * 0.55, h * 0.7), c + Vector2(h * 0.55, h * 0.7), c + Vector2(h * 0.55, -h * 0.05)]), col, width, true)
			ci.draw_line(c + Vector2(0, h * 0.25), c + Vector2(0, -h * 0.8), col, width, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.32, -h * 0.5), c + Vector2(0, -h * 0.82), c + Vector2(h * 0.32, -h * 0.5)]), col, width, true)
		"close":
			ci.draw_line(c + Vector2(-h * 0.5, -h * 0.5), c + Vector2(h * 0.5, h * 0.5), col, width * 1.2, true)
			ci.draw_line(c + Vector2(h * 0.5, -h * 0.5), c + Vector2(-h * 0.5, h * 0.5), col, width * 1.2, true)
		"pause":
			round_rect(ci, Rect2(c + Vector2(-h * 0.48, -h * 0.55), Vector2(h * 0.3, h * 1.1)), int(h * 0.1), col)
			round_rect(ci, Rect2(c + Vector2(h * 0.18, -h * 0.55), Vector2(h * 0.3, h * 1.1)), int(h * 0.1), col)
		"star":
			star(ci, c, h * 0.85, col)
		_:
			diamond(ci, c, h * 0.4, col)
