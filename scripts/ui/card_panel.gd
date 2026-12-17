class_name CardPanel
extends Control
## Rounded night-glass card with a soft shadow, an inner top highlight and a
## thin warm accent that the modal overlays and the menu settings use.

var accent: Color = Pal.AMBER
var fill_top: Color = Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.22)
var fill_bottom: Color = Pal.mix(Pal.MIDNIGHT, Pal.DEEP_NAVY, 0.25)
var radius: int = 38


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UiDraw.soft_shadow(self, r.grow(-12.0), radius, Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.62), 30.0, 4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.with_alpha(fill_top, 0.96)
	sb.bg_color = Pal.with_alpha(Pal.mix(fill_top, fill_bottom, 0.5), 0.965)
	sb.set_corner_radius_all(radius)
	sb.border_color = Pal.with_alpha(Pal.CREAM, 0.16)
	sb.set_border_width_all(2)
	sb.corner_detail = 12
	sb.anti_aliasing = true
	draw_style_box(sb, r)
	# Warm vertical wash at the top of the card.
	var wash := PackedVector2Array([Vector2(radius, 2), Vector2(size.x - radius, 2), Vector2(size.x - radius * 0.5, 90), Vector2(radius * 0.5, 90)])
	draw_polygon(wash, PackedColorArray([
		Pal.with_alpha(Pal.AMBER, 0.09), Pal.with_alpha(Pal.AMBER, 0.09),
		Pal.with_alpha(Pal.AMBER, 0.0), Pal.with_alpha(Pal.AMBER, 0.0)]))
	# Inner highlight along the top edge.
	draw_line(Vector2(radius + 14.0, 3.0), Vector2(size.x - radius - 14.0, 3.0), Pal.with_alpha(Pal.CREAM, 0.22), 2.0, true)
	# Accent ornament: a short bar with a diamond at each side.
	var cy := 30.0
	var half := 24.0
	var cx := size.x * 0.5
	UiDraw.diamond(self, Vector2(cx, cy), 6.0, accent)
	draw_line(Vector2(cx - half - 34.0, cy), Vector2(cx - half, cy), Pal.with_alpha(accent, 0.55), 2.0, true)
	draw_line(Vector2(cx + half, cy), Vector2(cx + half + 34.0, cy), Pal.with_alpha(accent, 0.55), 2.0, true)
	UiDraw.diamond(self, Vector2(cx - half - 41.0, cy), 3.2, Pal.with_alpha(accent, 0.7))
	UiDraw.diamond(self, Vector2(cx + half + 41.0, cy), 3.2, Pal.with_alpha(accent, 0.7))
