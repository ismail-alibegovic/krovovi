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
var lead_icon: String = "":
	set(v):
		lead_icon = v
		queue_redraw()
var tile_mode: bool = false:
	set(v):
		tile_mode = v
		queue_redraw()
var badge_dot: bool = false:
	set(v):
		badge_dot = v
		queue_redraw()
var corner_radius_override: int = -1:
	set(v):
		corner_radius_override = v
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
	var h := size.y
	var r := Rect2(Vector2.ZERO, size)
	if kind == Kind.ICON:
		_draw_icon_button(r)
		return
	var inset := 4.0
	var body := r.grow(-inset)
	var radius := corner_radius_override if corner_radius_override >= 0 else (20 if tile_mode else int(body.size.y * 0.5))
	var bevel := 3.5 if kind in [Kind.PRIMARY, Kind.ON] else 2.5
	var sink := bevel * _press
	body.position.y += sink
	match kind:
		Kind.PRIMARY:
			UiDraw.soft_shadow(self, Rect2(body.position + Vector2(0, 4.0 - sink), body.size), radius, Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.56), 14.0, 3)
			# Warm 2D bevel lip underneath.
			var lip_col := Pal.mix(Pal.TERRACOTTA, Pal.AMBER, 0.35).darkened(0.18)
			UiDraw.round_rect(self, Rect2(body.position + Vector2(0, bevel - sink), body.size), radius, lip_col)
			var base := Pal.AMBER.lerp(Pal.CREAM, 0.18 + 0.14 * _hover)
			UiDraw.round_rect(self, body, radius, base.lerp(Pal.DUSK_ROSE, 0.10), Pal.with_alpha(Pal.CREAM, 0.55 + 0.25 * _hover), 2)
			# Crisp top lantern sheen.
			var sheen_h := body.size.y * 0.42
			UiDraw.round_rect(self, Rect2(body.position.x + 8, body.position.y + 3, body.size.x - 16, sheen_h), mini(radius, int(sheen_h * 0.5)), Pal.with_alpha(Pal.CREAM, 0.30))
			if _press > 0.02:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.CHARCOAL, 0.08 * _press))
		Kind.SECONDARY:
			var bg := Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.28 + 0.22 * _hover)
			bg = Pal.with_alpha(bg, 0.90)
			UiDraw.soft_shadow(self, Rect2(body.position + Vector2(0, 3.0 - sink), body.size), radius, Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.45), 10.0, 2)
			UiDraw.round_rect(self, Rect2(body.position + Vector2(0, bevel - sink), body.size), radius, Pal.with_alpha(Pal.DEEP_NAVY, 0.85))
			UiDraw.round_rect(self, body, radius, bg, Pal.with_alpha(Pal.AMBER if _hover > 0.2 else Pal.CREAM, 0.24 + 0.36 * _hover), 2)
			var sheen_h := body.size.y * 0.38
			UiDraw.round_rect(self, Rect2(body.position.x + 7, body.position.y + 2.5, body.size.x - 14, sheen_h), mini(radius, int(sheen_h * 0.5)), Pal.with_alpha(Pal.CREAM, 0.07))
		Kind.GHOST:
			if _hover > 0.01:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.CREAM, 0.10 * _hover))
		Kind.ON:
			UiDraw.round_rect(self, Rect2(body.position + Vector2(0, bevel - sink), body.size), radius, Pal.TERRACOTTA.darkened(0.2))
			UiDraw.round_rect(self, body, radius, Pal.AMBER.lerp(Pal.CREAM, 0.16 * _hover), Pal.with_alpha(Pal.CREAM, 0.52), 2)
		Kind.OFF:
			UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.TWILIGHT, 0.78), Pal.with_alpha(Pal.LAVENDER, 0.45 + 0.28 * _hover), 2)
			if _hover > 0.01:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.CREAM, 0.08 * _hover))

	var col := Pal.CREAM
	match kind:
		Kind.PRIMARY, Kind.ON:
			col = Pal.mix(Pal.DEEP_NAVY, Pal.CHARCOAL, 0.4)
		Kind.SECONDARY:
			col = Pal.CREAM
		Kind.GHOST:
			col = Pal.with_alpha(Pal.CREAM, 0.84 + 0.16 * _hover)
		Kind.OFF:
			col = Pal.with_alpha(Pal.CREAM, 0.80)
	if disabled:
		col = Pal.with_alpha(col, 0.4)

	if tile_mode:
		_draw_tile_content(body, col)
	else:
		_draw_label(body, col)

	if badge_dot and not disabled:
		var dot_pos := Vector2(body.end.x - 12.0, body.position.y + 12.0)
		draw_circle(dot_pos, 8.0, Pal.with_alpha(Pal.AMBER, 0.34))
		draw_circle(dot_pos, 5.0, Pal.AMBER)
		draw_circle(dot_pos, 2.2, Pal.CREAM)

	# Keyboard focus ring.
	if has_focus():
		var ring := body.grow(4.0)
		draw_style_box(_ring_box(radius + 4, Pal.with_alpha(Pal.AMBER if kind == Kind.SECONDARY or kind == Kind.GHOST or kind == Kind.OFF else Pal.CREAM, 0.9)), ring)


func _draw_tile_content(body: Rect2, col: Color) -> void:
	var icon_col := Pal.AMBER if kind == Kind.SECONDARY else col
	if disabled:
		icon_col = col
	if not lead_icon.is_empty():
		var ic := Vector2(body.get_center().x, body.position.y + body.size.y * 0.37)
		_draw_vector_icon(lead_icon, ic, minf(body.size.x, body.size.y) * 0.16, icon_col)
	var font: Font = Typo.ui_semibold()
	var fs := font_size
	var y := body.position.y + body.size.y * 0.78 + font.get_ascent(fs) * 0.35
	draw_string(font, Vector2(body.position.x + 4.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, body.size.x - 8.0, fs, col)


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
	if not lead_icon.is_empty():
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var icon_r := float(fs) * 0.42
		var gap := 10.0
		var total := icon_r * 2.0 + gap + tw
		var start_x := body.position.x + (body.size.x - total) * 0.5
		var ic := Vector2(start_x + icon_r, body.get_center().y)
		var icon_col := draw_col if kind in [Kind.PRIMARY, Kind.ON] else Pal.AMBER
		if disabled:
			icon_col = draw_col
		_draw_vector_icon(lead_icon, ic, icon_r, icon_col)
		draw_string(font, Vector2(start_x + icon_r * 2.0 + gap, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, draw_col)
	else:
		draw_string(font, Vector2(body.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, body.size.x, fs, draw_col)


func _draw_vector_icon(icon: String, c: Vector2, rad: float, col: Color) -> void:
	match icon:
		"play":
			var pts := PackedVector2Array([
				c + Vector2(-rad * 0.65, -rad * 0.85),
				c + Vector2(rad * 0.92, 0.0),
				c + Vector2(-rad * 0.65, rad * 0.85),
			])
			draw_colored_polygon(pts, col)
		"compass":
			draw_arc(c, rad * 0.95, 0.0, TAU, 28, col, 2.2, true)
			var n := PackedVector2Array([c + Vector2(0, -rad * 0.72), c + Vector2(rad * 0.28, 0), c + Vector2(-rad * 0.28, 0)])
			var s := PackedVector2Array([c + Vector2(0, rad * 0.72), c + Vector2(rad * 0.28, 0), c + Vector2(-rad * 0.28, 0)])
			draw_colored_polygon(n, col)
			draw_colored_polygon(s, Pal.with_alpha(col, 0.45))
		"bag":
			var box := Rect2(c + Vector2(-rad * 0.78, -rad * 0.22), Vector2(rad * 1.56, rad * 1.15))
			UiDraw.round_rect(self, box, 4, Color(0, 0, 0, 0), col, 2)
			draw_arc(c + Vector2(0, -rad * 0.22), rad * 0.46, PI, TAU, 16, col, 2.2, true)
			draw_circle(c + Vector2(0, rad * 0.34), rad * 0.20, col)
		"trophy":
			var cup := PackedVector2Array([
				c + Vector2(-rad * 0.68, -rad * 0.72),
				c + Vector2(rad * 0.68, -rad * 0.72),
				c + Vector2(rad * 0.44, rad * 0.12),
				c + Vector2(-rad * 0.44, rad * 0.12),
			])
			draw_colored_polygon(cup, col)
			draw_line(c + Vector2(0, rad * 0.12), c + Vector2(0, rad * 0.68), col, 2.6, true)
			draw_line(c + Vector2(-rad * 0.48, rad * 0.68), c + Vector2(rad * 0.48, rad * 0.68), col, 3.0, true)
		"shop":
			var r := Rect2(c + Vector2(-rad * 0.76, -rad * 0.12), Vector2(rad * 1.52, rad * 0.96))
			draw_rect(r, col, false, 2.2)
			var roof := PackedVector2Array([
				c + Vector2(-rad * 0.96, -rad * 0.12),
				c + Vector2(-rad * 0.68, -rad * 0.78),
				c + Vector2(rad * 0.68, -rad * 0.78),
				c + Vector2(rad * 0.96, -rad * 0.12),
			])
			draw_colored_polygon(roof, col)
		"gift":
			var box := Rect2(c + Vector2(-rad * 0.72, -rad * 0.15), Vector2(rad * 1.44, rad * 0.95))
			draw_rect(box, col, false, 2.2)
			draw_line(c + Vector2(-rad * 0.84, -rad * 0.15), c + Vector2(rad * 0.84, -rad * 0.15), col, 3.0, true)
			draw_line(c + Vector2(0, -rad * 0.15), c + Vector2(0, rad * 0.80), col, 2.2, true)
			draw_arc(c + Vector2(-rad * 0.30, -rad * 0.42), rad * 0.28, 0.0, TAU, 16, col, 2.0, true)
			draw_arc(c + Vector2(rad * 0.30, -rad * 0.42), rad * 0.28, 0.0, TAU, 16, col, 2.0, true)
		"music", "music_off":
			draw_line(c + Vector2(-rad * 0.34, rad * 0.44), c + Vector2(-rad * 0.34, -rad * 0.56), col, 2.4, true)
			draw_line(c + Vector2(rad * 0.48, rad * 0.28), c + Vector2(rad * 0.48, -rad * 0.72), col, 2.4, true)
			draw_line(c + Vector2(-rad * 0.34, -rad * 0.56), c + Vector2(rad * 0.48, -rad * 0.72), col, 3.2, true)
			draw_circle(c + Vector2(-rad * 0.50, rad * 0.46), rad * 0.26, col)
			draw_circle(c + Vector2(rad * 0.32, rad * 0.30), rad * 0.26, col)
			if icon == "music_off":
				draw_line(c + Vector2(-rad * 0.85, -rad * 0.75), c + Vector2(rad * 0.85, rad * 0.75), Pal.TERRACOTTA, 2.8, true)
		"sfx", "sfx_off":
			var body := PackedVector2Array([
				c + Vector2(-rad * 0.75, -rad * 0.28),
				c + Vector2(-rad * 0.32, -rad * 0.28),
				c + Vector2(rad * 0.16, -rad * 0.72),
				c + Vector2(rad * 0.16, rad * 0.72),
				c + Vector2(-rad * 0.32, rad * 0.28),
				c + Vector2(-rad * 0.75, rad * 0.28),
			])
			draw_colored_polygon(body, col)
			if icon == "sfx":
				draw_arc(c + Vector2(rad * 0.22, 0), rad * 0.42, -0.75, 0.75, 12, col, 2.2, true)
				draw_arc(c + Vector2(rad * 0.22, 0), rad * 0.72, -0.75, 0.75, 12, Pal.with_alpha(col, 0.72), 2.0, true)
			else:
				draw_line(c + Vector2(rad * 0.34, -rad * 0.34), c + Vector2(rad * 0.86, rad * 0.34), Pal.TERRACOTTA, 2.6, true)
				draw_line(c + Vector2(rad * 0.86, -rad * 0.34), c + Vector2(rad * 0.34, rad * 0.34), Pal.TERRACOTTA, 2.6, true)
		_:
			UiDraw.diamond(self, c, rad * 0.5, col)


func _draw_icon_button(r: Rect2) -> void:
	var c := r.get_center() + Vector2(0, 2.0 * _press)
	var rad := minf(r.size.x, r.size.y) * 0.5 - 4.0
	UiDraw.soft_shadow(self, Rect2(c - Vector2(rad, rad - 2.0), Vector2(rad, rad) * 2.0), int(rad), Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.45), 8.0, 2)
	var fill := Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.35 + 0.25 * _hover)
	draw_circle(c, rad, Pal.with_alpha(fill, 0.88))
	draw_arc(c, rad - 1.0, 0.0, TAU, 40, Pal.with_alpha(Pal.AMBER if _hover > 0.2 else Pal.CREAM, 0.28 + 0.35 * _hover), 2.0, true)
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
		"music", "music_off", "sfx", "sfx_off":
			_draw_vector_icon(icon_name, c, rad * 0.50, col)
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
