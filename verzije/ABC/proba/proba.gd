extends Control
## Only the isolated demo uses this screen. All three trials share the same HUD.
const Trial := preload("res://ritam.gd")
const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
var game := Trial.new()
var sky := Backdrop.new()
var skyline := Horizon.new()
var scenery := JourneyScenery.new()
var ambience := JourneyAmbience.new()
var hud := Hud.new()
var panel := Control.new()
var modes: Array[SoftButton] = []
var level_button: SoftButton
var guide_button: SoftButton
var retry_button: SoftButton
var sound: SoftButton
var level := 1
var hints := true
var muted := false
var user_gesture := false
var paused := false
var last_state := -1

func _ready() -> void:
	Loc.set_language("bs", false)
	add_child(sky)
	sky.add_child(skyline)
	sky.add_child(scenery)
	add_child(game)
	add_child(ambience)
	ambience.z_index = 1500
	add_child(hud)
	hud.z_index = 2000
	hud.safe_top = 28
	hud.set_pause_enabled(false)
	hud._best_label.hide()
	game.score_changed.connect(func(value: int, _best: int): hud.set_score(value,game.index > 0))
	game.progress_changed.connect(func(jumps: int, _total: int, count: int): hud.journey.update_run(jumps,game.score.score,count,game.score.best_streak))
	game.perfect_feedback.connect(_perfect)
	add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.z_index = 2100
	panel.draw.connect(_draw_controls)
	for title in ["A   Sada", "B   Ritam", "C   Visine"]:
		modes.append(_button(title, _choose.bind(modes.size())))
	level_button = _button("", _next)
	guide_button = _button("", _toggle_guide)
	retry_button = _button("Ponovi", _retry)
	sound = _button("", _toggle_sound)
	sound.font_size = 22
	sound.sound = ""
	resized.connect(_layout)
	_choose(1)
	_layout()

func _button(title: String, fn: Callable) -> SoftButton:
	var b := SoftButton.new()
	b.text = title
	b.kind = SoftButton.Kind.SECONDARY
	b.custom_minimum_size = Vector2(30,30)
	b.font_size = 26
	panel.add_child(b)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(fn)
	return b

func _layout() -> void:
	var w := size.x
	var h := size.y
	for row in 2:
		for j in 3:
			var b: SoftButton = modes[j] if row == 0 else [level_button,guide_button,retry_button][j]
			b.position = Vector2(22 + (w - 44) / 3.0 * j,h - 175 + row * 80.0)
			b.size = Vector2((w - 44) / 3.0, 80)
	sound.position = Vector2(w-153,26)
	sound.size = Vector2(132,76)
	game.set_view_size(size)
	hud.refresh_layout()

func _choose(n: int) -> void:
	if paused:
		_set_pause(false)
	hud.reset()
	game.begin(level,n)
	hud.set_journey(game.journey_level)
	sky.set_city("sarajevo")
	sky.set_sky_fade(true)
	sky.set_pan(Vector2.ZERO)
	var atm := game.journey_atmosphere()
	sky.set_atmosphere(atm)
	scenery.landmark = atm.landmark
	scenery.tint = atm.skyline_grade
	skyline.modulate = atm.skyline_grade
	ambience.configure(atm)
	game.decor_horizon_top = Backdrop.DECOR_HORIZON - Backdrop.DECOR_BAND
	game.decor_horizon_solid = Backdrop.DECOR_HORIZON + Backdrop.DECOR_BAND
	if game.city_ground() != null:
		game.city_ground().set_horizon(game.decor_horizon_top, game.decor_horizon_solid)
	for i in 3:
		modes[i].kind = SoftButton.Kind.PRIMARY if i == n else SoftButton.Kind.SECONDARY
		modes[i].queue_redraw()
	level_button.text = "Nivo %d / 5" % level
	last_state = -1
	_labels()

func _labels() -> void:
	guide_button.text = "Sakrij cilj" if hints else "Pokaži cilj"
	sound.text = "Bez zvuka" if muted else "Zvuk"
	retry_button.kind = SoftButton.Kind.PRIMARY if game.finished_at > 0.0 else SoftButton.Kind.SECONDARY
	retry_button.queue_redraw()
	panel.queue_redraw()

func _toggle_sound() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0,muted)
	_labels()

func _next() -> void:
	level = level % 5 + 1
	_retry()

func _toggle_guide() -> void:
	hints = not hints
	_labels()

func _retry() -> void:
	_choose(game.variant)

func _perfect(streak: int, bonus: int) -> void:
	var word := Loc.t("feedback.perfect")
	if bonus > 0:
		hud.show_banner("%s ×3   +%d" % [word, bonus],2)
	elif streak >= 2:
		hud.show_banner(Loc.t("feedback.combo",[streak]),1)
	else:
		hud.show_banner(word,0)

func _set_pause(value: bool) -> void:
	paused = value
	game.set_paused(value)
	panel.queue_redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready() and game.is_running():
		_set_pause(true)
	elif what in [NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready() and paused:
		_set_pause(false)

func _input(ev: InputEvent) -> void:
	if not ev.is_pressed():
		return
	if not user_gesture and (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventScreenTouch):
		user_gesture = true
		Audio.notify_user_gesture()
	if not ev is InputEventKey or ev.echo:
		return
	match ev.keycode:
		KEY_A: _choose(0)
		KEY_B: _choose(1)
		KEY_C: _choose(2)
		KEY_R: _retry()
		KEY_G: _toggle_guide()
		KEY_M: _toggle_sound()
		KEY_N: _next()
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
			level = ev.keycode - KEY_0
			_retry()
		_: return
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if game.is_running():
		sky.set_pan(game.camera_pan())
	if last_state != game.state:
		_labels()
		last_state = game.state
	panel.queue_redraw()

func _line(txt: String, y: float, fs: int, color: Color = Pal.CREAM, strong: bool = false) -> void:
	var font := Typo.ui_semibold() if strong else Typo.ui_medium()
	panel.draw_string(font,Vector2(0,y+Typo.baseline(font,fs,0)),txt,HORIZONTAL_ALIGNMENT_CENTER,size.x,fs,color)

func _draw_controls() -> void:
	var w := size.x
	var y := size.y-283.0
	UiDraw.round_rect(panel, Rect2(-2,y,w+4,320),34,Pal.with_alpha(Pal.DEEP_NAVY,0.955),Pal.with_alpha(Pal.AMBER,0.36),2)
	if paused:
		_line("Pauza",y+52,29,Pal.CREAM,true)
		return
	if game.finished_at > 0.0:
		var title := "Nivo završen!"
		match game._failure_reason:
			"too_short": title = "Prekratko. Drži malo duže."
			"too_far": title = "Predaleko. Pusti malo ranije."
			"missed_edge": title = "Na ivici! Ciljaj bliže sredini."
		_line(title,y+31,28,Pal.AMBER,true)
		var note := "Povezani skokovi %d" % game.chained if game.variant > 0 else "Propušteni pritisci %d" % game.ignored
		var time := ("%.2f" % game.finished_at).replace(".",",")
		_line("%d / %d   ·   %s s   ·   %s" % [game.index,game._total_jumps(),time,note],y+72,23)
		return
	var data := game.guide()
	if data.is_empty():
		_line("Još samo doskok…",y+50,26,Pal.CREAM,true)
		return
	var hint := "Pritisni i drži. Pusti u zlatnom polju." if hints else "Drži pa pusti za skok."
	var flying := game.state == Game.State.AIRBORNE
	var blocked := game.variant == 0 and game.state in [Game.State.LANDING, Game.State.PERFECT, Game.State.AIRBORNE]
	if blocked:
		hint = "Sačekaj doskok i kraj animacije."
	elif game.variant == 0 and game.input.is_held() and game.state == Game.State.IDLE:
		hint = "Prerano. Pusti pa pritisni ponovo."
	elif game.buffered:
		hint = "Skok spreman za doskok."
	elif flying and not game.preparing:
		hint = "Već možeš držati za sljedeći skok."
	elif data.cost > 0.001:
		hint = "Viši krov   ·   drži malo duže"
	elif data.cost < -0.001:
		hint = "Niži krov   ·   pusti malo ranije"
	elif game.preparing or game.transferred:
		hint = "Puniš sljedeći skok."
	elif game.state == Game.State.CHARGING:
		hint = "Pusti u zlatnom polju." if hints else "Pusti za skok."
	elif game.index > 0 and game.variant > 0:
		hint = "Možeš pritisnuti i u letu."
	_line(hint,y+35,26,Pal.CREAM,true)
	var bx := 49.0
	var bw := w-2*bx
	var by := y+76.0
	var bounds: PackedFloat32Array = data.bounds
	UiDraw.round_rect(panel,Rect2(bx,by-8,bw,16),8,Pal.TWILIGHT)
	if hints and not blocked:
		UiDraw.round_rect(panel,Rect2(bx + bw*bounds[0],by-8,bw*(bounds[4]-bounds[0]),16),8,Pal.LAVENDER)
		UiDraw.round_rect(panel,Rect2(bx + bw*bounds[1],by-12,bw*(bounds[3]-bounds[1]),24),7,Pal.AMBER)
		UiDraw.diamond(panel,Vector2(bx + bw*bounds[2],by),6,Pal.MIDNIGHT)
	var px: float = bx + bw*data.amount
	if data.amount > 0:
		panel.draw_line(Vector2(bx,by),Vector2(px,by),Pal.CREAM,4,true)
	if not blocked:
		panel.draw_circle(Vector2(px,by),13,Pal.DEEP_NAVY)
		panel.draw_circle(Vector2(px,by),9,Pal.CREAM)
