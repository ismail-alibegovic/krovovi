class_name CardPanel
extends Control
## Rounded night-glass card with a soft shadow, an inner top highlight and a
## thin warm accent that the modal overlays and the menu settings use.

var accent: Color = Pal.AMBER
var fill_top: Color = Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.22)
var fill_bottom: Color = Pal.mix(Pal.MIDNIGHT, Pal.DEEP_NAVY, 0.25)
var radius: int = 30
## Flat full-screen sheet (pages) instead of a floating card.
var flat := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if flat:
		draw_rect(r, UiDraw.INK)
		# Warm glow from the top edge, like light spilling over the roofs.
		var glow := Pal.with_alpha(accent, 0.07)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 260), Vector2(0, 260)]),
			PackedColorArray([glow, glow, Color(glow, 0.0), Color(glow, 0.0)]))
		return
	UiDraw.soft_shadow(self, r.grow(-10.0), radius, Color(0.02, 0.03, 0.07, 0.5), 26.0, 3)
	UiDraw.round_rect(self, r, radius, Color(UiDraw.INK, 0.96), UiDraw.HAIRLINE, 1)
	# A single amber roofline at the top edge: the KROVOVI mark.
	var cx := size.x * 0.5
	draw_line(Vector2(cx - 54.0, 0.5), Vector2(cx + 54.0, 0.5), Pal.with_alpha(accent, 0.75), 2.0, true)
	UiDraw.roofline(self, Vector2(cx, 26.0), 30.0, Pal.with_alpha(accent, 0.9), 2.2)
