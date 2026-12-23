class_name SoftButton
extends BaseButton
## Pill-shaped button drawn in code. Used for Play, menu actions, settings
## toggles and the round pause button. Supports mouse, touch and keyboard
## (Space/Enter when focused), with a soft press animation and click sound.

enum Kind { PRIMARY, SECONDARY, GHOST, ICON, ON, OFF, DANGER, SUBTLE }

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
		custom_minimum_size = Vector2(56, 56) if kind == Kind.ICON else Vector2(280, 84)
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
	var instant := UiTokens.reduced_motion()
	var changed := false
	if absf(_hover - hover_target) > 0.001:
		_hover = hover_target if instant else move_toward(_hover, hover_target, delta * 9.5)
		changed = true
	if absf(_press - press_target) > 0.001:
		_press = press_target if instant else move_toward(_press, press_target, delta * 18.0)
		changed = true
	if _flash > 0.0:
		_flash = 0.0 if instant else maxf(0.0, _flash - delta * 5.5)
		changed = true
	if changed:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if kind == Kind.ICON:
		_draw_icon_button(r)
		return
	var inset := 3.0
	var body := r.grow(-inset)
	var radius := corner_radius_override if corner_radius_override >= 0 else (UiTokens.RAD_MD if tile_mode else mini(UiTokens.RAD_LG, int(body.size.y * 0.44)))
	var bevel := 2.5 if kind in [Kind.PRIMARY, Kind.ON] else 1.5
	var sink := 0.0 if UiTokens.reduced_motion() else bevel * _press
	body.position.y += sink
	match kind:
		Kind.PRIMARY:
			UiDraw.soft_shadow(self, Rect2(body.position + Vector2(0, 3.0 - sink), body.size), radius, Color(UiTokens.BG_MIDNIGHT.r, UiTokens.BG_MIDNIGHT.g, UiTokens.BG_MIDNIGHT.b, 0.50), 12.0, 3)
			var lip_col := Pal.mix(UiTokens.ACCENT_TERRACOTTA, UiTokens.ACCENT_SUNSET, 0.30).darkened(0.24)
			UiDraw.round_rect(self, Rect2(body.position + Vector2(0, bevel - sink), body.size), radius, lip_col)
			var base := UiTokens.ACCENT_SUNSET.lerp(UiTokens.INK_IVORY, 0.10 + 0.12 * _hover)
			UiDraw.round_rect(self, body, radius, base, Pal.with_alpha(UiTokens.INK_IVORY, 0.48 + 0.25 * _hover), 1)
			draw_line(Vector2(body.position.x + radius, body.position.y + 1.5), Vector2(body.end.x - radius, body.position.y + 1.5), Pal.with_alpha(UiTokens.INK_IVORY, 0.42), 1.5, true)
			if _press > 0.02:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(Pal.CHARCOAL, 0.09 * _press))
		Kind.SECONDARY:
			var bg := UiTokens.SURFACE_TWILIGHT.lerp(UiTokens.SURFACE_ELEVATED, 0.25 + 0.45 * _hover)
			bg = Pal.with_alpha(bg, 0.92)
			UiDraw.soft_shadow(self, Rect2(body.position + Vector2(0, 2.5 - sink), body.size), radius, Color(UiTokens.BG_MIDNIGHT.r, UiTokens.BG_MIDNIGHT.g, UiTokens.BG_MIDNIGHT.b, 0.40), 8.0, 2)
			var border_col := Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.50) if _hover > 0.2 else UiTokens.BORDER_MEDIUM
			UiDraw.round_rect(self, body, radius, bg, border_col, 1)
			draw_line(Vector2(body.position.x + radius, body.position.y + 1.5), Vector2(body.end.x - radius, body.position.y + 1.5), Pal.with_alpha(UiTokens.INK_IVORY, 0.14), 1.2, true)
		Kind.SUBTLE:
			var bg := Pal.with_alpha(UiTokens.SURFACE_TWILIGHT.lerp(UiTokens.SURFACE_ELEVATED, _hover * 0.5), 0.72)
			UiDraw.round_rect(self, body, radius, bg, UiTokens.BORDER_SUBTLE, 1)
		Kind.DANGER:
			var bg := Pal.with_alpha(Pal.mix(UiTokens.SURFACE_TWILIGHT, UiTokens.STATE_DANGER, 0.18 + 0.14 * _hover), 0.90)
			UiDraw.round_rect(self, body, radius, bg, Pal.with_alpha(UiTokens.STATE_DANGER, 0.46 + 0.26 * _hover), 1)
		Kind.GHOST:
			if _hover > 0.01:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(UiTokens.INK_IVORY, 0.09 * _hover))
		Kind.ON:
			var base := UiTokens.ACCENT_SUNSET.lerp(UiTokens.INK_IVORY, 0.12 * _hover)
			UiDraw.round_rect(self, body, radius, base, Pal.with_alpha(UiTokens.INK_IVORY, 0.42), 1)
		Kind.OFF:
			UiDraw.round_rect(self, body, radius, Pal.with_alpha(UiTokens.SURFACE_ELEVATED, 0.78), Pal.with_alpha(UiTokens.INK_MUTED, 0.35 + 0.25 * _hover), 1)
			if _hover > 0.01:
				UiDraw.round_rect(self, body, radius, Pal.with_alpha(UiTokens.INK_IVORY, 0.08 * _hover))

	var col := UiTokens.INK_IVORY
	match kind:
		Kind.PRIMARY, Kind.ON:
			col = UiTokens.BG_MIDNIGHT
		Kind.SECONDARY, Kind.SUBTLE:
			col = UiTokens.INK_IVORY
		Kind.DANGER:
			col = UiTokens.STATE_DANGER.lerp(UiTokens.INK_IVORY, 0.32)
		Kind.GHOST:
			col = Pal.with_alpha(UiTokens.INK_IVORY, 0.86 + 0.14 * _hover)
		Kind.OFF:
			col = Pal.with_alpha(UiTokens.INK_IVORY, 0.82)
	if disabled:
		col = Pal.with_alpha(col, 0.42)

	if tile_mode:
		_draw_tile_content(body, col)
	else:
		_draw_label(body, col)

	if badge_dot and not disabled:
		var dot_pos := Vector2(body.end.x - 12.0, body.position.y + 12.0)
		draw_circle(dot_pos, 7.0, Pal.with_alpha(UiTokens.ACCENT_TERRACOTTA, 0.38))
		draw_circle(dot_pos, 4.4, UiTokens.ACCENT_SUNSET)
		draw_circle(dot_pos, 1.8, UiTokens.INK_IVORY)

	# Keyboard focus ring.
	if has_focus():
		var ring := body.grow(3.5)
		draw_style_box(_ring_box(radius + 3, Pal.with_alpha(UiTokens.ACCENT_SUNSET if kind != Kind.PRIMARY and kind != Kind.ON else UiTokens.INK_IVORY, 0.92)), ring)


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
			# Stylized cat-head silhouette with pointed ears (unmistakable Collection / Wardrobe emblem).
			var head := PackedVector2Array([
				c + Vector2(-rad * 0.72, -rad * 0.92),
				c + Vector2(-rad * 0.24, -rad * 0.42),
				c + Vector2(rad * 0.24, -rad * 0.42),
				c + Vector2(rad * 0.72, -rad * 0.92),
				c + Vector2(rad * 0.84, 0.08 * rad),
				c + Vector2(rad * 0.52, rad * 0.72),
				c + Vector2(0.0, rad * 0.86),
				c + Vector2(-rad * 0.52, rad * 0.72),
				c + Vector2(-rad * 0.84, 0.08 * rad),
			])
			draw_colored_polygon(head, col)
			var eye_col := UiTokens.BG_MIDNIGHT
			draw_circle(c + Vector2(-rad * 0.28, rad * 0.08), maxf(1.4, rad * 0.12), eye_col)
			draw_circle(c + Vector2(rad * 0.28, rad * 0.08), maxf(1.4, rad * 0.12), eye_col)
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
		"settings":
			draw_arc(c, rad * 0.38, 0.0, TAU, 20, col, 2.4, true)
			draw_arc(c, rad * 0.72, 0.0, TAU, 24, Pal.with_alpha(col, 0.45), 1.6, true)
			for k in 8:
				var ang := TAU * float(k) / 8.0
				draw_line(c + Vector2.from_angle(ang) * (rad * 0.62), c + Vector2.from_angle(ang) * (rad * 0.94), col, 2.6, true)
		"check":
			draw_polyline(PackedVector2Array([
				c + Vector2(-rad * 0.68, rad * 0.05),
				c + Vector2(-rad * 0.16, rad * 0.56),
				c + Vector2(rad * 0.72, -rad * 0.48),
			]), col, 2.8, true)
		"lock":
			draw_arc(c + Vector2(0, -rad * 0.25), rad * 0.44, PI, TAU, 16, col, 2.2, true)
			UiDraw.round_rect(self, Rect2(c.x - rad * 0.62, c.y - rad * 0.25, rad * 1.24, rad * 0.95), 3, col)
		"chevron_up":
			draw_polyline(PackedVector2Array([
				c + Vector2(-rad * 0.62, rad * 0.28),
				c + Vector2(0.0, -rad * 0.34),
				c + Vector2(rad * 0.62, rad * 0.28),
			]), col, 2.6, true)
		"chevron_down":
			draw_polyline(PackedVector2Array([
				c + Vector2(-rad * 0.62, -rad * 0.28),
				c + Vector2(0.0, rad * 0.34),
				c + Vector2(rad * 0.62, -rad * 0.28),
			]), col, 2.6, true)
		"refresh":
			draw_arc(c, rad * 0.72, -PI * 0.75, PI * 0.85, 22, col, 2.4, true)
			var tip := c + Vector2.from_angle(-PI * 0.75) * (rad * 0.72)
			draw_polyline(PackedVector2Array([tip + Vector2(-rad * 0.32, rad * 0.12), tip, tip + Vector2(rad * 0.16, rad * 0.34)]), col, 2.2, true)
		_:
			UiDraw.diamond(self, c, rad * 0.5, col)


func _draw_icon_button(r: Rect2) -> void:
	var c := r.get_center() + Vector2(0, 0.0 if UiTokens.reduced_motion() else 1.8 * _press)
	var rad := minf(r.size.x, r.size.y) * 0.5 - 3.5
	UiDraw.soft_shadow(self, Rect2(c - Vector2(rad, rad - 2.0), Vector2(rad, rad) * 2.0), int(rad), Color(UiTokens.SURFACE_DEEP.r, UiTokens.SURFACE_DEEP.g, UiTokens.SURFACE_DEEP.b, 0.48), 8.0, 2)
	var fill := UiTokens.SURFACE_TWILIGHT.lerp(UiTokens.SURFACE_ELEVATED, 0.25 + 0.45 * _hover)
	draw_circle(c, rad, Pal.with_alpha(fill, 0.90))
	draw_arc(c, rad - 0.8, 0.0, TAU, 40, Pal.with_alpha(UiTokens.ACCENT_SUNSET if _hover > 0.2 else UiTokens.INK_IVORY, 0.22 + 0.38 * _hover), 1.5, true)
	if has_focus():
		draw_arc(c, rad + 3.5, 0.0, TAU, 44, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.92), 2.5, true)
	var col := UiTokens.INK_IVORY
	match icon_name:
		"pause":
			var bw := rad * 0.24
			var bh := rad * 0.82
			UiDraw.round_rect(self, Rect2(c.x - rad * 0.38, c.y - bh * 0.5, bw, bh), int(bw * 0.42), col)
			UiDraw.round_rect(self, Rect2(c.x + rad * 0.38 - bw, c.y - bh * 0.5, bw, bh), int(bw * 0.42), col)
		"close":
			draw_line(c + Vector2(-rad * 0.32, -rad * 0.32), c + Vector2(rad * 0.32, rad * 0.32), col, 3.0, true)
			draw_line(c + Vector2(rad * 0.32, -rad * 0.32), c + Vector2(-rad * 0.32, rad * 0.32), col, 3.0, true)
		"back":
			var k := rad * 0.28
			draw_polyline(PackedVector2Array([c + Vector2(k * 0.5, -k * 1.1), c + Vector2(-k * 0.7, 0), c + Vector2(k * 0.5, k * 1.1)]), col, 3.0, true)
		"journal":
			var b := Rect2(c - Vector2(rad * 0.36, rad * 0.46), Vector2(rad * 0.72, rad * 0.92))
			draw_rect(b, col, false, 2.4)
			draw_line(b.position + Vector2(rad * 0.16, 0), Vector2(b.position.x + rad * 0.16, b.end.y), col, 1.8, true)
			draw_colored_polygon(PackedVector2Array([Vector2(b.end.x - rad * 0.24, b.position.y), Vector2(b.end.x - rad * 0.1, b.position.y), Vector2(b.end.x - rad * 0.1, b.position.y + rad * 0.42), Vector2(b.end.x - rad * 0.17, b.position.y + rad * 0.34), Vector2(b.end.x - rad * 0.24, b.position.y + rad * 0.42)]), UiTokens.ACCENT_SUNSET)
		"music", "music_off", "sfx", "sfx_off", "settings", "chevron_up", "chevron_down", "refresh":
			_draw_vector_icon(icon_name, c, rad * 0.48, col)
		_:
			UiDraw.diamond(self, c, rad * 0.34, col)


func _ring_box(radius: int, col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb
