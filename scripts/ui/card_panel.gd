class_name CardPanel
extends Control
## Rounded night-glass card with a soft shadow, an inner top highlight and a
## thin warm accent that the modal overlays and the menu settings use.

var accent: Color = UiTokens.ACCENT_SUNSET
var fill_top: Color = UiTokens.SURFACE_ELEVATED
var fill_bottom: Color = UiTokens.BG_MIDNIGHT
var radius: int = UiTokens.RAD_CARD


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UiDraw.soft_shadow(self, r.grow(-10.0), radius, Color(UiTokens.SURFACE_DEEP.r, UiTokens.SURFACE_DEEP.g, UiTokens.SURFACE_DEEP.b, 0.72), 26.0, 4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.with_alpha(Pal.mix(fill_top, fill_bottom, 0.48), 0.97)
	sb.set_corner_radius_all(radius)
	sb.border_color = UiTokens.BORDER_MEDIUM
	sb.set_border_width_all(1)
	sb.corner_detail = 12
	sb.anti_aliasing = true
	draw_style_box(sb, r)
	# Subtle top specular edge tucked cleanly inside rounded corners.
	draw_line(Vector2(radius + 14.0, 2.0), Vector2(size.x - radius - 14.0, 2.0), Pal.with_alpha(UiTokens.INK_IVORY, 0.20), 1.5, true)
	draw_line(Vector2(radius + 26.0, 3.5), Vector2(size.x - radius - 26.0, 3.5), Pal.with_alpha(accent, 0.14), 1.5, true)
	# Restrained architectural crest mark.
	var cy := 24.0
	var cx := size.x * 0.5
	UiDraw.diamond(self, Vector2(cx, cy), 4.5, accent)
	draw_line(Vector2(cx - 48.0, cy), Vector2(cx - 14.0, cy), Pal.with_alpha(accent, 0.42), 1.5, true)
	draw_line(Vector2(cx + 14.0, cy), Vector2(cx + 48.0, cy), Pal.with_alpha(accent, 0.42), 1.5, true)
