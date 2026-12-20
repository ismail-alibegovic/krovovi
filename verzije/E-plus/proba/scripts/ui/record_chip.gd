class_name RecordChip
extends Control
## Small amber "New best!" pill shown on the game over and completion cards.

var text: String = "New best!"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 48)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func set_text(t: String) -> void:
	text = t
	_resize()
	queue_redraw()


func _resize() -> void:
	var font: Font = Typo.ui_semibold()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 92.0
	custom_minimum_size.x = w
	size.x = w


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var h := 48.0
	var w := size.x if size.x > 10.0 else custom_minimum_size.x
	var r := Rect2((size.x - w) * 0.5, (size.y - h) * 0.5, w, h)
	UiDraw.soft_shadow(self, r.grow(-3.0), int(h * 0.5), Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.35), 8.0, 2)
	UiDraw.round_rect(self, r, int(h * 0.5), Pal.AMBER)
	UiDraw.round_rect(self, Rect2(r.position.x + 4, r.position.y + 3, r.size.x - 8, r.size.y * 0.44), int(h * 0.22), Pal.with_alpha(Pal.CREAM, 0.32))
	var font: Font = Typo.ui_semibold()
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var start := r.position.x + (w - (tw + 30.0)) * 0.5
	UiDraw.star(self, Vector2(start + 10.0, r.position.y + h * 0.5), 10.0, Pal.mix(Pal.DEEP_NAVY, Pal.CHARCOAL, 0.3))
	var base := r.position.y + Typo.baseline(font, 24, h)
	draw_string(font, Vector2(start + 30.0, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Pal.mix(Pal.DEEP_NAVY, Pal.CHARCOAL, 0.4))
