class_name SoftButton
extends BaseButton
## Pill-shaped button drawn in code. Used for Play, menu actions, settings
## toggles and the round pause button. Supports mouse, touch and keyboard
## (Space/Enter when focused), with a soft press animation and click sound.

enum Kind { PRIMARY, SECONDARY, GHOST, ICON, ON, OFF }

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
	var w := size.x
	var h := size.y
	var r := Rect2(Vector2.ZERO, size)
	if kind == Kind.ICON:
		_draw_icon_button(r)
		return
	var radius := int(h * 0.5)
	var inset := 6.0
	var body := r.grow(-inset)
	var lift := -2.0 * _press
	body.position.y += lift
	match kind:
		Kind.PRIMARY:
			UiDraw.soft_shadow(self, body, radius, Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.55), 14.0, 3)
			var base := Pal.AMBER.lerp(Pal.CREAM, 0.22 + 0.16 * _hover)
			# Subtle vertical warmth: amber at the bottom, cream-amber on top.
			UiDraw.round_rect(self, body, radius, base.lerp(Pal.DUSK_ROSE, 0.16))
			UiDraw.round_rect(self, Rect2(body.position.x + 5, body.position.y + 4, body.size.x - 10, body.size.y * 0.46), int(body.size.y * 0.23), Pal.with_alpha(Pal.CREAM, 0.34))
			if _press > 0.02:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.CHARCOAL, 0.10 * _press))
		Kind.SECONDARY:
			var bg := Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.25 + 0.2 * _hover)
			bg = Pal.with_alpha(bg, 0.88)
			UiDraw.soft_shadow(self, body, radius, Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.4), 10.0, 2)
			UiDraw.round_rect(self, body, radius, bg, Pal.with_alpha(Pal.CREAM, 0.22 + 0.3 * _hover), 2)
			UiDraw.round_rect(self, Rect2(body.position.x + 6, body.position.y + 3, body.size.x - 12, body.size.y * 0.42), int(body.size.y * 0.21), Pal.with_alpha(Pal.CREAM, 0.05))
		Kind.GHOST:
			if _hover > 0.01:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.CREAM, 0.09 * _hover))
		Kind.ON:
			UiDraw.round_rect(self, body, radius, Pal.AMBER.lerp(Pal.CREAM, 0.15 * _hover))
		Kind.OFF:
			UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.TWILIGHT, 0.75), Pal.with_alpha(Pal.LAVENDER, 0.55 + 0.25 * _hover), 2)
			if _hover > 0.01:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.CREAM, 0.07 * _hover))

	var col := Pal.CREAM
	match kind:
		Kind.PRIMARY, Kind.ON:
			col = Pal.mix(Pal.DEEP_NAVY, Pal.CHARCOAL, 0.4)
		Kind.SECONDARY:
			col = Pal.CREAM
		Kind.GHOST:
			col = Pal.with_alpha(Pal.CREAM, 0.82 + 0.18 * _hover)
		Kind.OFF:
			col = Pal.with_alpha(Pal.CREAM, 0.78)
	if not disabled:
		_draw_label(body, col)
	else:
		_draw_label(body, Pal.with_alpha(col, 0.4))

	# Keyboard focus ring.
	if has_focus():
		var ring := body.grow(4.0)
		draw_style_box(_ring_box(radius + 4, Pal.with_alpha(Pal.AMBER if kind == Kind.SECONDARY or kind == Kind.GHOST or kind == Kind.OFF else Pal.CREAM, 0.9)), ring)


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
	var c := r.get_center() + Vector2(0, -2.0 * _press)
	var rad := minf(r.size.x, r.size.y) * 0.5 - 4.0
	UiDraw.soft_shadow(self, Rect2(c - Vector2(rad, rad - 2.0), Vector2(rad, rad) * 2.0), int(rad), Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.45), 8.0, 2)
	var fill := Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.35 + 0.25 * _hover)
	draw_circle(c, rad, Pal.with_alpha(fill, 0.86))
	draw_arc(c, rad - 1.0, 0.0, TAU, 40, Pal.with_alpha(Pal.CREAM, 0.28 + 0.3 * _hover), 2.0, true)
	if has_focus():
		draw_arc(c, rad + 3.5, 0.0, TAU, 44, Pal.with_alpha(Pal.AMBER, 0.9), 2.5, true)
	var col := Pal.CREAM
	match icon_name:
		"pause":
			var bw := rad * 0.26
			var bh := rad * 0.86
			UiDraw.round_rect(self, Rect2(c.x - rad * 0.42, c.y - bh * 0.5, bw, bh), int(bw * 0.42), col)
			UiDraw.round_rect(self, Rect2(c.x + rad * 0.42 - bw, c.y - bh * 0.5, bw, bh), int(bw * 0.42), col)
		"close":
			draw_line(c + Vector2(-rad * 0.34, -rad * 0.34), c + Vector2(rad * 0.34, rad * 0.34), col, 3.4, true)
			draw_line(c + Vector2(rad * 0.34, -rad * 0.34), c + Vector2(-rad * 0.34, rad * 0.34), col, 3.4, true)
		"back":
			var k := rad * 0.3
			draw_polyline(PackedVector2Array([c + Vector2(k * 0.5, -k * 1.1), c + Vector2(-k * 0.7, 0), c + Vector2(k * 0.5, k * 1.1)]), col, 3.4, true)
		"journal":
			# A small bound notebook with a ribbon bookmark.
			var b := Rect2(c - Vector2(rad * 0.36, rad * 0.46), Vector2(rad * 0.72, rad * 0.92))
			draw_rect(b, col, false, 2.6)
			draw_line(b.position + Vector2(rad * 0.16, 0), Vector2(b.position.x + rad * 0.16, b.end.y), col, 2.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(b.end.x - rad * 0.24, b.position.y), Vector2(b.end.x - rad * 0.1, b.position.y), Vector2(b.end.x - rad * 0.1, b.position.y + rad * 0.42), Vector2(b.end.x - rad * 0.17, b.position.y + rad * 0.34), Vector2(b.end.x - rad * 0.24, b.position.y + rad * 0.42)]), Pal.AMBER)
		_:
			UiDraw.diamond(self, c, rad * 0.36, col)


func _ring_box(radius: int, col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb
