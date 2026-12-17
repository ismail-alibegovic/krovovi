class_name CardPanel
extends Control
## Rounded matte paper card with a soft shadow, an inner top highlight and a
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
		draw_rect(r, UiDraw.PAPER)
		return
	UiDraw.soft_shadow(self, r.grow(-10.0), radius, Color(0.02, 0.03, 0.07, 0.35), 26.0, 3)
	UiDraw.round_rect(self, r, radius, UiDraw.PAPER)
	# A single terracotta roofline at the top edge: the KROVOVI mark.
	UiDraw.roofline(self, Vector2(size.x * 0.5, 26.0), 30.0, Pal.with_alpha(UiDraw.CLAY, 0.85), 2.2)
