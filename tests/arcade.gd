extends Node
const Run := preload("res://scripts/arcade/run.gd")
var count := 0
var failures := 0

func check(ok:bool,what:String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAIL ",what)

func _ready() -> void:
	for fps in [30,60,120]:
		var n := Run.new(0)
		n.tap()
		for f in roundi(fps*0.7): n.advance(1.0/fps)
		check(n.checkpoint==1 and n.floor_id==1 and n.score>0,"one tap to first roof")
		n.tap()
		for f in roundi(fps*0.26): n.advance(1.0/fps)
		n.tap()
		check(n.velocity.y< -700 and not n.extra,"double jump")
		n.advance(0.1)
		var vy := n.velocity.y
		n.tap()
		check(n.velocity.y==vy,"no third jump")
		var o := Run.new(1)
		o.sling(Vector2(2,3))
		check(not o.active,"tiny gesture ignored")
		o.sling(Vector2(-125,175))
		for f in roundi(fps*0.3): o.advance(1.0/fps)
		o.sling(Vector2(-121,170))
		check(o.queue!=Vector2.ZERO,"buffer next shot")
		for f in roundi(fps*0.48): o.advance(1.0/fps)
		check(o.checkpoint==1 and o.floor_id<0 and o.queue==Vector2.ZERO,"launch on contact")
		for f in roundi(fps*0.75): o.advance(1.0/fps)
		check(o.checkpoint==2 and o.combo==2,"two shots two roofs")
		var p := Run.new(2)
		p.start()
		for f in fps*4:
			var target := p.roofs[p.checkpoint+1].get_center().x
			p.steering = clampf((target-p.pos.x)/115,-1,1)
			p.advance(1.0/fps)
		check(p.checkpoint>=5 and p.drops==0,"steer through automatic bounces")
		for r in [n,o,p]:
			for f in fps*31: r.advance(1.0/fps)
			check(r.done and r.time<0.001,"end of round")
			var last: Vector2 = r.pos
			r.tap()
			r.advance(0.1)
			check(r.pos==last,"finished round stays still")
	var wall := Run.new(0)
	wall.start()
	wall.pos = wall.roofs[1].position+Vector2(-2,55)
	wall.floor_id = -1
	wall.tick()
	check(wall.grip==1,"catch wall")
	wall.tap()
	check(wall.saves==1 and wall.grip<0 and wall.velocity.y<0,"wall kick")
	wall.floor_id = 2
	wall.pos = wall.roofs[2].position
	wall.tick()
	check(wall.velocity.x>wall.speed() and wall.pos.y>wall.roofs[2].position.y,"slide downhill")
	wall.floor_id = 3
	wall.pos = wall.roofs[3].get_center()
	wall.tick()
	check(wall.spring==3 and wall.velocity.y< -900,"chimney bounce")
	var spike := Run.new(2)
	spike.start()
	spike.pos = spike.roofs[3].position+Vector2(13,-1)
	spike.velocity = Vector2(0,200)
	spike.tick()
	check(spike.drops==1 and spike.time<29 and spike.velocity.y<0,"spikes cost one second and restart")
	print("ARCADE: %d checks, %d failed" % [count,failures])
	await preload("res://tests/test_exit.gd").quit(self,failures)
