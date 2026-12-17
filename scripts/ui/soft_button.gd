class_name SoftButton
extends BaseButton
## Button drawn in code in the M5.5 identity: a flat amber primary with a
## tactile base, quiet ink secondaries with hairline borders, switches for
## settings and chips for segmented choices. Supports mouse, touch and
## keyboard (Space/Enter when focused), with a press animation and sound.

enum Kind { PRIMARY, SECONDARY, GHOST, ICON, ON, OFF, CHIP, CHIP_ON }

var text: String = "":
	set(v):
		text = v
		queue_redraw()
var kind: Kind = Kind.PRIMARY:
	set(v):
		kind = v
		queue_redraw()
var icon_name: String = "":
	set(v):
		icon_name = v
		queue_redraw()
var font_size: int = 30
## Draw for a cream paper page instead of the night ink.
var paper := false:
	set(v):
		paper = v
		queue_redraw()
var sound: String = "ui_click"

var _hover := 0.0
var _press := 0.0
var _down := false
var _hovered := false
var _flash := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(280, 84)
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	pressed.connect(_on_pressed)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _on_down() -> void:
	_down = true


func _on_up() -> void:
	_down = false


func _on_enter() -> void:
	_hovered = true


func _on_exit() -> void:
	_hovered = false


func _on_pressed() -> void:
	_flash = 1.0
	if sound != "" and Audio != null:
		Audio.play_sfx(sound, 0.04, -3.0)


func _process(delta: float) -> void:
	var hover_target := 1.0 if (_hovered or has_focus()) and not _down else 0.0
	var press_target := 1.0 if _down or button_pressed else 0.0
	var changed := false
	if absf(_hover - hover_target) > 0.001:
		_hover = move_toward(_hover, hover_target, delta * 9.0)
		changed = true
	if absf(_press - press_target) > 0.001:
		_press = move_toward(_press, press_target, delta * 16.0)
		changed = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 5.0)
		changed = true
	if changed:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if paper:
		_draw_paper(r)
		return
	if kind == Kind.ICON:
		_draw_icon_button(r)
		return
	if kind == Kind.ON or kind == Kind.OFF:
		_draw_switch(r, kind == Kind.ON)
		return
	if kind == Kind.CHIP or kind == Kind.CHIP_ON:
		_draw_chip(r, kind == Kind.CHIP_ON)
		return
	var inset := 5.0
	var body := r.grow(-inset)
	var radius := int(minf(18.0, body.size.y * 0.3))
	match kind:
		Kind.PRIMARY:
			var base_h := 5.0
			var face := Rect2(body.position + Vector2(0, base_h * _press), body.size - Vector2(0, base_h))
			UiDraw.round_rect(self, Rect2(body.position + Vector2(0, 6), body.size - Vector2(0, 2)), radius, Color(0.02, 0.03, 0.07, 0.35))
			UiDraw.round_rect(self, Rect2(body.position + Vector2(0, base_h), body.size - Vector2(0, base_h)), radius, Color("c98d47") if not disabled else Color("4a4f66"))
			var fill := Color("f3c47b").lerp(Color("f8d9a3"), 0.35 * _hover)
			if disabled:
				fill = Color("5e6480")
			UiDraw.round_rect(self, face, radius, fill)
			body = face
		Kind.SECONDARY:
			body.position.y += 2.0 * _press
			UiDraw.round_rect(self, body, radius, Color(UiDraw.INK_RAISED, 0.9).lerp(Color("26355a"), 0.4 * _hover), Pal.with_alpha(Pal.CREAM, 0.16 + 0.24 * _hover), 1)
		Kind.GHOST:
			if _hover > 0.01:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.CREAM, 0.06 * _hover))
	var col := Pal.CREAM
	match kind:
		Kind.PRIMARY:
			col = Color("2a1d17")
		Kind.GHOST:
			col = Pal.with_alpha(Pal.CREAM, 0.8 + 0.2 * _hover)
	_draw_content(body, col if not disabled else Pal.with_alpha(col, 0.45))
	if has_focus():
		draw_style_box(_ring_box(radius + 4, Pal.with_alpha(Pal.AMBER if kind != Kind.PRIMARY else Pal.CREAM, 0.9)), body.grow(4.0))


## Text with an optional leading icon, centred together.
func _draw_content(body: Rect2, col: Color) -> void:
	if icon_name.is_empty():
		_draw_label(body, col)
		return
	var font: Font = Typo.ui_semibold()
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if not text.is_empty() else 0.0
	var ic := float(font_size) * 0.95
	var gap := 12.0 if tw > 0.0 else 0.0
	var x0 := body.get_center().x - (ic + gap + tw) * 0.5
	UiDraw.icon(self, icon_name, Vector2(x0 + ic * 0.5, body.get_center().y), ic, col, 2.6)
	if tw > 0.0:
		var baseline := body.position.y + (body.size.y - font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5 + font.get_ascent(font_size)
		draw_string(font, Vector2(x0 + ic + gap, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


func _draw_switch(r: Rect2, on: bool) -> void:
	var track := Rect2(Vector2(r.end.x - 74.0, r.get_center().y - 17.0), Vector2(68.0, 34.0))
	UiDraw.round_rect(self, track, 17, Color("f3c47b") if on else Color(UiDraw.INK, 0.9), Color(0, 0, 0, 0) if on else Pal.with_alpha(Pal.CREAM, 0.22 + 0.2 * _hover), 1 if not on else 0)
	var knob_x := track.end.x - 17.0 if on else track.position.x + 17.0
	draw_circle(Vector2(knob_x, track.get_center().y), 12.5, Pal.CREAM if on else Color("8c90ad"))
	if has_focus():
		draw_style_box(_ring_box(20, Pal.with_alpha(Pal.AMBER, 0.9)), track.grow(4.0))


func _draw_chip(r: Rect2, on: bool) -> void:
	var body := r.grow(-4.0)
	var radius := int(minf(14.0, body.size.y * 0.32))
	var fill := Color("f3c47b", 0.16) if on else Color(UiDraw.INK, 0.6 + 0.2 * _hover)
	var border := Pal.with_alpha(Color("f3c47b"), 0.85) if on else Pal.with_alpha(Pal.CREAM, 0.18 + 0.2 * _hover)
	UiDraw.round_rect(self, body, radius, fill, border, 2 if on else 1)
	var col := Color("f6d49c") if on else Pal.with_alpha(Pal.CREAM, 0.82)
	_draw_content(body, col if not disabled else Pal.with_alpha(col, 0.45))
	if has_focus():
		draw_style_box(_ring_box(radius + 4, Pal.with_alpha(Pal.AMBER, 0.9)), body.grow(4.0))


func _draw_label(body: Rect2, col: Color) -> void:
	var font: Font = Typo.ui_semibold()
	var fs := font_size
	if kind == Kind.ON or kind == Kind.OFF:
		font = Typo.ui_semibold()
		if fs == 30:
			fs = 25
	elif kind == Kind.GHOST:
		font = Typo.ui_medium()
	elif kind == Kind.SECONDARY:
		font = Typo.ui_semibold()
		if fs == 30:
			fs = 29
	var baseline := body.position.y + (body.size.y - font.get_ascent(fs) - font.get_descent(fs)) * 0.5 + font.get_ascent(fs)
	var draw_col := col
	if _flash > 0.0:
		draw_col = col.lerp(Pal.AMBER if kind != Kind.ON and kind != Kind.PRIMARY else Pal.CREAM, 0.35 * _flash)
	draw_string(font, Vector2(body.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, body.size.x, fs, draw_col)


func _draw_icon_button(r: Rect2) -> void:
	var side := minf(r.size.x, r.size.y) - 8.0
	var body := Rect2(r.get_center() - Vector2(side, side) * 0.5 + Vector2(0, 2.0 * _press), Vector2(side, side))
	UiDraw.round_rect(self, body.grow(2.0), int(side * 0.3) + 2, Color(0.02, 0.03, 0.07, 0.22))
	UiDraw.round_rect(self, body, int(side * 0.3), Color(UiDraw.INK, 0.82).lerp(Color("26355a"), 0.4 * _hover), Pal.with_alpha(Pal.CREAM, 0.16 + 0.24 * _hover), 1)
	if has_focus():
		draw_style_box(_ring_box(int(side * 0.3) + 4, Pal.with_alpha(Pal.AMBER, 0.9)), body.grow(4.0))
	UiDraw.icon(self, icon_name, body.get_center(), side * 0.46, Pal.CREAM, 2.6)


## Matte paper look: flat terracotta primary, sand secondaries, text-only
## ghosts and tabs (an underline marks the chosen one).
func _draw_paper(r: Rect2) -> void:
	var body := r.grow(-4.0)
	body.position.y += 1.5 * _press
	var radius := int(minf(20.0, body.size.y * 0.24))
	var col := UiDraw.PAPER_INK
	match kind:
		Kind.PRIMARY:
			var fill := UiDraw.CLAY.lerp(UiDraw.CLAY_DARK, 0.35 * _hover + 0.4 * _press)
			UiDraw.round_rect(self, body, radius, fill if not disabled else UiDraw.PAPER_LINE)
			col = UiDraw.PAPER if not disabled else UiDraw.PAPER_MUTED
		Kind.SECONDARY, Kind.ICON:
			UiDraw.round_rect(self, body, radius, UiDraw.PAPER_CARD.darkened(0.05 * _hover + 0.06 * _press))
		Kind.GHOST:
			col = UiDraw.PAPER_MUTED.lerp(UiDraw.PAPER_INK, _hover)
		Kind.CHIP, Kind.CHIP_ON:
			var on := kind == Kind.CHIP_ON
			col = UiDraw.PAPER_INK if on else UiDraw.PAPER_MUTED.lerp(UiDraw.PAPER_INK, 0.6 * _hover)
			if on:
				draw_line(Vector2(body.get_center().x - 16.0, body.end.y - 2.0), Vector2(body.get_center().x + 16.0, body.end.y - 2.0), UiDraw.CLAY, 3.0, true)
		Kind.ON, Kind.OFF:
			var on := kind == Kind.ON
			var track := Rect2(Vector2(r.end.x - 74.0, r.get_center().y - 17.0), Vector2(68.0, 34.0))
			UiDraw.round_rect(self, track, 17, UiDraw.CLAY if on else UiDraw.PAPER_LINE)
			draw_circle(Vector2(track.end.x - 17.0 if on else track.position.x + 17.0, track.get_center().y), 12.5, UiDraw.PAPER)
			if has_focus():
				draw_style_box(_ring_box(20, UiDraw.CLAY), track.grow(4.0))
			return
	if disabled and kind != Kind.PRIMARY:
		col = Pal.with_alpha(col, 0.45)
	if kind == Kind.ICON:
		UiDraw.icon(self, icon_name, body.get_center(), minf(body.size.x, body.size.y) * 0.46, col, 2.4)
	elif icon_name.is_empty():
		var font: Font = Typo.ui_semibold() if kind in [Kind.PRIMARY, Kind.CHIP_ON, Kind.SECONDARY] else Typo.ui_medium()
		draw_string(font, Vector2(body.position.x, Typo.baseline(font, font_size, body.size.y) + body.position.y), text, HORIZONTAL_ALIGNMENT_CENTER, body.size.x, font_size, col)
	else:
		_draw_content(body, col)
	if has_focus():
		draw_style_box(_ring_box(radius + 4, UiDraw.CLAY), body.grow(4.0))


func _ring_box(radius: int, col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb
