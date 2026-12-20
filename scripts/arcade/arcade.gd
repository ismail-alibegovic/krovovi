extends Node2D
const Run := preload("res://scripts/arcade/run.gd")
const Runner := preload("res://scripts/arcade/runner.gd")
const FAR := preload("res://assets/art/skylines/sarajevo_far.png")
const NEAR := preload("res://assets/art/skylines/sarajevo_near.png")
const FONT := preload("res://assets/fonts/Poppins-Medium.ttf")
const TITLE := preload("res://assets/fonts/Fraunces-Variable.ttf")
const INK := Color("15213b")
const GOLD := Color("ffcd74")
const LIGHT := Color("fff1d9")
const MINT := Color("7df3db")
const MODES := ["Parkour","Slingshot","Reflex"]
const INVITE := ["Dodirni za skok","Povuci pa pusti","Dodirni za odraz"]
const HELP := ["U zraku dodirni opet za dupli skok.","Povuci ulijevo i dolje kao praćku.","Drži lijevu ili desnu stranu ekrana."]
var run: Run
var cat := Runner.new()
var height := 1280.0
var camera := Vector2.ZERO
var paused := false
var finger := -1
var origin := Vector2.ZERO
var point := Vector2.ZERO
var records := [0,0,0]
var particles: Array[Dictionary] = []
var climb := 0.0
var elapsed := 0.0
var web_callback: JavaScriptObject

func _ready() -> void:
	add_child(cat)
	cat.scale = Vector2.ONE*1.34
	reset(0)
	if OS.has_feature("web"):
		web_callback = JavaScriptBridge.create_callback(_select_mode)
		JavaScriptBridge.get_interface("window").selectArcade = web_callback

func _select_mode(args:Array) -> void:
	if args.size()==1 and int(args[0]) in range(3): reset(int(args[0]))

func reset(which:int) -> void:
	run = Run.new(which)
	run.effect.connect(_effect)
	particles.clear()
	paused = false
	cat.process_mode = Node.PROCESS_MODE_INHERIT
	finger = -1
	camera = Vector2.ZERO
	climb = 0.0
	cat.facing = 1
	if OS.has_feature("web"):
		var w := JavaScriptBridge.get_interface("window")
		if w.arcadeMode!=null: w.arcadeMode(which)

func _effect(kind:String,p:Vector2) -> void:
	var sounds := {"jump":"takeoff","land":"landing","grip":"teeter","fish":"perfect","drop":"fall"}
	Audio.play_sfx(sounds[kind],0.04,-6.0,1+minf(0.3,run.combo*0.03))
	for j in 7:
		particles.append({"p":p,"v":Vector2(125*cos(j*2.4),-55-j*24),"life":0.4,"kind":kind})
	if kind=="land" and run.checkpoint%3==1:
		for j in 5:
			particles.append({"p":p+Vector2(j*21,-15),"v":Vector2(160+j*40,-170-j*34),"life":1.05,"kind":"bird"})

func _pause() -> void:
	paused = not paused
	cat.visible = not paused and not run.done
	finger = -1
	run.steering = 0
	cat.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	queue_redraw()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and run!=null and run.active and not run.done and not paused:
		_pause()

func _input(ev:InputEvent) -> void:
	if ev is InputEventKey:
		if not ev.pressed or ev.echo: return
		Audio.notify_user_gesture()
		match ev.keycode:
			KEY_1,KEY_2,KEY_3: reset(ev.keycode-KEY_1)
			KEY_ESCAPE,KEY_P:
				if not run.done: _pause()
			KEY_R: reset(run.mode)
			KEY_SPACE,KEY_ENTER:
				if paused: _pause()
				elif run.done: reset(run.mode)
				elif run.mode==1: run.sling(Vector2(-118,165))
				else: run.tap()
		return
	if ev is InputEventScreenTouch:
		pointer(ev.index,ev.position/scale.x,ev.pressed,ev.canceled)
	elif ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		pointer(-2,ev.position/scale.x,ev.pressed,false)
	elif (ev is InputEventScreenDrag and ev.index==finger) or (ev is InputEventMouseMotion and finger==-2):
		point = ev.position/scale.x

func pointer(id:int,p:Vector2,down:bool,cancel:bool) -> void:
	if not down:
		if id!=finger: return
		finger = -1
		run.steering = 0
		if not cancel and run.mode==1 and not paused: run.sling(p-origin)
		return
	if finger!=-1: return
	Audio.notify_user_gesture()
	if not run.done and p.y<110 and p.x>610:
		_pause()
		return
	if p.y>=114 and p.y<201:
		reset(clampi(int((p.x-30)/220),0,2))
		return
	if paused:
		_pause()
		return
	if run.done:
		reset(run.mode)
		return
	finger = id
	origin = p
	point = p
	if run.mode!=1: run.tap()

func _process(delta:float) -> void:
	var view := get_viewport_rect().size
	scale = Vector2.ONE*(view.x/720.0)
	height = view.y/scale.x
	if paused:
		queue_redraw()
		return
	elapsed += delta
	if run.mode==2:
		run.steering = signf(point.x-360) if finger!=-1 else Input.get_axis("ui_left","ui_right")
		if run.steering!=0 and not run.active: run.start()
	run.advance(delta)
	records[run.mode] = maxi(records[run.mode],run.score)
	var offset := height*(0.69 if run.mode==2 else 0.59)
	camera.x = 0.0 if run.mode==2 else maxf(0,run.pos.x-175)
	camera.y = -offset
	if run.mode==2:
		climb = move_toward(climb,run.roofs[run.checkpoint].position.y,delta*535)
		camera.y += climb
	for part in particles:
		part.life -= delta
		part.p += part.v*delta
		if part.kind!="bird": part.v.y += 490*delta
	while not particles.is_empty() and particles[0].life<=0: particles.pop_front()
	cat.visible = not run.done and not paused
	cat.position = run.pos-camera
	cat.hanging = run.grip>=0
	cat.sliding = run.floor_id>=0 and run.slope(run.floor_id)>0
	cat.running = run.active and run.mode==0 and run.floor_id>=0 and not cat.sliding
	cat.pace = run.pos.x*0.052
	cat.rotation = 0
	if run.velocity.x!=0: cat.facing = signf(run.velocity.x)
	if cat.hanging:
		cat.set_state(Cat.State.TEETER)
		cat.rotation = 0.42
	elif run.floor_id<0:
		cat.set_state(Cat.State.AIRBORNE)
		cat.flight_progress = clampf(0.5+run.velocity.y/1800,0,1)
		cat.rotation = cat.facing*clampf(run.velocity.y/2900,-0.29,0.3)
	elif cat.sliding or (finger!=-1 and run.mode==1):
		cat.set_state(Cat.State.CHARGING)
		cat.set_charge(0.82)
	else:
		cat.set_state(Cat.State.IDLE)
		if cat.running: cat.position.y -= absf(sin(cat.pace))*5
	queue_redraw()

func rect(x:float,y:float,w:float,h:float,c:Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)

func pill(x:float,y:float,w:float,h:float,c:Color) -> void:
	draw_line(Vector2(x+h/2,y+h/2),Vector2(x+w-h/2,y+h/2),c,h)
	for a in [x+h/2,x+w-h/2]: draw_circle(Vector2(a,y+h/2),h/2,c,true,-1,true)

func label(s:String,x:float,y:float,sz:int,color:Color=LIGHT,title:bool=false) -> void:
	var f:Font = TITLE if title else FONT
	var width := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	draw_string(f,Vector2(x-width/2,y+sz*0.34),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,color)

func sky() -> void:
	for j in 160:
		var k := j/160.0
		var c := Color("202e54").lerp(Color("f5a678"),smoothstep(0,0.52,k))
		c = c.lerp(INK,smoothstep(0.46,0.81,k))
		rect(0,k*height,720,height/160+1,c)
	for j in 49:
		draw_circle(Vector2(fposmod(j*274.7+sin(j*4.12)*79-camera.x*0.012,720),223+fmod(j*137.7,0.22*height)),1+j%2,Color(1,0.9,0.72,0.45))
	var sun := Vector2(514,height*0.39)
	for j in range(8,0,-1): draw_circle(sun,86+j*13,Color(1,0.79,0.52,0.04))
	draw_circle(sun,87,Color("ffe1a3"))
	for j in 2:
		var x := -fposmod(300+camera.x*(0.09+j*0.1),1600)
		for offset in [0,1600]:
			draw_texture(FAR if j==0 else NEAR,Vector2(x+offset,height*0.58-312))
	for j in 15:
		var x := fposmod(j*117.0-camera.x*0.29,1755)-150
		var y := height*0.63+sin(j*14.25)*50
		rect(x,y,120,height-y,Color("34344c") if j%2 else Color("2f3047"))
		for row in 6:
			for col in 4:
				if (j*9+row*3+col*17)%7<3: rect(x+12+col*27,y+18+row*39,10,17,Color("916860"))

func roof(i:int) -> void:
	var r := run.roofs[i]
	var start := r.position-camera
	if run.mode==2 and start.y<310: return
	var w := r.size.x
	var tilt := run.slope(i)
	if start.x>760 or start.x+w< -35 or start.y< -40 or start.y>height+25: return
	draw_set_transform_matrix(Transform2D(Vector2(1,tilt),Vector2.DOWN,start))
	if run.mode!=2:
		rect(7,18,w-14,height,Color("502f3e"))
		rect(9,26,w-18,height,Color("955447") if i%2 else Color("80505a"))
		rect(10,41,w-20,26,Color("603848"))
		for row in 6:
			for j in range(1,int(w/61)):
				var x := j*61.0-25
				var y := 88+row*105.0
				rect(x-5,y-5,38,64,INK)
				rect(x,y,28,52,Color("ffc177") if (j+row+i)%3 else Color("434263"))
				rect(x+12,y,4,52,INK)
				rect(x,y+22,30,5,INK)
				rect(x-9,y+56,46,7,Color("e6a46c"))
	rect(-3,2,w+6,41,INK)
	rect(0,0,w,30,Color("ac4938"))
	for j in range(0,int(w)-12,16):
		rect(j+1,0,12,24,Color("d86b46"))
		rect(j+2,2,4,20,Color("eb8b51"))
	rect(0,-3,w,6,Color("ffcd89"))
	if run.chimney(i):
		rect(w/2-22,-50,44,50,Color("713949"))
		rect(w/2-29,-55,58,12,MINT)
		label("↑",w/2,-82,31,MINT)
	if run.hazard(i):
		for j in 3:
			var x := j*16
			draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+8,-26),Vector2(x+16,0)]),Color("ff6551"))
	draw_set_transform(Vector2.ZERO)
	if i>0 and not run.taken.has(i):
		var p := run.treat(i)-camera+Vector2(0,4*sin(elapsed*5+i))
		draw_circle(p,23,Color(0.05,0.13,0.24,0.8))
		draw_circle(p,22,MINT,false,2,true)
		draw_set_transform(p,0,Vector2(1,0.62))
		draw_circle(Vector2(3,0),11,MINT)
		draw_colored_polygon(PackedVector2Array([Vector2(-4,0),Vector2(-14,-12),Vector2(-14,12)]),MINT)
		draw_circle(Vector2(7,-3),2,INK)
		draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if run==null: return
	sky()
	for i in range(maxi(0,run.checkpoint-5),mini(run.roofs.size(),run.checkpoint+9)): roof(i)
	for part in particles:
		if part.life<=0: continue
		var p:Vector2 = part.p-camera
		if part.kind=="bird":
			var wing := 12*sin(elapsed*28+p.x*0.02)
			for sign_x in [-1,1]: draw_line(p,p+Vector2(sign_x*15,wing),INK,4,true)
		else: draw_circle(p,part.life*9,MINT if part.kind=="fish" else GOLD)
	if run.mode==1 and finger!=-1:
		var pull := point-origin
		draw_line(origin,point,LIGHT,4,true)
		draw_circle(origin,17,GOLD,false,4,true)
		draw_circle(point,13,GOLD)
		var v := run.aim(pull)
		if run.floor_id>=0:
			for i in range(1,12):
				var t := i*0.038
				draw_circle(cat.position+v*t+Vector2(0,0.5*Run.G*t*t),6-i*0.3,LIGHT)
	if run.mode==2:
		for j in 2:
			var x := 174+j*372
			pill(x-116,height-151,232,92,INK if run.steering!=j*2-1 else Color("a65a48"))
			label("LIJEVO" if j==0 else "DESNO",x,height-107,26,GOLD)
	if not run.active and finger==-1 and not paused:
		var y := height*0.79 if run.mode!=2 else height*0.74
		pill(47,y,626,129,INK)
		label(INVITE[run.mode],360,y+41,38,GOLD,true)
		label(HELP[run.mode],360,y+89,24)
	elif run.mode!=2 and run.active:
		var text := "Dodirni za spas!" if run.grip>=0 else run.flash
		if run.queue!=Vector2.ZERO: text="Skok spreman"
		if (run.flash_time>0 or run.queue!=Vector2.ZERO) and not text.is_empty():
			pill(185,height*0.75,350,68,INK)
			label(text,360,height*0.75+33,29,GOLD)
		elif run.mode==0:
			pill(203,height*0.8-32,314,64,INK)
			label("Dupli skok" if run.extra else "Skok iskorišten",360,height*0.8,25,MINT if run.extra else LIGHT)
		elif run.floor_id<0:
			pill(146,height*0.82-32,428,64,INK)
			label("Pripremi idući skok u zraku",360,height*0.82,24)
	elif run.mode==2 and run.flash_time>0:
		pill(242,216,236,65,INK)
		label(run.flash,360,247,25,GOLD)
	if paused or run.done:
		rect(0,0,720,height,Color(0.06,0.1,0.2,0.76))
		var y := height*0.48
		label("Pauza" if paused else "%d bodova" % run.score,360,y-90,67,GOLD,true)
		label("Krovovi  %d     Ribice  %d     Niz  %d" % [run.checkpoint,run.fish,run.best],360,y+6,27)
		pill(152,y+76,416,90,GOLD)
		label("Nastavi" if paused else "Ponovi",360,y+120,32,INK)
	label("%02d s" % ceili(run.time),90,62,34,GOLD,true)
	label("%d" % run.score,332,58,52,LIGHT,true)
	label("Rekord  %d" % records[run.mode],508,61,23,LIGHT)
	pill(609,23,88,76,INK)
	for j in 2: rect(640+18*j,46,8,30,GOLD)
	for j in 3:
		var hot := j==run.mode
		pill(33+220*j,121,214,72,GOLD if hot else INK)
		label(MODES[j],140+220*j,156,27,INK if hot else LIGHT)
	rect(37,207,646,4,INK)
	rect(37,207,646*run.time/Run.ROUND_TIME,4,GOLD)
