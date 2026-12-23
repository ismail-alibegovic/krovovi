class_name Hud
extends Control
## In-game heads-up display. Deliberately minimal: current score, personal
## best, a small pause button, temporary perfect feedback, and the first-run
## tutorial text that disappears after the first successful jump.

signal pause_pressed

var endless := false
var safe_top := 46.0
var safe_bottom := 24.0

var _score_caption: Label
var _score_value: Label
var _best_label: Label
var _best_score := 0
var _progress_label: Label
var _rank_label: Label
var ranked := false
var assisted := false
var _progress_jumps := 0
var _progress_total := 0
var _pause_btn: SoftButton
var _tutorial_label: Label
var _hint_label: Label
## Journey level strip (name, rooftop pips, star goals); hidden elsewhere.
var journey: JourneyHud
var v2_bar: V2HudBar

var _t: float = 0.0
var _score_pop: float = 0.0
var _tutorial_on: bool = false
var _hint_text: String = ""

# Perfect feedback banner.
var _banner_text: String = ""
var _banner_kind: int = 0
var _banner_t: float = 0.0
var _banner_dur: float = 1.05

# Achievement / reward toast banner.
var _toast_queue: Array[Dictionary] = []
var _toast_title: String = ""
var _toast_sub: String = ""
var _toast_t: float = 0.0
const TOAST_DUR := 3.2

const BANNER_FONT := preload("res://assets/fonts/Fraunces-Variable.ttf")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_caption = Typo.label("SCORE", Typo.with_spacing(Typo.ui_medium(), 3.0), 21, Pal.with_alpha(Pal.AMBER, 0.95), HORIZONTAL_ALIGNMENT_LEFT, true)
	add_child(_score_caption)
	_score_value = Typo.label("0", Typo.ui_semibold(), 76, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
	_score_value.add_theme_constant_override("shadow_outline_size", 12)
	add_child(_score_value)
	_best_label = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 1.5), 22, Pal.with_alpha(Pal.CREAM, 0.82), HORIZONTAL_ALIGNMENT_RIGHT, true)
	add_child(_best_label)
	_progress_label = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 1.5), 21, Pal.with_alpha(Pal.CREAM, 0.82), HORIZONTAL_ALIGNMENT_CENTER, true)
	add_child(_progress_label)
	_rank_label = Typo.label("", Typo.with_spacing(Typo.ui_medium(), 2), 18, Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER, true)
	add_child(_rank_label)
	_pause_btn = SoftButton.new()
	_pause_btn.kind = SoftButton.Kind.ICON
	_pause_btn.icon_name = "pause"
	_pause_btn.sound = "ui_click"
	_pause_btn.focus_mode = Control.FOCUS_NONE  # Space is the jump key during play
	_pause_btn.custom_minimum_size = Vector2(64, 64)
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(_pause_btn)
	_tutorial_label = Typo.label("", Typo.heading_soft(), 46, Pal.CREAM, HORIZONTAL_ALIGNMENT_CENTER, true)
	_tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_label.add_theme_constant_override("shadow_outline_size", 12)
	_tutorial_label.modulate.a = 0.0
	add_child(_tutorial_label)
	_hint_label = Typo.label("", Typo.ui_medium(), 22, Pal.with_alpha(Pal.CREAM, 0.88), HORIZONTAL_ALIGNMENT_CENTER, true)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.modulate.a = 0.0
	add_child(_hint_label)
	journey = JourneyHud.new()
	journey.name = "JourneyHud"
	add_child(journey)
	journey.goal_reached.connect(func(_k: int) -> void: Audio.play_sfx("ui_confirm", 0.0, -5.0, 1.32))
	v2_bar = V2HudBar.new()
	v2_bar.name = "V2HudBar"
	add_child(v2_bar)
	Loc.language_changed.connect(_on_language_changed)
	resized.connect(_layout)
	refresh_texts()
	_layout()


func set_pause_enabled(enabled: bool) -> void:
	if _pause_btn == null:
		return
	_pause_btn.disabled = not enabled
	_pause_btn.visible = enabled


func refresh_texts() -> void:
	_rank_label.text = Loc.t("ads.assisted" if assisted else "online.rank_hud")
	_rank_label.visible = ranked or assisted
	_score_caption.text = Loc.t("hud.score").to_upper()
	_pause_btn.tooltip_text = Loc.t("a11y.pause")
	set_progress(_progress_jumps, _progress_total)
	set_best(_best_score)


func _on_language_changed(_lang: String) -> void:
	refresh_texts()


func refresh_layout() -> void:
	_layout()


func _layout() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or _score_value == null:
		return
	_score_caption.position = Vector2(38, safe_top)
	_score_caption.size = Vector2(300, 26)
	_score_value.position = Vector2(34, safe_top + 16)
	_score_value.size = Vector2(420, 92)
	_score_value.pivot_offset = Vector2(60, 46)
	_pause_btn.size = Vector2(66, 66)
	_pause_btn.position = Vector2(w - 38 - 66, safe_top - 6)
	_best_label.position = Vector2(w - 38 - 320, safe_top + 68)
	_best_label.size = Vector2(320, 32)
	_progress_label.position = Vector2((w - 220.0) * 0.5, safe_top + 2.0)
	_progress_label.size = Vector2(220, 32)
	_rank_label.position = Vector2((w-260.0)*0.5,safe_top+35.0)
	_rank_label.size = Vector2(260,26)
	_tutorial_label.position = Vector2(28, h - safe_bottom - 176)
	_tutorial_label.size = Vector2(w - 56, 76)
	_position_hint_label()
	journey.position = Vector2((w - 380.0) * 0.5, safe_top - 4.0)
	journey.size = Vector2(380.0, 100.0)


func reset() -> void:
	refresh_texts()
	_score_value.text = "0"
	set_progress(0, 0)
	_score_pop = 0.0
	_banner_t = 0.0
	_banner_text = ""
	_score_value.scale = Vector2.ONE
	_score_value.modulate = Color(1, 1, 1, 1)
	_tutorial_on = false
	_hint_text = ""
	if v2_bar != null:
		v2_bar.clear_v2()
	queue_redraw()


func set_score(value: int, pop: bool = false) -> void:
	_score_value.text = str(value)
	if pop:
		_score_pop = 1.0


## Shows the Journey strip for [param level] (null hides it and brings the
## plain rooftop counter back).
func set_journey(level: JourneyLevel) -> void:
	journey.setup(level)
	_progress_label.visible = level == null and (v2_bar == null or not v2_bar.visible)


func set_v2_state(snap: Dictionary) -> void:
	if v2_bar == null:
		return
	var active := snap.get("level") != null
	if active:
		journey.setup(null)
		v2_bar.update_state(snap, safe_top, safe_bottom)
		_progress_label.visible = false
	else:
		v2_bar.clear_v2()
		_progress_label.visible = not journey.visible
	_position_hint_label()


func _position_hint_label() -> void:
	if _hint_label == null or size.y < 10.0:
		return
	var branch_up := v2_bar != null and v2_bar.visible and v2_bar._branch_bar != null and v2_bar._branch_bar.visible
	var y_off := 142.0 if branch_up else 110.0
	_hint_label.position = Vector2(24, size.y - safe_bottom - y_off)
	_hint_label.size = Vector2(size.x - 48, 56)


func set_escape_state(snap: Dictionary) -> void:
	if v2_bar == null:
		return
	var active := bool(snap.get("active", false))
	if active:
		journey.setup(null)
		v2_bar.update_escape_state(snap, safe_top, safe_bottom)
		_progress_label.visible = false
	else:
		v2_bar.clear_v2()
		_progress_label.visible = not journey.visible


func set_progress(jumps: int, total: int) -> void:
	_progress_jumps = jumps
	_progress_total = total
	if _progress_label != null:
		_progress_label.text = Loc.t("hud.endless_progress", [jumps]) if endless else (Loc.t("hud.progress", [jumps, total]) if total > 0 else "")


func set_best(value: int) -> void:
	_best_score = value
	_best_label.text = "%s  %d" % [Loc.t("hud.best"), value]


func show_banner(text: String, kind: int = 0) -> void:
	_banner_text = text
	_banner_kind = kind
	_banner_t = _banner_dur
	queue_redraw()


func show_toast(title: String, detail: String = "") -> void:
	_toast_queue.append({"title": title, "detail": detail})
	if _toast_t <= 0.0:
		_pop_next_toast()


func _pop_next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_title = ""
		_toast_sub = ""
		return
	var next: Dictionary = _toast_queue.pop_front()
	_toast_title = str(next.get("title", ""))
	_toast_sub = str(next.get("detail", ""))
	_toast_t = TOAST_DUR
	queue_redraw()


func set_tutorial(on: bool, text: String = "") -> void:
	_tutorial_on = on
	if text != "":
		_tutorial_label.text = text
		_tutorial_label.add_theme_font_size_override("font_size", 26 if text.length() > 22 else 46)


func set_hint(text: String) -> void:
	_hint_text = text
	if text != "":
		_hint_label.text = text


func _process(delta: float) -> void:
	var reduced := UiTokens.reduced_motion()
	if not reduced:
		_t += delta
	_score_pop = 0.0 if reduced else maxf(0.0, _score_pop - delta * 4.2)
	if _score_pop > 0.0:
		var s := 1.0 + 0.16 * sin(_score_pop * PI) * _score_pop
		_score_value.scale = Vector2(s, s)
		_score_value.modulate = Color(1, 1, 1, 1).lerp(UiTokens.ACCENT_SUNSET, _score_pop * 0.5)
	else:
		_score_value.scale = Vector2.ONE
		_score_value.modulate = Color(1, 1, 1, 1)
	if _tutorial_on:
		var pulse := 0.92 if reduced else (0.84 + 0.16 * sin(_t * 3.0))
		_tutorial_label.modulate.a = move_toward(_tutorial_label.modulate.a, pulse, delta * 5.0)
		_tutorial_label.position.y = (size.y - safe_bottom - 176) + (0.0 if reduced else sin(_t * 2.2) * 2.5)
	else:
		_tutorial_label.modulate.a = move_toward(_tutorial_label.modulate.a, 0.0, delta * 6.0)
	if _hint_text != "":
		_hint_label.modulate.a = move_toward(_hint_label.modulate.a, 0.88, delta * 4.0)
	else:
		_hint_label.modulate.a = move_toward(_hint_label.modulate.a, 0.0, delta * 5.0)
	var need_redraw := false
	if _banner_t > 0.0:
		_banner_t = maxf(0.0, _banner_t - delta)
		need_redraw = true
	if _toast_t > 0.0:
		_toast_t = maxf(0.0, _toast_t - delta)
		need_redraw = true
		if _toast_t <= 0.0:
			_pop_next_toast()
	if need_redraw:
		queue_redraw()


func _draw() -> void:
	# Subtle top atmospheric scrim for crisp HUD contrast over bright dawn/noon and dark night skies.
	var scrim_h := safe_top + 116.0
	var top_col := Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.44)
	var zero_col := Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.0)
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, scrim_h), Vector2(0, scrim_h)]),
		PackedColorArray([top_col, top_col, zero_col, zero_col]))
	if _banner_t > 0.0 and _banner_text != "":
		_draw_banner()
	if _toast_t > 0.0 and _toast_title != "":
		_draw_toast()


func _draw_banner() -> void:
	var k := 1.0 - _banner_t / _banner_dur
	var alpha_in := smoothstep(0.0, 0.14, k)
	var alpha_out := 1.0 - smoothstep(0.68, 1.0, k)
	var alpha := alpha_in * alpha_out
	# Springy pop-in scale.
	var pop := 1.0 + 0.22 * exp(-k * 14.0) * cos(k * 26.0)
	var scale_mul := lerpf(0.7, 1.0, smoothstep(0.0, 0.2, k)) * pop
	var cx := size.x * 0.5
	var cy := safe_top + 178.0
	var font: FontVariation = Typo.display(760.0, 130.0, 20.0, 1.0)
	var fs := 64
	var col := Pal.AMBER
	var glow := Pal.AMBER
	match _banner_kind:
		0:
			col = Pal.CREAM.lerp(Pal.AMBER, 0.45)
			fs = 66
		1:
			col = Pal.AMBER
			fs = 56
		2:
			col = Pal.CREAM
			fs = 54
		_:
			col = Pal.AMBER
	var text := _banner_text
	var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * scale_mul)).x
	# Soft dark ribbon behind the text for legibility over bright rooftops.
	var ribbon_w := minf(size.x - 60.0, text_w + 132.0)
	var ribbon_h := 84.0 * scale_mul
	var ribbon := Rect2(cx - ribbon_w * 0.5, cy - ribbon_h * 0.5, ribbon_w, ribbon_h)
	UiDraw.round_rect(self, ribbon, int(ribbon_h * 0.5), Pal.with_alpha(Pal.DEEP_NAVY, 0.58 * alpha), Pal.with_alpha(Pal.AMBER, 0.5 * alpha), 2)
	# Decorative side lines and diamonds.
	var line_y := cy
	var half_span := ribbon_w * 0.5 - 28.0
	var inner := minf(text_w * 0.5 + 26.0, half_span - 30.0)
	draw_line(Vector2(cx - half_span, line_y), Vector2(cx - inner, line_y), Pal.with_alpha(Pal.AMBER, 0.6 * alpha), 2.0, true)
	draw_line(Vector2(cx + inner, line_y), Vector2(cx + half_span, line_y), Pal.with_alpha(Pal.AMBER, 0.6 * alpha), 2.0, true)
	UiDraw.diamond(self, Vector2(cx - half_span, line_y), 4.5, Pal.with_alpha(Pal.AMBER, alpha))
	UiDraw.diamond(self, Vector2(cx + half_span, line_y), 4.5, Pal.with_alpha(Pal.AMBER, alpha))
	# Text with a warm halo.
	var base_y := cy + (font.get_ascent(int(fs * scale_mul)) - font.get_descent(int(fs * scale_mul))) * 0.5 * 1.0
	var x0 := cx - 400.0
	draw_string_outline(font, Vector2(x0, base_y), text, HORIZONTAL_ALIGNMENT_CENTER, 800, int(fs * scale_mul), 14, Pal.with_alpha(glow, 0.16 * alpha))
	draw_string_outline(font, Vector2(x0, base_y), text, HORIZONTAL_ALIGNMENT_CENTER, 800, int(fs * scale_mul), 7, Pal.with_alpha(Pal.DEEP_NAVY, 0.75 * alpha))
	draw_string(font, Vector2(x0, base_y), text, HORIZONTAL_ALIGNMENT_CENTER, 800, int(fs * scale_mul), Pal.with_alpha(col, alpha))
	# A few tiny sparkles for perfect feedback.
	if _banner_kind == 0 or _banner_kind == 1:
		for i in 5:
			var sx := cx + sin(float(i) * 2.2 + 0.7) * (ribbon_w * 0.5 - 26.0)
			var sy := cy + cos(float(i) * 1.9) * (ribbon_h * 0.46)
			var tw := 0.5 + 0.5 * sin(_t * 9.0 + float(i) * 1.7)
			UiDraw.sparkle(self, Vector2(sx, sy), 7.0 * (0.6 + 0.5 * tw) * scale_mul, Pal.with_alpha(Pal.CREAM, 0.85 * alpha * tw))


func _draw_toast() -> void:
	var k := 1.0 - _toast_t / TOAST_DUR
	var alpha_in := smoothstep(0.0, 0.12, k)
	var alpha_out := 1.0 - smoothstep(0.84, 1.0, k)
	var alpha := alpha_in * alpha_out
	var slide := (1.0 - alpha_in) * -28.0
	var w := minf(size.x - 56.0, 520.0)
	var h := 74.0 if not _toast_sub.is_empty() else 54.0
	var rect := Rect2((size.x - w) * 0.5, safe_top + 10.0 + slide, w, h)
	UiDraw.round_rect(self, rect, 22, Pal.with_alpha(Pal.DEEP_NAVY, 0.92 * alpha), Pal.with_alpha(Pal.AMBER, 0.75 * alpha), 2)
	UiDraw.star(self, Vector2(rect.position.x + 30.0, rect.get_center().y), 11.0, Pal.with_alpha(Pal.AMBER, alpha))
	var f_title := Typo.ui_semibold()
	var f_sub := Typo.ui_regular()
	if _toast_sub.is_empty():
		draw_string(f_title, Vector2(rect.position.x + 54.0, rect.get_center().y + 8.0), _toast_title, HORIZONTAL_ALIGNMENT_LEFT, w - 72.0, 22, Pal.with_alpha(Pal.CREAM, alpha))
	else:
		draw_string(f_title, Vector2(rect.position.x + 54.0, rect.position.y + 32.0), _toast_title, HORIZONTAL_ALIGNMENT_LEFT, w - 72.0, 22, Pal.with_alpha(Pal.AMBER, alpha))
		draw_string(f_sub, Vector2(rect.position.x + 54.0, rect.position.y + 58.0), _toast_sub, HORIZONTAL_ALIGNMENT_LEFT, w - 72.0, 18, Pal.with_alpha(Pal.CREAM, 0.88 * alpha))
