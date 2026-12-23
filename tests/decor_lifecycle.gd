extends Node
## Decor lifecycle across every mode and transition, plus Endless streaming
## and rebase stability of the decorative ground. Real Main scene, own save.
##
##   godot --headless --fixed-fps 60 --path . res://tests/decor_lifecycle.tscn
##
## Invariant checked after every transition: the city ground exists exactly
## when the active city's horizon is visible and the Backdrop fade is on, and
## never more than one ground node or horizon is live.

const SARAJEVO_GROUND := preload("res://scripts/gameplay/sarajevo_ground.gd")
const ISTANBUL_GROUND := preload("res://scripts/gameplay/istanbul_ground.gd")
const PARIS_GROUND := preload("res://scripts/gameplay/paris_ground.gd")

var failures := 0
var checks := 0
var main: Main


func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)
		print("FAIL ", description)


func _ready() -> void:
	_run.call_deferred()


func _ground_nodes() -> int:
	var n := 0
	for child in main.game.world.get_children():
		if child.name.begins_with("CityGround") or child.has_method("_draw_details"):
			n += 1
	return n


func _visible_horizons() -> Array:
	var out := []
	for id: String in main.city_horizons:
		var node: Node2D = main.city_horizons[id]
		if is_instance_valid(node) and node.visible:
			out.append(id)
	return out


## Ground, horizon and fade agree; [param expect] says whether decor is on.
func _consistent(label: String, expect: bool, city: String = "") -> void:
	var ground := main.game.city_ground()
	var horizons := _visible_horizons()
	_check((ground != null) == expect, label + ": ground " + ("on" if expect else "off"))
	_check((horizons.size() == 1) == expect and horizons.size() <= 1, label + ": horizon " + ("on" if expect else "off") + " " + str(horizons))
	_check(main.backdrop.is_sky_fade_enabled() == expect and (main.backdrop.material != null) == expect, label + ": backdrop fade " + ("on" if expect else "off"))
	_check(_ground_nodes() == (1 if expect else 0), label + ": one ground node at most (%d)" % _ground_nodes())
	if expect and city != "":
		_check(horizons == [city], label + ": horizon belongs to " + city + " " + str(horizons))
		var script: Script = {"sarajevo": SARAJEVO_GROUND, "istanbul": ISTANBUL_GROUND, "paris": PARIS_GROUND}[city]
		_check(ground != null and ground.get_script() == script, label + ": ground style is " + city)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _run() -> void:
	Save.save_path = "user://krovovi_decor_lifecycle.cfg"
	Save.reset_all()
	Save.mark_tutorial_done()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Save.set_value("haptics_on", false, false)
	Collection.ledger.path = "user://decor_lifecycle_inventory"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	var grant := Collection.ledger.state.duplicate(true)
	grant.coins = 5000
	Collection.ledger.commit(grant)
	Loc.set_language("en")
	main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	await _wait(0.3)
	_consistent("menu at boot", false)

	# Classic Sarajevo, pause, focus loss, resume.
	main._route_id = "main"
	await main._start_run(true)
	_consistent("classic", true, "sarajevo")
	var first_ground := main.game.city_ground()
	main._open_pause()
	_consistent("classic paused", true, "sarajevo")
	main.pause_menu.close_immediately()
	main._resume() if main.has_method("_resume") else main.game.set_paused(false)
	main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(0.1)
	_consistent("classic after focus loss", true, "sarajevo")
	main.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	main.pause_menu.close_immediately()
	main.game.set_paused(false)
	_consistent("classic resumed", true, "sarajevo")
	# Game over keeps the scene behind the card; retry rebuilds one ground.
	main.game._finish_run("fall", true)
	await _wait(0.1)
	_consistent("classic game over", true, "sarajevo")
	main._on_result_action("play_again")
	await _wait(1.0)
	_consistent("classic retry", true, "sarajevo")
	_check(main.game.city_ground() != first_ground, "retry builds a fresh ground")
	await main._show_menu()
	_consistent("back to menu", false)
	await _wait(0.1)
	_check(not is_instance_valid(first_ground), "old ground is freed")

	# Collection from the menu never shows gameplay decor.
	main.collection_screen.show_collection()
	await _wait(0.2)
	_consistent("collection open", false)
	main.collection_screen.close_immediately()
	_consistent("collection closed", false)

	# Endless in each city; switching cities swaps ground and horizon.
	for city in ["istanbul", "paris", "sarajevo", "istanbul"]:
		_check(Collection.choose("city", city, true), "select " + city)
		main._route_id = "endless"
		await main._start_run(true)
		_consistent("endless " + city, true, city)
		await main._show_menu()
		_consistent("menu after " + city, false)

	# Challenge routes and Bonus use Sarajevo, with the street under them.
	for mode in ["daily", "weekly", "friend"]:
		main._route_id = mode
		main._friend_seed = 1234
		await main._start_run(true)
		_consistent(mode, true, "sarajevo")
		await main._show_menu()
	Save.submit_run(12, 0, true, "main")
	main._route_id = "bonus"
	await main._start_run(true)
	_check(main.game.route_id == "bonus", "bonus starts")
	_consistent("bonus", true, "sarajevo")
	await main._show_menu()

	# Ranked: the ticket city drives all three layers together.
	for city in ["sarajevo", "paris"]:
		main._next_ranked = {"id": "decor_qa", "seed": 777, "target": 0, "ruleset": RankedReplay.PROTOCOL, "mode": "endless", "city": city, "board_period": 1}
		main._route_id = "endless"
		await main._start_run(true)
		_check(not main.game.ranked_ticket.is_empty(), "ranked ticket active")
		_consistent("ranked " + city, true, city)
		main.game.stop_run()
		await main._show_menu()
		_consistent("menu after ranked " + city, false)

	await _stream_stability()
	print("DECOR_LIFECYCLE: %d checks, %d failed" % [checks, failures])
	TestExit.quit(self, 1 if failures else 0)


## Streams 70 Endless roofs per city (two rebases) without jumping and checks
## that the paving stays world-anchored and bounded, and that nothing inside
## the visible street zone changes at the moment the ground is rebuilt.
## Fixed seeds keep the layouts reproducible from run to run.
const STREAM_SEEDS := [4242, 9001, 31337]


func _stream_stability() -> void:
	var seeds: Array = STREAM_SEEDS
	var cities := ["sarajevo", "istanbul", "paris"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			seeds = Array(arg.trim_prefix("--seeds=").split(",")).map(func(v): return int(v))
		elif arg.begins_with("--cities="):
			cities = Array(arg.trim_prefix("--cities=").split(","))
	for city in cities:
		for stream_seed: int in seeds:
			await _stream_city(city, stream_seed)


func _stream_city(city: String, stream_seed: int) -> void:
	Collection.choose("city", city, true)
	main._route_id = "endless"
	seed(stream_seed)
	await main._start_run(true)
	var game := main.game
	var previous := {}
	var previous_props := {}
	var shared := 0
	var rebase_shared := 1.0
	var max_tiles := 0
	var max_houses := 0
	var anchor_ok := true
	var covered := 0
	var street_y := Backdrop.DECOR_HORIZON + Backdrop.DECOR_BAND
	var tile_pops := 0
	var visible_tiles := 0
	var prop_pops := 0
	var ambient_pops := 0
	var max_ambient := 0
	var ambient_seen := 0
	var previous_ambient := {}
	for i in range(1, 71):
		game.index = i
		_check(game._advance_endless(), "%s advances at %d" % [city, i])
		var ground := game.city_ground()
		if ground == null:
			_check(false, "%s ground missing at %d" % [city, i])
			break
		var now: Dictionary = ground.tiles
		max_tiles = maxi(max_tiles, now.size())
		max_houses = maxi(max_houses, ground.houses.size())
		# Same camera as the frame before the rebuild: compare what the
		# player sees in the street zone (lower part of the view).
		var xf: Transform2D = game.world.get_global_transform_with_canvas()
		var view := get_viewport().get_visible_rect().size
		var common := 0
		var keys := {}
		for key in now:
			keys[key] = true
		for key in previous:
			keys[key] = true
		for key: Vector2i in keys:
			if previous.has(key) and now.has(key):
				common += 1
			var centre: Vector2 = ground._cell(key) + Vector2(.5, .5) * ground.STEP
			var screen: Vector2 = xf * ground._p(centre)
			if screen.y < view.y * street_y or screen.y > view.y + 10.0 or screen.x < -10.0 or screen.x > view.x + 10.0:
				continue
			visible_tiles += 1
			if not previous.is_empty() and (previous.get(key, -1) != now.get(key, -1)):
				tile_pops += 1
		shared += common
		if i % Game.REBASE_INTERVAL == 0 and not previous.is_empty():
			rebase_shared = minf(rebase_shared, float(common) / float(previous.size()))
		# The floor lattice is anchored in the un-rebased frame: whole cells
		# plus remainder reproduce the accumulated origin exactly.
		var mat := ground.material as ShaderMaterial
		var cells: Vector2i = mat.get_shader_parameter("origin_cells")
		var rem: Vector2 = mat.get_shader_parameter("origin_rem")
		if absf(float(cells.x) * ground.STEP + rem.x - ground.origin_x) > 0.001 \
				or absf(float(cells.y) * ground.STEP + rem.y - ground.origin_y) > 0.001 \
				or rem.x < -0.0001 or rem.y < -0.0001 or rem.x > ground.STEP or rem.y > ground.STEP:
			anchor_ok = false
		# Street furniture visible in the street zone must not vanish
		# unless a building now covers it.
		if "props" in ground:
			var props_now := {}
			for p in ground.props:
				var abs_pos: Vector2 = p.pos + Vector2(ground.origin_x, ground.origin_y)
				props_now[Vector2i(roundi(abs_pos.x * 100.0), roundi(abs_pos.y * 100.0))] = p.kind
			for key in previous_props:
				if props_now.has(key) or _prop_nearby(props_now, key, str(previous_props[key])):
					continue
				var pos := Vector2(key) / 100.0 - Vector2(ground.origin_x, ground.origin_y)
				var screen: Vector2 = xf * ground._p(pos)
				if screen.y < view.y * street_y or screen.y > view.y + 20.0 or screen.x < -20.0 or screen.x > view.x + 20.0:
					continue
				var hidden := false
				for shape in ground._occluders:
					if not Geometry2D.intersect_polygons(ground._footprint(str(previous_props[key]), pos), shape).is_empty():
						hidden = true
				if not hidden:
					prop_pops += 1
					print("PROP_POP %s seed=%d i=%d kind=%s pos=%s screen=%s" % [city, stream_seed, i, previous_props[key], pos, screen])
			previous_props = props_now
		# Ambient squares are decided once per world cell and kept while
		# near the view: none may vanish or change while visible.
		var ambient_now := {}
		for p in ground.ambient_props():
			var abs_pos: Vector2 = p.pos + Vector2(ground.origin_x, ground.origin_y)
			ambient_now[Vector2i(roundi(abs_pos.x * 100.0), roundi(abs_pos.y * 100.0))] = p.kind
		max_ambient = maxi(max_ambient, ambient_now.size())
		for key in previous_ambient:
			var pos := Vector2(key) / 100.0 - Vector2(ground.origin_x, ground.origin_y)
			var screen: Vector2 = xf * ground._p(pos)
			if screen.y < view.y * street_y or screen.y > view.y + 40.0 or screen.x < -60.0 or screen.x > view.x + 60.0:
				continue
			ambient_seen += 1
			if ambient_now.get(key, "") != previous_ambient[key]:
				ambient_pops += 1
				print("AMBIENT_POP %s seed=%d i=%d kind=%s pos=%s screen=%s" % [city, stream_seed, i, previous_ambient[key], pos, screen])
		previous_ambient = ambient_now
		previous = now.duplicate()
		# Follow the run like real play so retired roofs leave the view.
		game.camera.set_target(game._camera_roofs(), true)
		game.camera.apply(game.world)
		# The street floor follows the camera on the next frame and must cover
		# every pixel of the view (no holes at any edge).
		await get_tree().process_frame
		if ground.covers_view():
			covered += 1
	_check(anchor_ok, "%s/%d floor lattice stays world-anchored" % [city, stream_seed])
	_check(covered == 70, "%s/%d street floor covers the whole view (%d/70)" % [city, stream_seed, covered])
	_check(rebase_shared > 0.6, "%s/%d paving survives rebase (%.2f shared)" % [city, stream_seed, rebase_shared])
	_check(visible_tiles > 1000 and float(tile_pops) / float(visible_tiles) < 0.005, "%s/%d visible paving stable (%d/%d changed)" % [city, stream_seed, tile_pops, visible_tiles])
	_check(max_tiles < 3800, "%s/%d paving bounded (%d tiles)" % [city, stream_seed, max_tiles])
	_check(max_houses <= 24, "%s/%d ground houses bounded (%d)" % [city, stream_seed, max_houses])
	_check(prop_pops == 0, "%s/%d no visible street furniture pops (%d)" % [city, stream_seed, prop_pops])
	_check(ambient_pops == 0 and ambient_seen > 0, "%s/%d ambient squares stable (%d pops, %d seen)" % [city, stream_seed, ambient_pops, ambient_seen])
	# Measured peak at 720x1280 with wider rooftop spacing: ~282 decided cells
	# (view + 300 px around it); bounded and does not grow with run length.
	_check(max_ambient <= 340, "%s/%d ambient squares bounded (%d)" % [city, stream_seed, max_ambient])
	_check(_ground_nodes() == 1, "%s/%d one ground node after streaming" % [city, stream_seed])
	print("STREAM %s/%d tiles<=%d houses<=%d rebase_shared=%.2f visible_changes=%d/%d prop_pops=%d floor_covers=%d/70 ambient<=%d ambient_pops=%d/%d" % [city, stream_seed, max_tiles, max_houses, rebase_shared, tile_pops, visible_tiles, prop_pops, covered, max_ambient, ambient_pops, ambient_seen])
	main.game.stop_run()
	await main._show_menu()


## A prop that moves by a few hundredths of a unit (another house's candidate
## taking the same corner) is not a visible pop. Keys are positions × 100.
func _prop_nearby(props_now: Dictionary, key: Vector2i, kind: String) -> bool:
	for k: Vector2i in props_now:
		if str(props_now[k]) == kind and Vector2(k - key).length() <= 5.0:
			return true
	return false
