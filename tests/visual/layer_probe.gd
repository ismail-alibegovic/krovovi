extends Node
## Draw calls per decor layer (RC2 performance investigation). Starts a run
## through Main like the player, then hides one layer at a time on the same
## frame and reads Godot's draw-call counter. Works on older commits too (copy
## the scene into a worktree), so layers can be compared across builds:
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1280 \
##       res://tests/visual/layer_probe.tscn -- --city=sarajevo --mode=endless
##
## Prints LAYER lines; not part of tools/run_tests.sh. See
## docs/release/PERFORMANCE-RC2.md.
class ProbeMain extends Main:
	func _auto_pause() -> void:
		pass

var main: Main
var game: Game
var city := "sarajevo"
var mode := "endless"


func _ready() -> void:
	if ResourceLoader.exists("res://scripts/gameplay/charge_timer.gd"):
		load("res://scripts/gameplay/charge_timer.gd").set("use_wall_clock", false)
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"city": city = kv[1]
			"mode": mode = kv[1]
	_run.call_deferred()


func _draws() -> int:
	var v := []
	for _i in 6:
		await RenderingServer.frame_post_draw
		v.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	v.sort()
	return v[3]


func _toggle(label: String, items: Array, base: int) -> void:
	for it in items:
		it.visible = false
	var d := await _draws()
	for it in items:
		it.visible = true
	print("LAYER %-28s %6d draws when hidden  (%+d)" % [label, d, d - base])


func _run() -> void:
	Save.save_path = "user://layer_probe.cfg"
	Save.reset_all()
	Save.mark_tutorial_done()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Collection.ledger.path = "user://layer_probe_inventory"
	for ending in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + ending)
	Collection.ledger.read()
	var grant := Collection.ledger.state.duplicate(true)
	grant.coins = 5000
	Collection.ledger.commit(grant)
	Collection.choose("city", city, true)
	Loc.set_language("en")
	main = ProbeMain.new()
	add_child(main)
	await get_tree().create_timer(0.3).timeout
	game = main.game
	main._route_id = mode
	seed(4242)
	await main._start_run(true)
	for _i in 60:
		await get_tree().process_frame
	var base := await _draws()
	print("LAYER city=%s mode=%s all=%d" % [game.city_id, mode, base])
	var ground: Node2D = game.city_ground() if game.has_method("city_ground") else null
	var roofs: Array = []
	var others: Array = []
	for c in game.world.get_children():
		if c is Rooftop:
			roofs.append(c)
		elif c != ground:
			others.append(c)
	print("LAYER rooftops=%d other_world=%s" % [roofs.size(), str(others.map(func(n): return n.name))])
	await _toggle("rooftops", roofs, base)
	if ground != null:
		await _toggle("city ground (all)", [ground], base)
		for child in ground.get_children():
			if child is CanvasItem:
				await _toggle("ground/" + child.name, [child], base)
	for o in others:
		if o is CanvasItem:
			await _toggle("world/" + o.name, [o], base)
	if "city_horizons" in main:
		for k in main.city_horizons:
			var h = main.city_horizons[k]
			if h is CanvasItem and h.visible:
				await _toggle("horizon/" + str(k), [h], base)
	if "sarajevo_horizon" in main and main.sarajevo_horizon != null and main.sarajevo_horizon.visible:
		await _toggle("sarajevo_horizon", [main.sarajevo_horizon], base)
	await _toggle("backdrop", [main.backdrop], base)
	await _toggle("hud", [main.hud], base)
	await _toggle("world (all)", [game.world], base)
	# Draw calls of single rooftops, each shown alone.
	var per := []
	for r in roofs:
		r.visible = false
	var no_roofs := await _draws()
	for r in roofs.slice(0, 4):
		r.visible = true
		per.append((await _draws()) - no_roofs)
		r.visible = false
	for r in roofs:
		r.visible = true
	print("LAYER per-roof draws (first 4): %s" % str(per))
	get_tree().quit(0)  # not TestExit: M5 has none, and the probe must run there too
