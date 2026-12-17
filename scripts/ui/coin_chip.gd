class_name CoinChip
extends Control
## Compact coin balance: an ink pill with a minted coin and the number.

var value: int = 0:
	set(v):
		value = v
		_fit()
		queue_redraw()
var font_size := 24


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()


func _fit() -> void:
	var w := Typo.ui_semibold().get_string_size(str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	custom_minimum_size = Vector2(ceilf(w) + 70.0, 50.0)


func _draw() -> void:
	var h := size.y
	UiDraw.ink_plate(self, Rect2(Vector2.ZERO, size), int(h * 0.5), 0.86)
	UiDraw.coin(self, Vector2(h * 0.5 + 2.0, h * 0.5), h * 0.27)
	var f := Typo.ui_semibold()
	draw_string(f, Vector2(h + 6.0, Typo.baseline(f, font_size, h)), str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Pal.CREAM)
