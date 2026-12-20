extends Control
## Only the isolated demo uses this screen. All three trials share the same HUD.
const Trial := preload("res://zalet.gd")
const Treat := preload("res://ribica.gd")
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
var clock := 0.0
var pickup_t := 9.0
var pickup_from := Vector2.ZERO
var level := 6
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
	game.caught.connect(_caught)
	game.delivered.connect(_delivery)
	game.rescued.connect(func(): hud.show_banner("Spašena!",1))
	add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.z_index = 2100
	panel.draw.connect(_draw_controls)
	for title in ["E   Ribice", "E+   Zalet", "Vježba"]:
		modes.append(_button(title, _choose.bind(modes.size()+4)))
	level_button = _button("", _next)
	guide_button = _button("", _toggle_guide)
	retry_button = _button("Ponovi", _retry)
	sound = _button("", _toggle_sound)
	sound.font_size = 22
	sound.sound = ""
	resized.connect(_layout)
	_choose(5)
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
	pickup_t = 9.0
	hud.set_journey(game.journey_level)
	hud.journey.visible = n < Trial.HUNT
	hud._score_caption.visible = n == Trial.HUNT
	hud._score_value.visible = n == Trial.HUNT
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
		modes[i].kind = SoftButton.Kind.PRIMARY if i+4 == n else SoftButton.Kind.SECONDARY
		modes[i].queue_redraw()
	level_button.text = "Nivo %d / 6" % level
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
	level = level % 6 + 1
	_retry()

func _toggle_guide() -> void:
	hints = not hints
	_labels()

func _retry() -> void:
	_choose(game.variant)

func _caught(_count: int, point: Vector2) -> void:
	pickup_t = 0.0
	pickup_from = game.camera.world_to_view(point) - Vector2(0,45)
	hud.show_banner("Ribica!  %d / 3" % game.pack if game.pack < 3 else ("Sve četiri!" if game.pack == 4 else "Večera je tu!"),1)

func _delivery(_coat: String) -> void:
	hud.show_banner("Hvala!",0)

func _perfect(streak: int, bonus: int) -> void:
	var word := Loc.t("feedback.perfect")
	if bonus > 0 and game.ready_to_dash:
		hud.show_banner("Mačji zalet!  +%d" % bonus,2)
	elif bonus > 0:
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
		KEY_Z: _choose(5)
		KEY_V: _choose(6)
		KEY_E: _choose(4)
		KEY_R: _retry()
		KEY_G: _toggle_guide()
		KEY_M: _toggle_sound()
		KEY_N: _next()
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
			level = ev.keycode - KEY_0
			_retry()
		_: return
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not paused:
		clock += _delta
		pickup_t += _delta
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
	if game.variant >= Trial.HUNT:
		_hunt_interface(y)
	UiDraw.round_rect(panel, Rect2(-2,y,w+4,320),34,Pal.with_alpha(Pal.DEEP_NAVY,0.955),Pal.with_alpha(Pal.AMBER,0.36),2)
	if paused:
		_line("Pauza",y+52,29,Pal.CREAM,true)
		return
	if game.can_save():
		_save_prompt(y)
		return
	if game.finished_at > 0.0:
		var title := "Nivo završen!"
		match game._failure_reason:
			"too_short": title = "Prekratko. Drži malo duže."
			"too_far": title = "Predaleko. Pusti malo ranije."
			"missed_edge": title = "Na ivici! Ciljaj bliže sredini."
		if game.variant == Trial.PRACTICE:
			if game.dashes > 0:
				title = "Uspjelo je!   ·   Šapa i zalet"
			elif not game.paw_used:
				title = "Pokušaj opet. Dodirni čim vidiš šapu."
			_line(title,y+31,28,Pal.AMBER,true)
			_line("Ponovi vježbu ili odaberi E+ za igru.",y+72,23)
			return
		if game.variant >= Trial.HUNT and game.index==game._total_jumps():
			if game._solved:
				_line("%s je s tobom!" % game.kitten_name(),y+30,29,Treat.MINT,true)
				_line("Idući put igraš s mačetom.   ·   Nahranjeno %d / 6" % game.trophies.size(),y+72,22)
			else:
				_line("Stigli ste!   ·   Ribice %d / 3" % game.pack,y+30,28,Pal.AMBER,true)
				_line("Za mače skupi tri ribice u jednom prolazu.",y+72,23)
			return
		_line(title,y+31,28,Pal.AMBER,true)
		var note := "Povezani skokovi %d" % game.chained
		if game.variant >= Trial.HUNT:
			note = "Ribice %d / 4" % game.pack
		var time := ("%.2f" % game.finished_at).replace(".",",")
		_line("%d / %d   ·   %s s   ·   %s" % [game.index,game._total_jumps(),time,note],y+72,23)
		return
	if game.variant == Trial.PRACTICE and game.index == 0:
		if game.state == Game.State.AIRBORNE:
			_line("Spremi se za još jedan dodir…",y+50,27,Pal.CREAM,true)
		else:
			_line("1   ·   Šapa",y+30,28,Pal.AMBER,true)
			_line("Kratko dodirni prizor za skok do ivice.",y+72,23)
		return
	var data := game.guide()
	if data.is_empty():
		_line("Još samo doskok…",y+50,26,Pal.CREAM,true)
		return
	var hint := "Pritisni i drži. Pusti u zlatnom polju." if hints else "Drži pa pusti za skok."
	var flying := game.state == Game.State.AIRBORNE
	var prey: Dictionary = data.get("fish",{})
	var active_fish := not prey.is_empty()
	var climb := "Uspon" if data.cost > 0.001 else ("Silazak" if data.cost < -0.001 else "Ravno")
	if game.buffered:
		hint = "Skok je spreman za doskok."
	elif active_fish and hints:
		hint = climb + "   ·   Pusti na ribici ili na rombu."
	elif active_fish:
		hint = climb + ("   ·   Ribica prije sredine" if prey.offset < 0 else "   ·   Ribica iza sredine")
	elif flying and not game.preparing:
		hint = "Već možeš držati za sljedeći skok."
	elif data.cost > 0.001:
		hint = "Uspon   ·   drži malo duže"
	elif data.cost < -0.001:
		hint = "Silazak   ·   pusti malo ranije"
	elif game.preparing or game.transferred:
		hint = "Puniš sljedeći skok."
	elif game.state == Game.State.CHARGING:
		hint = "Pusti u zlatnom polju." if hints else "Pusti za skok."
	elif game.index > 0:
		hint = "Možeš pritisnuti i u letu."
	if flying and not game.buffered and game.variant >= 3:
		hint = "Sljedeći skok   ·   " + climb.to_lower() + ("   ·   ribica" if active_fish else "")
	if data.has("dash") and not game.buffered:
		if game.variant == Trial.PRACTICE:
			hint = "2   ·   Drži duže i pusti na munji."
		elif data.skip_fish:
			hint = "Pusti na munji za zalet i ribicu."
		else:
			hint = "Pusti na munji da preskočiš krov."
	elif game.variant == Trial.PRACTICE and game.dashes > 0 and not game.buffered and not flying and game.state != Game.State.CHARGING:
		hint = "Uspjelo je! Nastavi ili probaj E+."
	elif game._span == 2 and flying:
		hint = "Mačji zalet!   ·   Već možeš držati."
	elif game.variant >= Trial.SPRINT and game.score.streak == 2 and game.index+3 <= game._total_jumps() and hints and not flying:
		hint = "Još jedan romb za zalet!"
	_line(hint,y+35,26,Pal.CREAM,true)
	var bx := 49.0
	var bw := w-2*bx
	var by := y+76.0
	var bounds: PackedFloat32Array = data.bounds
	UiDraw.round_rect(panel,Rect2(bx,by-8,bw,16),8,Pal.TWILIGHT)
	if hints:
		UiDraw.round_rect(panel,Rect2(bx + bw*bounds[0],by-8,bw*(bounds[4]-bounds[0]),16),8,Pal.LAVENDER)
		UiDraw.round_rect(panel,Rect2(bx + bw*bounds[1],by-12,bw*(bounds[3]-bounds[1]),24),7,Pal.AMBER)
		UiDraw.diamond(panel,Vector2(bx + bw*bounds[2],by),6,Pal.MIDNIGHT)
		if active_fish:
			var zone: PackedFloat32Array = prey.range
			UiDraw.round_rect(panel,Rect2(bx+bw*zone[0],by-13,bw*(zone[2]-zone[0]),26),7,Treat.MINT)
			Treat.draw(panel,Vector2(bx+bw*zone[1],by),minf(0.72,(zone[2]-zone[0])*bw/40.0),Pal.DEEP_NAVY)
	if data.has("dash"):
		var zone: PackedFloat32Array = data.dash
		var hot: bool = data.amount >= zone[0] and data.amount <= zone[2]
		var r := Rect2(bx+bw*zone[0],by-15,(zone[2]-zone[0])*bw,30)
		UiDraw.round_rect(panel,r.grow(4),10,Pal.with_alpha(Pal.AMBER,0.36+0.13*sin(clock*7)))
		UiDraw.round_rect(panel,r,8,Pal.CREAM if hot else Color("ffb041"))
		_bolt(r.get_center(),12,Pal.DEEP_NAVY)
		if hints and data.has("dash_fish") and game.variant != Trial.PRACTICE:
			var fish: PackedFloat32Array = data.dash_fish
			UiDraw.round_rect(panel,Rect2(bx+bw*fish[0],by-13,bw*(fish[2]-fish[0]),26),6,Treat.MINT)
			Treat.draw(panel,Vector2(bx+bw*fish[1],by),minf(0.72,(fish[2]-fish[0])*bw/40.0),Pal.DEEP_NAVY)
	var px: float = bx + bw*data.amount
	if data.amount > 0:
		panel.draw_line(Vector2(bx,by),Vector2(px,by),Pal.CREAM,4,true)
	panel.draw_circle(Vector2(px,by),13,Pal.DEEP_NAVY)
	panel.draw_circle(Vector2(px,by),9,Pal.CREAM)

func _hunt_interface(bottom: float) -> void:
	var cx := size.x*0.5
	var total := game._total_jumps()
	_line(game.journey_level.title(),40.0,27,Pal.CREAM,true)
	for i in total:
		var x := cx+(i-(total-1)*0.5)*19.0
		if i==game.index:
			panel.draw_arc(Vector2(x,71),5,0,TAU,20,Pal.CREAM,2.0,true)
		else:
			panel.draw_circle(Vector2(x,71),4.2 if i < game.index else 3,Pal.AMBER if i < game.index else Pal.with_alpha(Pal.CREAM,0.55),true,-1,true)
	var tray := Rect2(cx-171,87,342,68)
	UiDraw.round_rect(panel,tray,34,Pal.with_alpha(Pal.DEEP_NAVY,0.85),Pal.with_alpha(Pal.CREAM,0.27),2)
	var portrait := JourneyArt.cat_pose(game.kitten_coat(),"portrait")
	panel.draw_circle(Vector2(cx-136,121),27,Pal.AMBER,true,-1,true)
	panel.draw_texture_rect(portrait,Rect2(cx-163,94,54,54),false)
	panel.draw_string(Typo.ui_semibold(),Vector2(cx-100,129),game.kitten_name(),HORIZONTAL_ALIGNMENT_CENTER,108,23,Pal.CREAM)
	for j in 3:
		var pt := Vector2(cx+35+47*j,121)
		var full := game.pack > j
		Treat.draw(panel,pt,1.05,Treat.MINT if full else Pal.LAVENDER,full)
	if game.variant >= Trial.SPRINT:
		_abilities()
	if not game.started:
		var training := game.variant == Trial.PRACTICE
		var first := "Uhvati ivicu pa preskoči krov." if training else "Donesi mačetu 3 od 4 ribice."
		var two := game.variant >= Trial.SPRINT
		UiDraw.round_rect(panel,Rect2(cx-248,172,496,(88 if training else 122) if two else 49),25,Pal.with_alpha(Pal.DEEP_NAVY,0.77))
		_line(first,196,24,Treat.LIGHT,true)
		if two:
			_line("Na znak šape dodirni još jednom." if training else "Tri romba zaredom daju zalet.",232,22,Pal.AMBER,true)
			if not training:
				_line("Na ivici brzo dodirni za spas.",265,22,Pal.CREAM,true)
	if game.pack == 4:
		UiDraw.sparkle(panel,Vector2(cx+150,104),9.0,Pal.AMBER)
	if pickup_t < 0.52:
		var t := smoothstep(0.0,0.52,pickup_t)
		var to := Vector2(cx+35+47*mini(2,game.pack-1),121)
		var p := pickup_from.lerp(to,t)+Vector2(-82*sin(PI*t),0.0)
		panel.draw_circle(p,26,Pal.with_alpha(Pal.DEEP_NAVY,0.78))
		Treat.draw(panel,p,1.12,Treat.MINT,true)
	if game.state not in [Game.State.TEETER,Game.State.FALLING] and game.index<total:
		var fish := game._flight_fish if game.state == Game.State.AIRBORNE else game.target_for(game.index,game.current_ground)
		if not fish.is_empty() and not (game.variant == Trial.PRACTICE and game.index == 0):
			var center := game.camera.world_to_view(Iso.project(fish.point,game._next_roof().elevation))
			if center.y > 215 and center.y<bottom-4 and (game.state != Game.State.AIRBORNE or game._flight_t < 0.77*game._flight_time):
				Treat.mark(panel,center,clock)
	if game._span == 2 and game.state == Game.State.AIRBORNE and game.fish_targets.has(game.index+1):
		# Draw the skipped treat travelling up to meet the cat. Credit it only
		# on a safe landing, through the same counter as a regular pickup.
		var u := smoothstep(0.06,0.65,game._flight_t/game._flight_time)
		if u < 1.0:
			var origin := game.target_for(game.index,game._flight_from)
			var start := game.camera.world_to_view(Iso.project(origin.point,game._roof(game.index+1).geometry.elevation))
			var stop := game.camera.world_to_view(game.cat.position)-Vector2(0,23)
			var icon := (start-Vector2(0,49)).lerp(stop,u)+Vector2(32.0,-46.0)*sin(u*PI)
			var scale_f := 1.0-0.5*u
			if icon.y > 220 and icon.y < bottom-25:
				panel.draw_circle(icon,25.0*scale_f,Treat.DEEP,true,-1,true)
				Treat.draw(panel,icon,scale_f,Treat.MINT,true)
	if game.kitten != null and game.kitten.visible:
		var pos := game.camera.world_to_view(game.kitten.position)
		var icon := pos - Vector2(0,90*game.camera.zoom+7+3*sin(clock*5.0))
		if game._solved:
			Treat.heart(panel,icon,1.1+0.15*sin(clock*5.0), Color("f18978"))
		elif game.index+1>=total:
			panel.draw_circle(icon,23.0,Pal.DEEP_NAVY)
			Treat.draw(panel,icon,0.88,Treat.MINT,true)

func _bolt(at: Vector2, r: float, col: Color) -> void:
	var outline := PackedVector2Array()
	for pt: Vector2 in [Vector2(0.48,-1),Vector2(-0.78,0.12),Vector2(-0.08,0.12),Vector2(-0.45,1),Vector2(0.8,-0.18),Vector2(0.11,-0.18)]:
		outline.append(at+pt*r)
	panel.draw_colored_polygon(outline,col)

func _abilities() -> void:
	panel.draw_string(Typo.ui_medium(),Vector2(21,41),"BODOVI",HORIZONTAL_ALIGNMENT_CENTER,148,19,Pal.AMBER)
	var font_size := 40+roundi(5*hud._score_pop)
	panel.draw_string(Typo.ui_semibold(),Vector2(21,83),str(game.score.score),HORIZONTAL_ALIGNMENT_CENTER,148,font_size,Pal.CREAM)
	var left := Vector2(95,121)
	var right := Vector2(size.x-95,121)
	var dark := Pal.with_alpha(Pal.DEEP_NAVY,0.83)
	var dim := Pal.with_alpha(Pal.LAVENDER,0.63)
	var power := game.ready_to_dash or game._span == 2
	UiDraw.round_rect(panel,Rect2(left-Vector2(69,26),Vector2(138,52)),26,dark)
	_bolt(left-Vector2(41,0),16,Pal.AMBER if power else Pal.CREAM)
	for i in 3:
		UiDraw.diamond(panel,left+Vector2(-9+25*i,0),8.5,Pal.AMBER if power or i<game.score.streak else dim)
	UiDraw.round_rect(panel,Rect2(right-Vector2(52,26),Vector2(104,52)),26,dark)
	var col := dim if game.paw_used else Treat.MINT
	UiDraw.paw(panel,right-Vector2(21,0),17,col)
	panel.draw_string(Typo.ui_semibold(),right+Vector2(4,9),"×0" if game.paw_used else "×1",HORIZONTAL_ALIGNMENT_LEFT,48,24,col)

func _save_prompt(y: float) -> void:
	var remaining := clampf(1.0-game.state_time/game.save_time(),0.0,1.0)
	var pt := game.camera.world_to_view(game.cat.position)
	pt.y = clampf(pt.y-146,280,y-54)
	pt.x = clampf(pt.x,166,size.x-166)
	var col := Treat.MINT if remaining>0.37 else Pal.AMBER
	var paws := game.camera.world_to_view(game._grip)
	panel.draw_circle(paws,19+4*sin(clock*23),Pal.with_alpha(col,0.23),true,-1,true)
	for offset in [-6,6]:
		UiDraw.sparkle(panel,paws+Vector2(offset,0),6+1.8*sin(clock*20),col)
	UiDraw.round_rect(panel,Rect2(pt-Vector2(151,36),Vector2(302,72)),35,Pal.DEEP_NAVY,col,3)
	UiDraw.paw(panel,pt-Vector2(112,0),20,col)
	panel.draw_arc(pt-Vector2(112,0),27,-PI*0.5,TAU*remaining-PI*0.5,48,col,4,true)
	panel.draw_string(Typo.ui_semibold(),pt+Vector2(-77,10),"Dodirni odmah!",HORIZONTAL_ALIGNMENT_CENTER,208,26,col)
	_line("Pusti pa odmah dodirni!" if game.input.is_held() else "Dodirni za spas!",y+34,30,col,true)
	UiDraw.round_rect(panel,Rect2(49,y+67,size.x-98,15),7,Pal.TWILIGHT)
	UiDraw.round_rect(panel,Rect2(49,y+67,maxf(15,(size.x-98)*remaining),15),7,col)
