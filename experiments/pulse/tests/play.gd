extends Node
## Movie Maker / cadence driver. All actions enter the game as touch events.
## No changes to player physics, deadlines or miss outcomes.
var g = preload("res://pulse.tscn").instantiate()
var fps := 30
var tick := 0
var run := 0
var wait_until := 0
var last_contact := -1
var seen := 0
var failure_frame := -1
var spans: Array[float] = []
var hold := 0.0
var cut := false
var buffered := 0
var frames_visible := 0
var bad_frames := 0
var min_side := INF
var passed := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fps="):
			fps = int(arg.split("=")[1])
	ChargeTimer.use_wall_clock = false
	add_child(g)
	g.restart(154)
	wait_until = fps
	seed(789)
	print("PILOT simulated touches @ ",fps, " view=",g.view," window=",get_window().size)

func touch(down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = down
	e.position = Vector2(get_window().size) * Vector2(0.75 if cut else 0.25, 0.8)
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func check_view() -> void:
	for b in ([g.target] if g.airborne else g.course.choices(g.here.step_index)):
		var rect: Rect2 = b.def.top_rect_local()
		for p in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y)]:
			var q: Vector2 = g.world.to_global(Iso.project(b.center + p,b.elevation))
			min_side = minf(min_side, minf(q.x, g.view.x-q.x))
			if q.x < 0 or q.x > g.view.x or q.y < 200 or q.y > g.view.y*0.8:
				bad_frames += 1
	frames_visible += 1

func _process(_dt: float) -> void:
	tick += 1
	if tick == fps*67:
		var total := 0.0
		for span in spans:
			total += span
		print("RESULT fps=%d successes=%d pairs=%d cadence=%.4f frames=%d clipped=%d min_side=%.2f preloads=%d failures=%d" % [fps,passed,spans.size(),total/spans.size(),frames_visible,bad_frames,min_side,buffered,run])
	if tick >= fps*67:
		if tick == fps*67:
			Audio.silence()
			g.set_process(false)
		if tick > fps*67+2:
			OS.delay_msec(200)
			get_tree().quit()
		return
	if g.failure != "":
		if failure_frame == -1:
			print("FAIL ",tick," ",g.failure," ",g.here.step_index)
			failure_frame = tick
		if tick - failure_frame >= roundi(fps*0.57):
			touch(true)
			touch(false)
			print("RESTART ",tick)
			run += 1
			seed(305)
			wait_until = tick + roundi(fps*0.34)
			seen = 0
			last_contact = -1
			failure_frame = -1
		return
	check_view()
	if g.jumps != seen:
		passed += 1
		seen = g.jumps
		if last_contact != -1:
			spans.append(float(tick-last_contact)/fps)
		last_contact = tick
		print("CONTACT %d roof=%d lead=%.3f hold=%.3f streak=%d queued_launch=%s" % [tick,g.here.step_index,g.wave.due-g.wave.clock,g.last_hold,g.streak,g.airborne])
		var delay := [0.18,0.26,0.11,0.21,0.35,0.13][seen%6] as float
		if g.on_fork():
			delay = 0.63
		if seen%13 == 6:
			delay = 0.80
		wait_until = tick + roundi(delay * fps)
	if run == 0 and g.here.step_index >= 17:
		return # natural collapse while hesitating
	if g.charging:
		if g.timer.held + 0.5/fps >= hold:
			touch(false)
		return
	if g.queued:
		return
	var start_early: bool = g.airborne and g.target.step_index%13 in [1,2,7] and g.elapsed > 0.07
	if not start_early and (g.airborne or tick < wait_until):
		return
	var a: RooftopGeometry = g.departure()
	var origin: Vector2 = g.feet + g.direction*g.distance if g.airborne else g.feet
	cut = g.on_fork() and run%2 == 1
	touch(true)
	var error := float([0.015, -0.04, 0.02, 0.084, -0.055, -0.089, 0.018, 0.0][a.step_index%8])
	hold = maxf(0.06,g.course.hold_for(a,g.destination(),origin) + error)
	if run == 1 and a.step_index == 27:
		hold = 0.66
	if g.airborne:
		buffered += 1
