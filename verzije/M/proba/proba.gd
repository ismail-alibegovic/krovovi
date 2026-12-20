extends Control
## U trku. Three input styles, one six-stage journey.
const Trial := preload("res://trka.gd")
const Treat := preload("res://ribica.gd")
const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
var game := Trial.new()
var sky := Backdrop.new()
var skyline := Horizon.new()
var street := preload("res://sokak.gd").new()
var district := preload("res://mahala_vidik.gd").new()
var scenery := JourneyScenery.new()
var ambience := JourneyAmbience.new()
var hud := Hud.new()
var panel := Control.new()
var pause_button: SoftButton
var lesson_button: SoftButton
var style_buttons: Array[SoftButton] = []
var style_callback: JavaScriptObject
var level_callback: JavaScriptObject
var browser_window: JavaScriptObject
var menu_buttons: Array[SoftButton] = []
var level_buttons: Array[SoftButton] = []
var retry_button: SoftButton
var continue_button: SoftButton
var change_button: SoftButton
var restart_button: SoftButton
var sound: SoftButton
var play_button: SoftButton
var menu := false
var lost_focus := false
var anchor := Vector2.ZERO
var clock := 0.0
var pickup_t := 9.0
var pickup_from := Vector2.ZERO
var level := 1
var muted := false
var user_gesture := false
var last_state := -1

func _ready() -> void:
	Loc.set_language("bs", false)
	add_child(sky)
	sky.add_child(skyline)
	sky.add_child(scenery)
	add_child(game)
	add_child(district)
	district.z_index = 4
	add_child(street)
	street.z_index = 5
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
	pause_button = _button("",_menu)
	pause_button.kind = SoftButton.Kind.ICON
	pause_button.icon_name = "pause"
	lesson_button = _button("Igra",_lesson)
	lesson_button.font_size = 22
	retry_button = _button("Ponovi",_retry)
	retry_button.kind = SoftButton.Kind.PRIMARY
	play_button = _button("",_advance)
	continue_button = _button("Nastavi",_menu)
	continue_button.kind = SoftButton.Kind.PRIMARY
	change_button = _button("",_lesson)
	restart_button = _button("Ponovi nivo",_retry)
	sound = _button("",_toggle_sound)
	sound.sound = ""
	for i in 6:
		level_buttons.append(_button(str(i+1),_set_level.bind(i+1)))
	menu_buttons = [continue_button,change_button,restart_button,sound]
	menu_buttons.append_array(level_buttons)
	for i in 3:
		var b := _button(Trial.STYLE_NAMES[i],_set_style.bind(i))
		b.font_size = 25
		style_buttons.append(b)
	resized.connect(_layout)
	if OS.has_feature("web"):
		browser_window = JavaScriptBridge.get_interface("window")
		if browser_window != null and browser_window.krovovi != null:
			level_callback = JavaScriptBridge.create_callback(_web_level)
			browser_window.krovovi.onChoose = level_callback
			style_callback = JavaScriptBridge.create_callback(_web_style)
			browser_window.krovovi.onStyle = style_callback
	_choose(Trial.PROGRESSIVE)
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
	anchor = size*0.5
	pause_button.position = Vector2(w-112,24)
	pause_button.size = Vector2(82,82)
	lesson_button.position = Vector2(w-168,108)
	lesson_button.size = Vector2(148,69)
	for i in 6:
		level_buttons[i].position = anchor+Vector2(-258+86*i,-132)
		level_buttons[i].size = Vector2(86,81)
	restart_button.position = anchor+Vector2(-258,-32)
	sound.position = anchor+Vector2(0,-32)
	restart_button.size = Vector2(258,85)
	sound.size = restart_button.size
	change_button.position = anchor+Vector2(-258,60)
	change_button.size = Vector2(516,88)
	continue_button.position = anchor+Vector2(-258,154)
	continue_button.size = change_button.size
	retry_button.position = Vector2(w*0.5-262,h-160)
	retry_button.size = Vector2(251,96)
	play_button.position = Vector2(w*0.5-4,h-160)
	play_button.size = Vector2(266,96)
	_position_styles()
	game.set_view_size(size)
	district.configure(size,level)
	street.configure(size,level)
	hud.refresh_layout()

func _choose(n: int) -> void:
	menu = false
	game.set_paused(false)
	hud.reset()
	game.begin(level,n)
	district.configure(size,level)
	street.configure(size,level)
	district.follow(game.camera.focus)
	street.follow(game.camera.focus)
	if browser_window != null and browser_window.krovovi != null:
		browser_window.krovovi.current(level, n==Trial.LESSON, game.style)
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
	last_state = -1
	_labels()

func _position_styles() -> void:
	for i in 3:
		var b := style_buttons[i]
		b.position = Vector2(anchor.x-265+177*i,anchor.y-273 if menu else 183.0)
		b.size = Vector2(176,80)

func _set_style(i: int) -> void:
	if i<0 or i>2: return
	game.training = false
	game.style = i as Trial.Style
	_choose(Trial.PROGRESSIVE)

func _web_style(args: Array) -> void:
	if args.size()==1: _set_style(int(args[0]))

func _labels() -> void:
	var practice := game.variant==Trial.LESSON
	var ended := game.finished_at > 0 or (practice and game.tutorial==4)
	for b in menu_buttons: b.visible = menu
	_position_styles()
	for i in 3:
		var b := style_buttons[i]
		b.visible = menu or (not practice and not game.started and not ended)
		b.kind = SoftButton.Kind.PRIMARY if i==game.style and not practice else SoftButton.Kind.SECONDARY
		b.queue_redraw()
	for i in 6:
		level_buttons[i].kind = SoftButton.Kind.PRIMARY if i+1==level else SoftButton.Kind.SECONDARY
		level_buttons[i].queue_redraw()
	lesson_button.text = "Igra" if practice or game.training else "Vježba"
	change_button.text = "Povratak u igru" if practice else "Vježba skokova"
	restart_button.text = "Ponovi vježbu" if practice else "Ponovi nivo"
	sound.text = "Vrati zvuk" if muted else "Utišaj"
	retry_button.visible = ended and not menu
	play_button.visible = retry_button.visible
	var reached := game.index == game._total_jumps() and not practice
	play_button.text = "U igru" if practice else (("Prvi nivo" if level==6 else "Idući nivo") if reached else "Vježba")
	retry_button.kind = SoftButton.Kind.SECONDARY if reached or practice else SoftButton.Kind.PRIMARY
	play_button.kind = SoftButton.Kind.PRIMARY if reached or practice else SoftButton.Kind.SECONDARY
	if game.training:
		change_button.text = "Povratak u igru"
		play_button.text = "U igru"
	retry_button.queue_redraw()
	play_button.queue_redraw()
	pause_button.icon_name = "close" if menu else "pause"
	lesson_button.visible = (practice or game.training) and not menu and not ended and not game.can_save()
	pause_button.visible = not game.can_save() or menu
	panel.queue_redraw()

func _web_level(args: Array) -> void:
	if args.size()==1 and int(args[0]) in range(1,7):
		_set_level(int(args[0]))

func _retry() -> void:
	_choose(game.variant)

func _lesson() -> void:
	if game.runner():
		game.training = not game.training
		_retry()
		return
	_choose(Trial.PROGRESSIVE if game.variant==Trial.LESSON else Trial.LESSON)

func _advance() -> void:
	if game.training:
		_lesson()
		return
	if game.variant == Trial.LESSON or game.index < game._total_jumps():
		_lesson()
	else:
		_set_level(level%6+1)

func _set_level(i: int) -> void:
	game.training = false
	level=i
	_choose(Trial.PROGRESSIVE)

func _menu() -> void:
	menu=not menu
	game.set_paused(menu or lost_focus)
	_labels()

func _toggle_sound() -> void:
	muted=not muted
	AudioServer.set_bus_mute(0,muted)
	_labels()

func _caught(_count: int, point: Vector2) -> void:
	pickup_t = 0.0
	pickup_from = game.camera.world_to_view(point) - Vector2(0,45)
	hud.show_banner("Ribica!  %d / 3" % game.pack if game.pack < 3 else ("Sve četiri!" if game.pack == 4 else "Večera je tu!"),1)

func _delivery(_coat: String) -> void:
	hud.show_banner("Hvala!",0)

func _perfect(streak: int, bonus: int) -> void:
	var word := Loc.t("feedback.perfect")
	if game.variant==Trial.LESSON:
		hud.show_banner("Odličan skok!" if game.tutorial==4 else "Dva krova!",1)
	elif bonus > 0 and game.ready_to_dash:
		hud.show_banner("Zlatni zalet!",2)
	elif game._shot.get("kind","")=="dash":
		hud.show_banner("Dva krova!",1)
	elif game._shot.get("bonus",false):
		hud.show_banner("Ulov s ruba!",1)
	elif bonus > 0:
		hud.show_banner("%s ×3   +%d" % [word, bonus],2)
	elif streak >= 2:
		hud.show_banner("Još jedan za zalet!" if game.index+3<=game._total_jumps() else "Savršeno ×2",1)
	else:
		hud.show_banner(word,0)

func _notification(what: int) -> void:
	if not is_node_ready(): return
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		lost_focus=true
		game.set_paused(true)
	elif what in [NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_IN] and lost_focus:
		lost_focus=false
		game.set_paused(menu)

func _input(ev: InputEvent) -> void:
	if not ev.is_pressed():
		return
	if not user_gesture and (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventScreenTouch):
		user_gesture = true
		Audio.notify_user_gesture()
	if not ev is InputEventKey or ev.echo:
		return
	match ev.keycode:
		KEY_ESCAPE,KEY_P: _menu()
		KEY_A: _set_style(0)
		KEY_S: _set_style(1)
		KEY_D: _set_style(2)
		KEY_V: _lesson()
		KEY_R: _retry()
		KEY_M: _toggle_sound()
		KEY_N: _set_level(level%6+1)
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _set_level(ev.keycode-KEY_0)
		KEY_ENTER:
			if menu: _menu()
			elif play_button.visible and play_button.kind==SoftButton.Kind.PRIMARY: _advance()
			elif retry_button.visible: _retry()
		_: return
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not menu and not lost_focus:
		clock += _delta
		pickup_t += _delta
	if game.is_running():
		sky.set_pan(game.camera_pan())
		district.follow(game.camera.focus)
		street.follow(game.camera.focus)
	if last_state != game.state or (game.started and not menu and style_buttons[0].visible):
		_labels()
		last_state = game.state
	panel.queue_redraw()

func _line(txt: String, y: float, fs: int, color: Color = Pal.CREAM, strong: bool = false) -> void:
	var font := Typo.ui_semibold() if strong else Typo.ui_medium()
	panel.draw_string(font,Vector2(0,y+Typo.baseline(font,fs,0)),txt,HORIZONTAL_ALIGNMENT_CENTER,size.x,fs,color)

func _draw_controls() -> void:
	_hunt_interface(size.y)
	if menu:
		panel.draw_rect(Rect2(Vector2.ZERO,size),Pal.with_alpha(Pal.DEEP_NAVY,0.66))
		UiDraw.round_rect(panel,Rect2(anchor-Vector2(294,435),Vector2(588,710)),38,Pal.DEEP_NAVY,Pal.with_alpha(Pal.AMBER,0.58),2)
		var status := "Vježba" if game.variant==Trial.LESSON else "Nivo %d   ·   %s" % [level,Trial.STYLE_NAMES[game.style]]
		_line(status,anchor.y-385,35,Pal.CREAM,true)
		_line("Tri savršena skoka pokreću zalet.",anchor.y-335,23,GOLD,true)
		_line("Izbor načina ili nivoa pokreće novi pokušaj.",anchor.y-298,21,Pal.LAVENDER)
		_line("Izaberi nivo",anchor.y-157,22,Pal.LAVENDER)
		for n in 6:
			if game.golden_paws.has(n+1):
				UiDraw.paw(panel,level_buttons[n].position+Vector2(43,84),11,GOLD)
	elif game.can_save():
		_rescue()
	elif game.finished_at>0 or (game.variant==Trial.LESSON and game.tutorial==4):
		_result()
	else:
		_scene()

func _result() -> void:
	var y := size.y-295
	UiDraw.round_rect(panel,Rect2(size.x*0.5-300,y,600,265),38,Pal.with_alpha(Pal.DEEP_NAVY,0.94),Pal.with_alpha(Pal.CREAM,0.28),2)
	var title := "Pokušaj ponovo"
	var note := "Skoči bliže zlatnoj oznaci." if game.runner() else "Drži malo duže da pređeš razmak."
	if game.variant==Trial.LESSON and game.tutorial==4:
		title="Vježba završena!"
		note="Tri savršena doskoka pokreću zalet."
	elif game.training and game.index==game._total_jumps():
		title="Vježba završena!"
		note="Sada pokušaj u punoj brzini."
	elif game._solved:
		title=game.kitten_name()+" je s tobom!"
		if game.gold_run():
			title="Zlatna šapa!"
			note="Ribice  %d / 4    ·    Najbolji niz  %d    ·    Šape  %d / 6" % [game.pack,game.score.best_streak,game.golden_paws.size()]
			UiDraw.paw(panel,Vector2(size.x*0.5-170,y+49),21,GOLD)
			UiDraw.paw(panel,Vector2(size.x*0.5+170,y+49),21,GOLD)
		else:
			note="Za zlatnu šapu spoji i 3 savršena doskoka."
	elif game.index==game._total_jumps():
		title="Na vrhu kule!" if level==6 else "Stigli ste!"
		note="Za mače skupi 3 od 4 ribice." if game.pack==0 else "Nedostaju još dvije ribice."
		if game.pack==2: note="Za mače ti treba još jedna ribica."
	elif game.runner() and game.slipped:
		title="Izmakao ti je krov"
		note="Dodirni ekran dok su šape na zlatu."
	elif game._failure_reason=="too_far":
		title="Predug skok"
		note="Skoči malo ranije." if game.runner() else "Pusti malo ranije na ovom skoku."
	elif game._failure_reason=="missed_edge":
		title="Izmakla se ivica"
		note="Već si iskoristio šapu." if game.paw_used else "Dodirni čim mačka uhvati ivicu."
	else:
		title="Između krovova"
	_line(title,y+48,36,Pal.AMBER,true)
	_line(note,y+103,23)
	
func _hunt_interface(bottom: float) -> void:
	var cx := size.x*0.5
	var total := game._total_jumps()
	_line(("Vježba" if game.variant==Trial.LESSON else game.journey_level.title()),40.0,27,Pal.CREAM,true)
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
	if game.pack == 4:
		UiDraw.sparkle(panel,Vector2(cx+150,104),9.0,Pal.AMBER)
	if pickup_t < 0.52:
		var t := smoothstep(0.0,0.52,pickup_t)
		var to := Vector2(cx+35+47*mini(2,game.pack-1),121)
		var p := pickup_from.lerp(to,t)+Vector2(-82*sin(PI*t),0.0)
		panel.draw_circle(p,26,Pal.with_alpha(Pal.DEEP_NAVY,0.78))
		Treat.draw(panel,p,1.12,Treat.MINT,true)
	if game.state==Game.State.AIRBORNE and game._shot.get("bonus",false):
		var source := game.target_for(game.index,game._flight_from)
		var f := smoothstep(0.12,0.9,(game._flight_t-game.last_launch_hold)/game._drop_time if game.dropping else game._flight_t/game._flight_time)
		var pos := _view(source.point,game._flight_to_elevation)-Vector2(0,48)
		var to := _view(game._landing_ground,game._flight_to_elevation)-Vector2(0,23)
		var icon := pos.lerp(to,f)-Vector2(0,65*sin(PI*f))
		panel.draw_circle(icon,24,INK,true,-1,true)
		Treat.draw(panel,icon,0.96,Treat.MINT,true)
	if game._span == 2 and game.state == Game.State.AIRBORNE and game._shot.get("magnet",false):
		var t := smoothstep(0.48,0.97,game._flight_t/game._flight_time)
		var source := game.target_for(game.index+1,game._flight_from)
		var start := _view(source.point,game._flight_to_elevation)-Vector2(0,47)
		var end := game.camera.world_to_view(game.cat.position)-Vector2(0,30)
		var loc := start.lerp(end,t)-Vector2(0,40*sin(PI*t))
		var fade := 1.0-smoothstep(0.66,0.91,t)
		if fade>0.02:
			panel.draw_circle(loc,(22.0-7*t)*fade,Treat.DEEP,true,-1,true)
			Treat.draw(panel,loc,(0.9-t*0.3)*fade,Treat.MINT,true)
	if game._span == 2 and game.state == Game.State.AIRBORNE and game.fish_targets.has(game.index+1):
		# Draw the skipped treat travelling up to meet the cat. Credit it only
		# on a safe landing, through the same counter as a regular pickup.
		var u := smoothstep(0.06,0.65,game._flight_t/game._flight_time)
		if u < 1.0:
			var origin := game.target_for(game.index,game._flight_from)
			var start := game.camera.world_to_view(Iso.project(origin.point,game._roof(game.index+1).geometry.elevation))
			var stop := game.camera.world_to_view(game.cat.position)-Vector2(0,23)
			var icon := (start-Vector2(0,49)).lerp(stop,u)+Vector2(32.0,-46.0)*sin(u*PI)
			var scale_f := (1.0-0.5*u)*(1.0-smoothstep(0.66,0.93,u))
			if icon.y > 220 and icon.y < bottom-25 and scale_f>0.02:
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

func _abilities() -> void:
	panel.draw_string(Typo.ui_medium(),Vector2(21,41),"BODOVI",HORIZONTAL_ALIGNMENT_CENTER,148,19,Pal.AMBER)
	var font_size := 40+roundi(5*hud._score_pop)
	panel.draw_string(Typo.ui_semibold(),Vector2(21,83),str(game.score.score),HORIZONTAL_ALIGNMENT_CENTER,148,font_size,Pal.CREAM)
	if game.variant!=Trial.LESSON and not game.training:
		panel.draw_string(Typo.ui_semibold(),Vector2(size.x-144,147),"%d / 6" % level,HORIZONTAL_ALIGNMENT_CENTER,144,24,Pal.CREAM)
	var gold := Pal.AMBER if game.ready_to_dash else Pal.LAVENDER
	for j in 3:
		UiDraw.diamond(panel,Vector2(65+j*30,113),9,Pal.AMBER if game.ready_to_dash or game.score.streak>j else Pal.with_alpha(gold,0.44))
	UiDraw.paw(panel,Vector2(73,149),15,Pal.LAVENDER if game.paw_used else Treat.MINT)
	panel.draw_string(Typo.ui_semibold(),Vector2(98,157),"×0" if game.paw_used else "×1",HORIZONTAL_ALIGNMENT_LEFT,46,21,Pal.CREAM)

const GOLD := Color("FFD47A")
const WHITE := Color("FFF6DC")
const RED := Color("FF9B84")
const INK := Color("111D34")
const HILLS := preload("res://visine.gd")

func _view(p: Vector2,z: float) -> Vector2:
	return game.camera.world_to_view(Iso.project(p,z))

func _ring(c: Vector2,rx: float,ry: float,col: Color,width: float=2.5) -> void:
	panel.draw_set_transform(c,0.0,Vector2(1.0,ry/rx))
	panel.draw_arc(Vector2.ZERO,rx,0,TAU,52,col,width,true)
	panel.draw_set_transform(Vector2.ZERO)

func _label_at(c: Vector2, txt: String, col: Color, symbol: String="", solid: bool=false) -> void:
	var f := Typo.ui_semibold()
	var fs := 26
	var iw := 43 if symbol!="" else 0
	var width := f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+46+iw
	var loc := c.clamp(Vector2(width*0.5+15,222),Vector2(size.x-width*0.5-15,size.y-75))
	var box := Rect2(loc-Vector2(width*0.5,33),Vector2(width,66))
	var bg := col if solid else Pal.with_alpha(INK,0.95)
	var fg := INK if solid else col
	UiDraw.round_rect(panel,box.grow(4),36,Pal.with_alpha(INK,0.27))
	UiDraw.round_rect(panel,box,32,bg,col,2)
	if symbol!="":
		var pin := Vector2(box.position.x+35,loc.y)
		if symbol=="up":
			for k in 2:
				var pt := pin+Vector2(0,9-13*k-4*sin(clock*6))
				panel.draw_polyline(PackedVector2Array([pt+Vector2(-11,5),pt+Vector2(0,-5),pt+Vector2(11,5)]),fg,5,true)
		elif symbol=="paw":
			UiDraw.paw(panel,pin,16,fg)
		elif symbol=="fish":
			Treat.draw(panel,pin,0.84,fg)
		elif symbol=="tap":
			panel.draw_circle(pin,7.0,fg,true,-1,true)
			panel.draw_arc(pin,12+9*fmod(clock*1.65,1.0),0.0,TAU,32,Pal.with_alpha(fg,1.0-fmod(clock*1.65,1.0)),3,true)
		else:
			UiDraw.sparkle(panel,pin,15,fg)
	panel.draw_string(f,Vector2(box.position.x+iw,loc.y+Typo.baseline(f,fs,0)),txt,HORIZONTAL_ALIGNMENT_CENTER,width-iw,fs,fg)

func _target(c: Vector2,progress: float,lit: bool) -> void:
	var rad := 29.0+2.5*sin(clock*4.6)
	var outer := 33.0+35.0*(1.0-progress)
	if lit:
		for i in 3:
			panel.draw_circle(c,39+13*i,Pal.with_alpha(GOLD,0.12),true,-1,true)
		for i in 7:
			var a := TAU*i/7.0+clock*1.7
			UiDraw.sparkle(panel,c+Vector2(cos(a)*47,sin(a)*27),6.0+2.0*cos(a*3),WHITE)
	_ring(c,rad+2,rad*0.47,Pal.with_alpha(INK,0.8),7)
	_ring(c,rad,rad*0.47,GOLD,5)
	if not lit:
		_ring(c,outer,outer*0.47,Pal.with_alpha(WHITE,0.38+progress*0.53),3)
		UiDraw.sparkle(panel,c,14,INK)
		UiDraw.sparkle(panel,c,11,GOLD)

func _paw_marker(pt: Vector2,col: Color,hit: bool) -> void:
	var r := 22.0 if hit else 18.0
	panel.draw_circle(pt,r+7,Pal.with_alpha(col,0.24),true,-1,true)
	panel.draw_circle(pt,r+3,INK,true,-1,true)
	panel.draw_circle(pt,r,col if hit else INK,true,-1,true)
	panel.draw_arc(pt,r,0,TAU,36,col,2.7,true)
	UiDraw.paw(panel,pt,r*0.8,INK if hit else col)

func _crest(p: Dictionary,shot: Dictionary) -> float:
	var arc: Vector4=shot.arc
	var ground: Vector2 = p.origin.lerp(shot.end,arc.x/arc.y)
	return _view(ground,arc.z).y

func _dots(p: Dictionary,shot: Dictionary,col: Color) -> void:
	var a: RooftopGeometry = p.a
	var arc: Vector4 = shot.arc
	var origin: Vector2 = p.origin
	var dest: Vector2 = shot.end
	var count := clampi(roundi(origin.distance_to(dest)*2.4+6),8,31)
	for i in range(1,count):
		var k := (i+fmod(clock*2.4,1.0))/float(count)
		if k>0.965 or k<0.075: continue
		var pt := _view(origin.lerp(dest,k),HILLS.height(a.elevation,arc.x,k*arc.y))
		if pt.y<192 or pt.distance_to(game.camera.world_to_view(game.cat.position)-Vector2(0,37))<46: continue
		var dot := lerpf(2.5,5.5,k)
		panel.draw_circle(pt,dot+2,Pal.with_alpha(INK,0.55),true,-1,true)
		panel.draw_circle(pt,dot,col,true,-1,true)

func _fixed_goal(point: Vector2) -> void:
	# The landing target must stay identical at every strength.
	_ring(point,30,14,Pal.with_alpha(INK,0.85),8)
	_ring(point,30,14,GOLD,4)
	UiDraw.sparkle(panel,point,14,INK)
	UiDraw.sparkle(panel,point,11,GOLD)

func _partial(dots: PackedVector2Array, trailing: bool=false) -> void:
	var previous := Vector2(-999,-999)
	var body := game.camera.world_to_view(game.cat.position)-Vector2(0,37)*game.camera.zoom
	for i in dots.size():
		var p := game.camera.world_to_view(dots[i])
		if p.y<190 or p.distance_to(body)<34.0*game.camera.zoom or p.distance_to(previous)<7:
			continue
		var k := (i+1)/float(dots.size())
		var alpha := k*0.87 if trailing else 1.0-0.70*smoothstep(0.65,1.0,k)
		var r := lerpf(1.8,4.0,k) if trailing else lerpf(6.4,2.3,k*k)
		panel.draw_circle(p,r+2.3,Pal.with_alpha(INK,alpha*0.64),true,-1,true)
		panel.draw_circle(p,r,Pal.with_alpha(WHITE,alpha),true,-1,true)
		previous = p

func _pulse(cat: Vector2) -> void:
	var phase := game.pulse()
	var hot := phase=="gold" or phase=="fish"
	var col := Treat.MINT if phase=="fish" else GOLD
	var t := game.beat
	var strength := clampf(t,0.0,1.0)
	var radius := 61.0+62.0*(1.0-strength)
	var strength_alpha := clampf(0.34+t*0.55,0.34,1.0)
	if t>1.16 and not hot: strength_alpha*=0.33
	var centre := cat-Vector2(0,22*game.camera.zoom)
	for i in 10:
		var a := TAU*i/10.0+clock*1.7
		var offset := Vector2(cos(a)*radius,sin(a)*radius*0.50)
		var pt := centre+offset
		var r := (2.7+sin(clock*9+2*i))*(1.8 if hot else 1.0)
		panel.draw_circle(pt,3*r,Pal.with_alpha(col,0.10*strength_alpha),true,-1,true)
		UiDraw.sparkle(panel,pt,r*1.8,Pal.with_alpha(col,strength_alpha))
	if hot:
		_ring(cat,55,17,Pal.with_alpha(INK,0.88),8)
		_ring(cat,55,17,col,4)
		var badge := centre-Vector2(0,86)
		panel.draw_circle(badge,26,INK,true,-1,true)
		panel.draw_circle(badge,22,col,true,-1,true)
		if phase=="fish": Treat.draw(panel,badge,1.0,INK,true)
		else: UiDraw.sparkle(panel,badge,17,INK)

func _launch_sparks() -> void:
	if game._push_t>=0.35: return
	var t := game._push_t/0.35
	var origin := game.camera.world_to_view(game._push)
	for j in 8:
		var a := TAU*j/8.0
		var p := origin+Vector2(cos(a)*t*96,sin(a)*t*30-37*sin(PI*t))
		UiDraw.sparkle(panel,p,8*(1.0-t)+2,Pal.with_alpha(GOLD,1.0-t))
	_ring(origin,26+78*t,10+24*t,Pal.with_alpha(GOLD,0.9*(1.0-t)),5.0-3*t)

func _intro() -> void:
	var hint: Array
	if game.runner():
		hint = ["Dodirni za trk", "Na zlatu dodirni još jednom za skok."]
		if game.training: hint = ["Vježba · Dodirni za trk", "Mačka te čeka na zlatu."]
	elif game.live():
		hint = ["Drži za skok", "Pusti kad sjenka uđe u krug."]
	elif game.musical():
		hint = ["Prati iskre oko mačke", "Pusti kad bljesne zlatna zvijezda."]
	elif game.full_guide():
		hint = ["Prati luk", "Pusti kad šapa postane zlatna."]
	else:
		hint = ["Trag se skraćuje", "Procijeni gdje će mačka sletjeti."]
	UiDraw.round_rect(panel,Rect2(size.x*0.5-255,275,510,100),30,Pal.with_alpha(INK,0.86))
	_line(hint[0],306,28,GOLD,true)
	_line(hint[1],345,24,Treat.LIGHT)

func _wind() -> void:
	var points := game.stream
	if points.size()<4: return
	var z := game.camera.zoom
	var tint := GOLD if game.score.streak>0 else WHITE
	var fade := 1.0
	if game.dropping: fade = 1.0-smoothstep(0.0,0.15,game._flight_t-game.last_launch_hold)
	for i in range(1,points.size()-1):
		var t := float(i)/(points.size()-1)
		var a := game.camera.world_to_view(points[i-1])
		var b := game.camera.world_to_view(points[i])
		var opacity := fade*t*(0.53 if game.score.streak else 0.34)
		panel.draw_line(a,b,Pal.with_alpha(tint,opacity),z*(0.7+2.8*t),true)
		if i<points.size()-3 and i>3:
			panel.draw_line(a-Vector2(0,9*z),b-Vector2(0,9*z),Pal.with_alpha(WHITE,opacity*0.8),1.6*z,true)
		if game.score.streak and i%7==2:
			UiDraw.sparkle(panel,b+Vector2(0,12*z),5+2*t,Pal.with_alpha(GOLD,opacity+0.16))

func _flying_cat(p: Dictionary) -> void:
	# The shadow marks the cat's current position over a solid surface.
	# This view never draws the future path or the release classifier.
	var goal := _view(p.b.landing_center,p.b.elevation)
	_fixed_goal(goal)
	if not p.fish.is_empty():
		var fish := _view(p.fish.point,p.b.elevation)
		_ring(fish,19,9,INK,6)
		_ring(fish,19,9,Treat.MINT,3)
		Treat.draw(panel,fish,0.81,Treat.MINT,true)
	if game.shadow.amount>0.0:
		var pt := game.camera.world_to_view(game.shadow.position)
		_ring(pt,23*game.camera.zoom,10*game.camera.zoom,Pal.with_alpha(WHITE,0.48),2.2)
	if game.waiting:
		_label_at(Vector2(size.x*0.5,289),"Drži za nastavak",GOLD,"tap",true)

func _rescue() -> void:
	var pt := game.camera.world_to_view(game.cat.position)
	var hand := game.camera.world_to_view(game._grip)
	var k := clampf(1.0-game.state_time/game.save_time(),0.0,1.0)
	var col := Treat.MINT if k>0.35 else RED
	var pulse := fmod(clock*1.6,1.0)
	panel.draw_rect(Rect2(Vector2.ZERO,size),Pal.with_alpha(INK,0.14))
	panel.draw_circle(hand,31+17*pulse,Pal.with_alpha(col,0.20*(1.0-pulse)),true,-1,true)
	for i in [-7,7]: UiDraw.sparkle(panel,hand+Vector2(i,-2),8+2.5*sin(clock*24.0),WHITE)
	var mid := pt-Vector2(0,43)
	panel.draw_arc(mid,76,-PI*0.5,TAU-PI*0.5,72,Pal.with_alpha(INK,0.57),9,true)
	panel.draw_arc(mid,76,-PI*0.5,TAU*k-PI*0.5,72,col,7,true)
	var cue := "Pusti pa dodirni!" if game.input.is_held() else "Dodirni za spas!"
	_label_at(mid-Vector2(0,132),cue,col,"tap",true)

func _scene() -> void:
	var cat := game.camera.world_to_view(game.cat.position)
	var flying := game.state==Game.State.AIRBORNE
	var active := game.state==Game.State.CHARGING or game.preparing or game.buffered
	var lesson := game.variant==Trial.LESSON
	var p := game._charge_plan
	var exact := game.full_guide()
	_launch_sparks()
	if game.runner():
		if not flying and game.state in [Game.State.IDLE,Game.State.LANDING,Game.State.PERFECT] and game.index<game._total_jumps():
			_track()
		elif flying and game._flying_outcome=="grip" and not game.paw_used:
			_label_at(cat-Vector2(0,145),"Spremi se za spas",Treat.MINT,"paw")
		return
	if game.gliding or game.dropping: _wind()
	if game.gliding and not p.is_empty():
		_flying_cat(p)
		return
	if flying and not active and not exact and not game.live() and not game.musical():
		_partial(game.wake(),true)
	if flying and not active:
		if game._flying_outcome=="grip" and not game.paw_used:
			_label_at(cat-Vector2(0,145),"Spremi se za spas",Treat.MINT,"paw")
		elif game._span!=2 and not game._shot.get("bonus",false) and not game._flight_fish.is_empty() and game._flight_t < 0.69*game._flight_time:
			Treat.mark(panel,_view(game._flight_fish.point,game._flight_to_elevation),clock)
		return
	if p.is_empty():
		if flying and game._flying_outcome=="grip" and not game.paw_used:
			_label_at(cat-Vector2(0,145),"Pusti pa dodirni!" if game.input.is_held() else "Spremi se za spas",Treat.MINT,"paw")
		return
	var goal := _view(p.b.landing_center,p.b.elevation)
	var up := cat-Vector2(0,156)
	if lesson and game.tutorial < 2:
		if game.tutorial==0:
			_label_at(up,"Dodirni za mali skok",WHITE,"tap")
		else:
			var edge := _view(p.origin+p.dir*p.entry,p.b.elevation)
			_paw_marker(edge,Treat.MINT,true)
			_label_at(Vector2(up.x,minf(up.y,edge.y-105)),"Dodirni za skok do ivice",Treat.MINT,"tap")
		return
	if game.started and absf(up.y-goal.y)<105.0 and absf(up.x-goal.x)<356.0:
		up.y=goal.y-149.0
	if not flying and not active and game.score.streak>0 and not game.ready_to_dash and game.index+2<=game._total_jumps():
		# A tiny constellation follows the tail as the chain grows.
		for j in game.score.streak:
			var spark := cat+Vector2((-50-j*17)*game.cat.facing,-40+6*sin(clock*4+j*2))*game.camera.zoom
			UiDraw.sparkle(panel,spark,7+1.6*sin(clock*6+j),GOLD)
	# Partial tracks keep targets static and do not consult the predicted
	# outcome for any visual cue, even when the next jump is buffered.
	var shot := game.preview() if exact else {}
	var k: String = shot.get("kind","")
	var ideal := k=="perfect"
	var fish := k=="fish"
	if exact:
		if shot.is_empty(): return
		var progress := clampf(float(shot.d)/maxf(0.1,p.d-game.tuning.perfect_radius),0,1) if active else 0.0
		_target(goal,progress,ideal)
	else:
		_fixed_goal(goal)
	if not p.fish.is_empty() and not fish and not ideal and not (active and k=="grip"):
		var pt := _view(p.fish.point,p.b.elevation)
		Treat.mark(panel,pt,clock)
	if not active:
		if not game.started and not lesson:
			_intro()
		if lesson and game.tutorial==3:
			_label_at(up,"Drži do zlatne šape",GOLD,"paw")
		elif not game.started and level==1:
			_label_at(up,"Drži pa pusti",WHITE,"tap")
		elif game.last_landing=="STEP":
			var where := Vector2(up.x,minf(up.y,goal.y-144))
			if p.bonus: _label_at(where,"Pogodi centar za ribicu",GOLD,"fish")
			elif level==1: _label_at(where,"Drži za veći skok",WHITE,"paw")
		return
	if game.musical():
		_pulse(cat)
		return
	if not exact:
		_partial(game.sightline())
		if game.buffered:
			_label_at(goal-Vector2(0,140),"Skok je spreman",WHITE,"paw")
		return
	var col := WHITE
	if ideal: col=GOLD
	elif fish or k=="grip" and not game.paw_used: col=Treat.MINT
	elif k=="miss" or k=="grip": col=RED
	var end := _view(shot.end,shot.arc.w)
	_dots(p,shot,col)
	if game.buffered:
		_label_at(goal-Vector2(0,140),"Skok je spreman",WHITE,"paw")
		return
	if ideal or fish:
		_paw_marker(end,col,true)
		if not game.release_words(): return
		var cue := "Pusti!" if ideal else "Pusti za ribicu!"
		if ideal and p.bonus: cue="Pusti za oboje!"
		var msg := Vector2(goal.x,minf(goal.y-130,_crest(p,shot)-63))
		_label_at(msg,cue,col,"star" if ideal else "fish",true)
	elif k=="step":
		_ring(end,17,7,WHITE,3)
	elif k=="grip":
		_paw_marker(end,col,false)
		if not game.paw_used and game.release_words():
			_label_at(goal-Vector2(0,142),"Ivica",col,"paw")
	elif k=="miss":
		if shot.d>p.d and game.release_words():
			_label_at(goal-Vector2(0,133),"Predaleko",RED)
		elif shot.d>float(p.exit)+0.12:
			panel.draw_arc(end,12,0,TAU,24,RED,3,true)
	else:
		_paw_marker(end,WHITE,false)

func _track() -> void:
	var r := game.runway
	if r.is_empty(): return
	var start := _view(r.origin,r.a.elevation)
	var edge := _view(r.origin+r.dir*r.exit,r.a.elevation)
	var mark := start.lerp(edge,Trial.GOLD_AT)
	var hot := game.phase>=0.71 and game.phase<=0.91
	var dir := (edge-start).normalized()
	var across := Vector2(-signf(dir.x)*16.0,signf(dir.y)*11.0)
	if absf(dir.y)<0.08: across = Vector2(0,14)
	for i in 3:
		var a := start.lerp(edge,0.73+0.08*i)
		panel.draw_line(a-across,a+across,INK,9,true)
		panel.draw_line(a-across,a+across,WHITE if hot else GOLD,5,true)
	if hot:
		_ring(mark,31,14,WHITE,3)
		UiDraw.sparkle(panel,mark-Vector2(0,98),11,GOLD)
	if not r.fish.is_empty(): Treat.mark(panel,_view(r.b.landing_center,r.b.elevation),clock)
	if not game.started: _intro()
	elif game.training or (level==1 and game.index==0):
		_label_at(mark-Vector2(0,144),"Skoči!" if hot else "Na zlatu",GOLD,"tap",true)
