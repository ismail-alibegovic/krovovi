extends RefCounted
## World positions refer to paw contact. Simulation uses fixed 1/120 s ticks.
enum Mode { PARKOUR, SLINGSHOT, REFLEX }
const G := 2350.0
const STEP := 1.0/120.0
const ROUND_TIME := 30.0
var mode: int
var roofs: Array[Rect2] = []
var pos: Vector2
var velocity := Vector2.ZERO
var active := false
var done := false
var time := ROUND_TIME
var score := 0
var combo := 0
var fish := 0
var saves := 0
var drops := 0
var floor_id := 0
var best := 0
var extra := true
var grip := -1
var grip_time := 0.0
var queue := Vector2.ZERO
var steering := 0.0
var checkpoint := 0
var taken := {}
var flash := ""
var flash_time := 0.0
var clock := 0.0
var bank := 0.0
var grace := 0.0
var last_jump := -1.0
var spring := -1
signal effect(kind: String, point: Vector2)

func _init(which: int) -> void:
	mode = which
	roofs.append(Rect2(240,0,240,34) if mode==Mode.REFLEX else Rect2(-120,0,420,40))
	pos = Vector2(360 if mode==Mode.REFLEX else 170,0)
	for i in range(1,100):
		var prev: Rect2 = roofs.back()
		if mode==Mode.REFLEX:
			var cx: float = [360,475,300,190,420,545,345,165,350,510][i%10]
			var w := maxf(136,228-i*3)
			roofs.append(Rect2(cx-w/2,-i*151,w,38))
		else:
			var width: float = [244,280,225,256,202,278,232][i%7]
			var gap: float = [125,94,143,112,165,132,105][i%7]
			var y: float = [0,-28,21,-53,6,-18,38][i%7]
			if mode==Mode.SLINGSHOT:
				width -= 38
				gap += 40
			if mode==Mode.PARKOUR and i%9==5: y = -165
			roofs.append(Rect2(prev.end.x+gap,y,width,40))

func start() -> void:
	active = true
	if mode==Mode.REFLEX: launch(Vector2(0,-1030))

func launch(v: Vector2) -> void:
	velocity = v
	floor_id = -1
	grace = 0.0
	last_jump = clock
	effect.emit("jump",pos)

func say(word:String) -> void:
	flash = word
	flash_time = 0.52

func tap() -> void:
	if done: return
	if not active: start()
	if mode!=Mode.PARKOUR: return
	if grip>=0:
		var wall := roofs[grip]
		pos = wall.position + Vector2(6,0)
		var id := grip
		grip = -1
		saves += 1
		land_on(id)
		launch(Vector2(speed(),-752))
		say("Odraz sa zida!")
	elif floor_id>=0 or grace>0:
		extra = true
		launch(Vector2(speed(),-795))
	elif extra and clock-last_jump>0.085:
		extra = false
		launch(Vector2(speed(),-723))
		say("Dupli skok!")

func aim(pull:Vector2) -> Vector2:
	var v := (-pull*4.65).limit_length(1350)
	v.x = clampf(v.x,110,1000)
	v.y = clampf(v.y,-1120,-280)
	return v

func sling(pull:Vector2) -> void:
	if done or pull.length()<21: return
	var v := aim(pull)
	if not active: start()
	if floor_id>=0: launch(v)
	else: queue = v

func speed() -> float:
	return 528.0 + minf(155.0,combo*16.0+clock*2.0)

func slope(i:int) -> float:
	return 0.19 if mode==Mode.PARKOUR and i%6==2 else 0.0

func top(i:int,x:float) -> float:
	var r := roofs[i]
	return r.position.y+slope(i)*clampf(x-r.position.x,0,r.size.x)

func chimney(i:int) -> bool:
	return mode==Mode.PARKOUR and i%6==3

func hazard(i:int) -> bool:
	return mode==Mode.REFLEX and i%4==3

func treat(i:int) -> Vector2:
	var x := roofs[i].get_center().x
	return Vector2(x,top(i,x)-(110 if chimney(i) else 57))

func advance(delta:float) -> void:
	if not active or done: return
	bank += minf(delta,0.1)
	while bank>=STEP and not done:
		bank -= STEP
		tick()

func tick() -> void:
	clock += STEP
	time = maxf(0,time-STEP)
	flash_time -= STEP
	grace -= STEP
	if time<=0.00001:
		done = true
		return
	if grip>=0:
		grip_time -= STEP
		if grip_time<=0: recover()
		return
	var old := pos
	if mode==Mode.PARKOUR:
		velocity.x = speed()*(1.24 if floor_id>=0 and slope(floor_id)>0 else 1.0)
	elif mode==Mode.REFLEX:
		velocity.x = move_toward(velocity.x,steering*660,STEP*4100)
	pos.x += velocity.x*STEP
	if mode==Mode.REFLEX:
		pos.x = clampf(pos.x,23,697)
	if floor_id>=0:
		pos.y = top(floor_id,pos.x)
		if chimney(floor_id) and pos.x>=roofs[floor_id].get_center().x-26:
			bounce(floor_id)
		elif pos.x>roofs[floor_id].end.x:
			floor_id = -1
			grace = 0.09
			extra = false
	else:
		velocity.y += G*STEP
		pos.y += velocity.y*STEP
		for i in range(maxi(0,checkpoint-1),mini(roofs.size(),checkpoint+6)):
			var r := roofs[i]
			if mode==Mode.PARKOUR and old.x<r.position.x and pos.x>=r.position.x and pos.y>r.position.y and pos.y<r.position.y+128:
				grip = i
				grip_time = 0.52
				pos = r.position+Vector2(-20,39)
				say("Dodirni za spas!")
				effect.emit("grip",pos)
				return
			if pos.x<r.position.x or pos.x>r.end.x: continue
			var y := top(i,pos.x)
			if chimney(i) and absf(pos.x-r.get_center().x)<27 and velocity.y>=0 and pos.y>=y-49 and old.y<y+1:
				bounce(i)
				break
			if velocity.y>=0 and old.y<=y and pos.y>=y:
				if hazard(i) and pos.x<r.position.x+48:
					recover()
					return
				pos.y = y
				land_on(i)
				break
	if pos.y>roofs[checkpoint].position.y+330:
		recover()
		return
	for i in range(maxi(1,checkpoint-1),mini(roofs.size(),checkpoint+5)):
		if not taken.has(i) and (pos-Vector2(0,32)).distance_to(treat(i))<52:
			taken[i] = true
			fish += 1
			score += 3
			effect.emit("fish",treat(i))

func bounce(i:int) -> void:
	pos.y = top(i,pos.x)-49
	if spring!=i:
		spring = i
		score += 2
	say("Dimnjak!")
	extra = true
	launch(Vector2(speed(),-945))

func land_on(i:int) -> void:
	floor_id = i
	velocity = Vector2.ZERO
	extra = true
	if i>checkpoint:
		combo += 1
		best = maxi(combo,best)
		score += (i-checkpoint)*2+mini(5,combo)
		checkpoint = i
		if combo%3==0: say("Niz ×%d" % combo)
		effect.emit("land",pos)
	if mode==Mode.REFLEX:
		var vx := steering*390.0
		launch(Vector2(vx,-1030))
	elif mode==Mode.SLINGSHOT and queue!=Vector2.ZERO:
		var next := queue
		queue = Vector2.ZERO
		launch(next)

func recover() -> void:
	drops += 1
	combo = 0
	extra = true
	grip = -1
	queue = Vector2.ZERO
	velocity = Vector2.ZERO
	time = maxf(0,time-1)
	floor_id = checkpoint
	pos.x = roofs[checkpoint].get_center().x
	if mode==Mode.PARKOUR: pos.x = maxf(170,roofs[checkpoint].position.x+40)
	pos.y = top(checkpoint,pos.x)
	if mode==Mode.REFLEX: launch(Vector2(0,-1030))
	say("−1 s")
	effect.emit("drop",pos)
