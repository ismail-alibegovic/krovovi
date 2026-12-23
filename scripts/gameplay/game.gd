class_name Game
extends Node2D
## Gameplay controller: owns the route, the cat, the camera rig, the state
## machine (idle → charging → airborne → landing / teeter / falling /
## celebrating), scoring and the "hold to charge, release to jump" input flow.
##
## The node builds its whole world in code so the scene file stays a thin root.
## It never shows UI itself; instead it emits signals that Main forwards to the
## HUD and the modal overlays.

signal score_changed(score: int, best: int)
signal progress_changed(jumps: int, total_jumps: int, perfects: int)
signal perfect_feedback(streak_count: int, bonus: int)
signal hints_changed(tutorial_visible: bool, tutorial_text: String, hint_text: String)
signal run_ended(kind: String, summary: Dictionary)
signal achievement_unlocked(achievement_id: String)
signal v2_state_changed(snapshot: Dictionary)
signal escape_state_changed(snapshot: Dictionary)

enum State { IDLE, CHARGING, AIRBORNE, LANDING, PERFECT, TEETER, FALLING, CELEBRATING }

const TUNING_PATH := "res://resources/tuning/jump_tuning.tres"
const ROUTE_PATH := "res://resources/routes/dusk_route.tres"
const EARLY_EDGE_RELIEF := 0.14
var route_id: String = "main"
## Handcrafted Journey level for route_id "journey" (set by Main before
## start_run). It only supplies the route and cosmetic façades; the jump,
## landing, camera and scoring code is the same for every route.
var journey_level: JourneyLevel
## JourneyBook.record() summary of the last finished Journey run.
var journey_result: Dictionary = {}
## Journey goal marker on the last rooftop (decorative, see JourneyDestination).
var journey_destination: JourneyDestination
## Experimental KROVOVI 2.0 level (set by Main when route_id == "v2").
var v2_level: V2Level
var v2_result: Dictionary = {}
var v2_flow := RoofFlow.new()
var _v2_diorama: V2DioramaLayer
var _v2_overlay: V2WorldOverlay
var _v2_alt_roofs: Dictionary = {}
var _v2_on_alt_at_step: Dictionary = {}
var _v2_selected_alt: bool = false
var _v2_collectibles: Array[Dictionary] = []
var _v2_lanterns: Array[Dictionary] = []
var _v2_collectibles_got: int = 0
var _v2_lanterns_lit: int = 0
var _v2_branches_taken: int = 0
## Rooftop Escape (Flow & Rush) isolated state.
var escape_course: EscapeCourse
var escape_result: Dictionary = {}
var escape_elapsed: float = 0.0
var escape_deadline: float = INF
var escape_grace: float = 0.0
var _escape_stage: int = -1
var _escape_preview_state: Dictionary = {}
var _escape_instabilities: Dictionary = {}
const DEFAULT_ROOF_HAZE := Color(0.36, 0.33, 0.43, 1.0)
const ENDLESS_BEHIND := 2
const ENDLESS_AHEAD := 2
# The authoritative simulation still holds the same 2+2 sequence. A separate
# render-only runway extends ahead; new nodes appear well outside the frame.
const VISUAL_AHEAD := 20
var _preview_roofs: Dictionary = {}
var _preview_tail_state := 0
var _retired_roofs: Array[Rooftop] = []
var stream_visible_insertions := 0
var stream_visible_removals := 0
const REBASE_INTERVAL := 32
var course: EndlessCourse
var _first_roof: int = 0
## Furthest isometric depth (center.x + center.y) of the current handcrafted
## route; used to keep every roof below the cat in the draw order.
var _roof_depth_max := 1.0
var _collection_run := 0
var _challenge_id := -1
var _challenge_total := 0
var _start_week := -1
var _run_started_at := 0
var _run_cat := "black"
var _run_scarf := "dusk"
var _run_trail := "none"
var ranked_ticket: Dictionary = {}
var assisted := false
var revive_context := ""
var ranked_inputs: Array = []
var _rank_started_ms := 0
var _rank_press := -1
var city_id := "sarajevo"
var _failure_reason: String = ""
const ROOF_SCENE := preload("res://scenes/rooftops/rooftop.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")

const LANDING_HOLD := 0.26
const PERFECT_HOLD := 0.62
const TEETER_TIME := 0.9
const FALL_TIME := 1.02
const CELEBRATE_TIME := 1.75

var tuning: JumpTuning
var route_manager: RouteManager
var score := ScoreManager.new()
var camera := CameraRig.new()
var input: InputController
var world: Node2D
# Decorative city ground (full-bleed plane + paved block + street props). The
# Sarajevo layer is the approved reference; Istanbul and Paris extend it with
# their own materials. Decor never touches route data, scoring or physics.
const CITY_GROUNDS := {
	"sarajevo": preload("res://scripts/gameplay/sarajevo_ground.gd"),
	"istanbul": preload("res://scripts/gameplay/istanbul_ground.gd"),
	"paris": preload("res://scripts/gameplay/paris_ground.gd"),
}
# Every playable route has the continuous street under it (1.0 RC: the bottom
# of the view is always street, Bonus included; Bonus elevations stay within
# -0.25..0.85, well above street level).
const DECOR_ROUTES := ["main", "bonus", "endless", "daily", "weekly", "friend", "journey", "v2", "escape_flow", "escape_rush"]
const SARAJEVO_GRADE := -2.58 # street level used by every city ground
## Roof draw-order band. The shadow (990), cat (1000), and landing FX (1100)
## sit above every roof, with the shadow strictly beneath the cat.
const ROOF_Z_BASE := 120
const ROOF_Z_SPAN := 760
## Horizon band of the street decor (screen fractions, 0 = top). Main keeps it
## in step with the backdrop's distant city (Backdrop.DECOR_HORIZON).
var decor_horizon_top := 0.30
var decor_horizon_solid := 0.37
var city_decor_enabled := true
var _city_ground: Node2D
const ROOF_HAZE_SHADER := preload("res://scripts/gameplay/roof_haze.gdshader")
var _roof_haze: ShaderMaterial
var _roof_haze_on := false
# Sum of Endless rebase shifts (doubles), so decor stays world-anchored.
var _decor_origin_x := 0.0
var _decor_origin_y := 0.0
var fx: FeedbackFx

var rooftops: Array[Rooftop] = []
var cat: Cat
var shadow: CatShadow

var state: State = State.IDLE
var state_time: float = 0.0
var index: int = 0
var current_ground: Vector2 = Vector2.ZERO
var _active: bool = false

# A press made in mid-air: if the pointer is still down when the cat lands,
# the next charge begins on contact. Cleared on release, cancel, pause, fall.
var _pending_press: bool = false

# Charge state.
var _hold: float = 0.0
var _full_announced: bool = false
var _charge_ratio: float = 0.0
## Measures the hold: the delta sum, plus the wall time a capped frame or a
## stall right before the release would hide (see ChargeTimer).
var charge_timer := ChargeTimer.new()
## Hold and charge ratio of the last jump launched (diagnostics and tests).
var last_launch_hold: float = 0.0
var last_launch_ratio: float = 0.0
## Jumps launched and landings resolved this session, and the last landing's
## outcome (diagnostics and the Web end-to-end probe).
var launches: int = 0
var landings: int = 0
var last_landing: String = ""

# Flight state.
var _flight_from: Vector2 = Vector2.ZERO
var _flight_dir: Vector2 = Vector2.RIGHT
var _flight_dist: float = 0.0
var _flight_apex: float = 2.0
var _flight_from_elevation: float = 0.0
var _flight_to_elevation: float = 0.0
var _flight_time: float = 0.5
var _flight_t: float = 0.0
var _landing_ground: Vector2 = Vector2.ZERO

# Fall state.
var _fall_ground: Vector2 = Vector2.ZERO
var _fall_dir: Vector2 = Vector2.ZERO
var _fall_t: float = 0.0

var _cam_pending: float = -1.0
var _best_at_start: int = 0
var _best_announced: bool = false
var _teeter_ground: Vector2 = Vector2.ZERO
var _teeter_out: Vector2 = Vector2.RIGHT
## One paw-grab ledge save per run/level (0 in ranked replays).
var ledge_saves_left: int = 1

# Tutorial / hint state.
var _tutorial: bool = false
var _first_run: bool = false
var _hint: String = ""


func _ready() -> void:
	tuning = load(TUNING_PATH) as JumpTuning
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	fx = FeedbackFx.new()
	fx.name = "Fx"
	fx.z_index = 1100
	world.add_child(fx)
	shadow = CatShadow.new()
	shadow.name = "CatShadow"
	shadow.z_index = 990
	world.add_child(shadow)
	cat = CAT_SCENE.instantiate() as Cat
	cat.name = "Cat"
	cat.z_index = 1000
	world.add_child(cat)
	_v2_diorama = V2DioramaLayer.new()
	_v2_diorama.name = "V2Diorama"
	_v2_diorama.visible = false
	world.add_child(_v2_diorama)
	_v2_overlay = V2WorldOverlay.new()
	_v2_overlay.name = "V2Overlay"
	_v2_overlay.visible = false
	world.add_child(_v2_overlay)
	input = InputController.new()
	input.name = "Input"
	add_child(input)
	input.pressed.connect(_on_pressed)
	input.released.connect(_on_released)
	input.cancelled.connect(_on_cancelled)
	input.branch_toggle_requested.connect(toggle_v2_branch)
	input.set_enabled(false)
	_configure_camera(get_viewport_rect().size)
	camera.apply(world)
	visible = false
	set_process(true)


func _configure_camera(view: Vector2) -> void:
	if view.x < 10.0 or view.y < 10.0:
		view = Vector2(720.0, 1280.0)
	camera.configure(view, maxf(196.0, view.y * 0.155), maxf(128.0, view.y * 0.105))


## Called by Main whenever the viewport changes size.
func set_view_size(view: Vector2) -> void:
	_configure_camera(view)
	if _active:
		camera.set_target(_camera_roofs(), true)
		camera.ensure_roofs_visible(_camera_roofs())
		camera.apply(world)


func _current_roof() -> Rooftop:
	if route_id == "v2" and bool(_v2_on_alt_at_step.get(index, false)) and _v2_alt_roofs.has(index):
		return _v2_alt_roofs[index] as Rooftop
	return _roof(index)


func _next_roof_node() -> Rooftop:
	if route_id == "v2" and _v2_selected_alt and _v2_alt_roofs.has(index + 1):
		return _v2_alt_roofs[index + 1] as Rooftop
	return _roof(index + 1)


func _camera_roofs() -> Array:
	var out: Array = []
	var current := _current_roof()
	var next := _roof(index + 1)
	if current != null:
		out.append(current.geometry)
	if next != null and state != State.CELEBRATING:
		out.append(next.geometry)
		if route_id == "v2" and _v2_alt_roofs.has(index + 1):
			var alt_r: Rooftop = _v2_alt_roofs[index + 1]
			if is_instance_valid(alt_r):
				out.append(alt_r.geometry)
	return out


# ---------------------------------------------------------------------------
# Run lifecycle
# ---------------------------------------------------------------------------
func start_run(p_route_id: String = "main", seed_override: int = -1, now_override: int = -1, ticket: Dictionary = {}) -> void:
	route_id = p_route_id if p_route_id in ["endless", "daily", "weekly", "friend"] or EscapeRules.is_escape_route(p_route_id) or (p_route_id == "bonus" and Save.bonus_unlocked()) \
		or (p_route_id == "journey" and journey_level != null and journey_level.route != null) \
		or (p_route_id == "v2" and v2_level != null) else "main"
	journey_result = {}
	v2_result = {}
	_run_started_at = now_override if now_override >= 0 else int(Time.get_unix_time_from_system())
	var weekly := ChallengeRules.weekly(_run_started_at)
	var daily := ChallengeRules.daily(_run_started_at)
	_start_week = int(weekly.id)
	_challenge_id = int(daily.id) if route_id == "daily" else (int(weekly.id) if route_id == "weekly" else -1)
	_challenge_total = ChallengeRules.DAILY_ROOFS if route_id == "daily" else (int(weekly.target) if route_id == "weekly" and weekly.kind == "route" else 0)
	ranked_ticket = ticket.duplicate(true)
	assisted = false
	revive_context = ""
	ranked_inputs = []
	_rank_started_ms = Time.get_ticks_msec()
	_rank_press = -1
	if not ranked_ticket.is_empty():
		_challenge_id = int(ranked_ticket.get("board_period",-1))
		_challenge_total = int(ranked_ticket.get("target",0))
		if _challenge_total == 0:
			_challenge_total = RankedReplay.MAX_INPUTS

	_failure_reason = ""
	city_id = str(ranked_ticket.get("city","sarajevo")) if not ranked_ticket.is_empty() else (Collection.active_selection("city") if (route_id == "endless" or EscapeRules.is_escape_route(route_id)) else "sarajevo")
	if route_id == "journey":
		city_id = journey_level.city
	elif route_id == "v2":
		city_id = v2_level.city
	_run_cat = Collection.selected("cat") if not ranked_ticket.is_empty() else Collection.active_selection("cat")
	_run_scarf = Collection.selected("scarf") if not ranked_ticket.is_empty() else Collection.active_selection("scarf")
	_run_trail = Collection.selected("trail") if not ranked_ticket.is_empty() else Collection.active_selection("trail")
	cat.set_costume(_run_cat, _run_scarf)
	cat.flow_tier = 0
	cat.scale = Vector2.ONE * (1.07 if route_id == "v2" else 1.0)
	_collection_run = Collection.reserve_run() if route_id not in ["friend", "v2", EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH] else 0
	_clear_world()
	_decor_origin_x = 0.0
	_decor_origin_y = 0.0
	stream_visible_insertions = 0
	stream_visible_removals = 0
	score.reset()
	v2_flow.reset()
	_v2_on_alt_at_step.clear()
	_v2_selected_alt = false
	_v2_collectibles.clear()
	_v2_lanterns.clear()
	_v2_collectibles_got = 0
	_v2_lanterns_lit = 0
	_v2_branches_taken = 0
	escape_result = {}
	escape_elapsed = 0.0
	escape_deadline = INF
	escape_grace = 0.0
	_escape_stage = -1
	_escape_preview_state.clear()
	index = 0
	state = State.IDLE
	_pending_press = false
	state_time = 0.0
	_hold = 0.0
	_full_announced = false
	_charge_ratio = 0.0
	_flight_t = 0.0
	_fall_t = 0.0
	_cam_pending = -1.0
	_best_at_start = Save.best_score(route_id) if route_id in ["main", "bonus", "endless"] else 0
	if route_id == "journey":
		_best_at_start = int(JourneyBook.entry(Collection.journey(), String(journey_level.id)).best)
	elif route_id == "v2":
		_best_at_start = int(V2Book.entry(Collection.v2(), v2_level.id).best)
	elif EscapeRules.is_escape_route(route_id):
		_best_at_start = EscapeBook.best_score(Collection.escape(), route_id, false)
	if route_id == "daily" and int(Collection.ledger.state.daily.period) == _challenge_id:
		_best_at_start = int(Collection.ledger.state.daily.best)
	_best_announced = false
	ledge_saves_left = 1 if ranked_ticket.is_empty() else 0
	_tutorial = (not Save.is_tutorial_done() and route_id not in ["daily", "weekly", "friend", "v2", EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH]) or (route_id == "v2" and v2_level.intro_onboarding)
	_first_run = _tutorial and route_id != "v2"
	_hint = "escape.hint.start" if EscapeRules.is_escape_route(route_id) else ""

	_first_roof = 0
	_roof_depth_max = 1.0
	course = null
	escape_course = null
	if EscapeRules.is_escape_route(route_id):
		var chosen_seed := seed_override if seed_override >= 0 else int(randi() & EscapeCourse.MASK)
		escape_course = EscapeCourse.new(chosen_seed, EscapeRules.variant_for_route(route_id))
		route_manager = null
		_add_roof(escape_course.first())
		if not _extend_endless() and rooftops.size() < 2:
			push_error("Escape cannot start with these jump parameters.")
			return
	elif route_id in ["endless", "daily", "weekly", "friend"]:
		var chosen_seed := seed_override if seed_override >= 0 else int(randi() & EndlessCourse.MASK)
		if route_id == "daily" or route_id == "weekly":
			chosen_seed = int(daily.seed) if route_id == "daily" else int(weekly.seed)
		if route_id == "endless" and ranked_ticket.is_empty() and seed_override < 0 and Monetization.mode == "mock" and Monetization.mock_course_seed >= 0:
			chosen_seed = Monetization.mock_course_seed
		if not ranked_ticket.is_empty():
			chosen_seed = int(ranked_ticket.seed)
		course = EndlessCourse.new(chosen_seed)
		route_manager = null
		_add_roof(course.first())
		if not _extend_endless() and rooftops.size() < 2:
			push_error("Endless cannot start with these jump parameters.")
			return
	elif route_id == "v2":
		route_manager = null
		var layout := v2_level.build_layout()
		var primary: Array[RooftopGeometry] = layout.primary
		var alt: Dictionary = layout.alt
		_v2_collectibles = layout.collectibles
		_v2_lanterns = layout.lanterns
		for g in primary:
			_roof_depth_max = maxf(_roof_depth_max, g.center.x + g.center.y)
		for k in alt.keys():
			var ag: RooftopGeometry = alt[k]
			_roof_depth_max = maxf(_roof_depth_max, ag.center.x + ag.center.y)
		for g in primary:
			_add_roof(g)
		for k in alt.keys():
			var ag: RooftopGeometry = alt[k]
			var step_def: V2Step = v2_level.steps[int(k)]
			var alt_node := _make_roof(ag, step_def.alt_facade)
			alt_node.name = "AltRoof%d" % int(k)
			alt_node.z_index = _roof_z_index(ag)
			_v2_alt_roofs[int(k)] = alt_node
		var all_geos: Array[RooftopGeometry] = primary.duplicate()
		for k in alt.keys():
			all_geos.append(alt[k] as RooftopGeometry)
		_v2_diorama.configure(all_geos, v2_level.is_night_bazaar)
		_v2_diorama.visible = true
		_v2_overlay.setup_level(_v2_collectibles, _v2_lanterns, v2_level.sebilj_finale, primary.back())
		_v2_overlay.visible = true
	else:
		var route: RouteDef = journey_level.route if route_id == "journey" else load(RouteManager.BONUS_ROUTE_PATH if route_id == "bonus" else ROUTE_PATH) as RouteDef
		route_manager = RouteManager.new(route)
		for geometry in route_manager.roofs:
			_roof_depth_max = maxf(_roof_depth_max, geometry.center.x + geometry.center.y)
		for geometry in route_manager.roofs:
			_add_roof(geometry)

	rooftops[1].set_jump_target(true)
	current_ground = rooftops[0].geometry.landing_center
	cat.rotation = 0.0
	cat.set_charge(0.0)
	cat.set_state(Cat.State.IDLE)
	_set_cat_ground(current_ground, 0.0)
	shadow.amount = 1.0
	shadow.foot_scale = 1.0
	_face_next_jump(true)

	_active = true
	visible = true
	camera.reset()
	_configure_camera(get_viewport_rect().size)
	camera.set_target(_camera_roofs(), true)
	camera.ensure_roofs_visible(_camera_roofs())
	camera.apply(world)
	_sync_visual_runway(true)
	_sync_city_ground()
	_apply_journey_atmosphere()
	if route_id == "v2":
		_sync_v2_overlay()
		_emit_v2_state()
	elif EscapeRules.is_escape_route(route_id):
		_emit_escape_state()
	input.set_enabled(true)
	process_mode = Node.PROCESS_MODE_INHERIT
	_emit_score()
	_refresh_hints()


func journey_atmosphere() -> JourneyAtmosphere:
	if route_id == "v2" and v2_level != null:
		return v2_level.atmosphere
	return journey_level.atmosphere if route_id == "journey" and journey_level != null else null


## The light of a Journey level on the world (rooftops, street and cat) and
## its goal marker on the last rooftop. Every other mode keeps neutral light.
func _apply_journey_atmosphere() -> void:
	var atm := journey_atmosphere()
	world.modulate = atm.world_grade if atm != null else Color.WHITE
	if _roof_haze != null:
		_roof_haze.set_shader_parameter("haze", atm.haze if atm != null else DEFAULT_ROOF_HAZE)
	if atm == null or rooftops.is_empty():
		return
	var last: Rooftop = rooftops[rooftops.size() - 1]
	var rect := last.geometry.landing_rect
	var z := last.geometry.elevation
	journey_destination = JourneyDestination.new()
	journey_destination.name = "JourneyDestination"
	journey_destination.z_index = 985
	var back_left := Iso.project(rect.position + Vector2(rect.size.x * 0.18, rect.size.y * 0.14), z)
	var back_right := Iso.project(rect.position + Vector2(rect.size.x * 0.82, rect.size.y * 0.14), z)
	if atm.destination == JourneyAtmosphere.Destination.LETTER:
		journey_destination.position = (back_left + back_right) * 0.5
	else:
		journey_destination.position = Iso.project(rect.position + rect.size * 0.14, z)
	# Drawn at 1.6x so the goal reads at phone size; the span is in local units.
	journey_destination.scale = Vector2.ONE * 1.6
	journey_destination.setup(atm.destination, (back_right - back_left) / 1.6)
	world.add_child(journey_destination)


func _roof(absolute_index: int) -> Rooftop:
	var relative := absolute_index - _first_roof
	return rooftops[relative] if relative >= 0 and relative < rooftops.size() else null


func _make_roof(geometry: RooftopGeometry, facade_override: int = -1) -> Rooftop:
	var roof := ROOF_SCENE.instantiate() as Rooftop
	roof.name = "Roof%d" % geometry.step_index
	# Separate visual samples; do not replace the authoritative roof definition.
	if facade_override >= 0:
		roof.sarajevo_facade = facade_override as Rooftop.SarajevoFacade
	elif route_id == "v2" and v2_level != null and geometry.step_index < v2_level.steps.size():
		roof.sarajevo_facade = v2_level.steps[geometry.step_index].facade as Rooftop.SarajevoFacade
	elif route_id == "journey" and city_id == "sarajevo":
		roof.sarajevo_facade = journey_level.facade_for(geometry.step_index) as Rooftop.SarajevoFacade
	elif city_id == "sarajevo" and ranked_ticket.is_empty() and route_id in ["main", "endless", EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH]:
		var facade_slot := geometry.step_index % 6
		if route_id == "main" and geometry.step_index == 3:
			roof.sarajevo_facade = Rooftop.SarajevoFacade.MAHALA
		elif route_id == "endless" and geometry.step_index == 0:
			roof.sarajevo_facade = Rooftop.SarajevoFacade.MAHALA
		elif EscapeRules.is_escape_route(route_id):
			const ESC_FACADES := [
				Rooftop.SarajevoFacade.MAHALA,
				Rooftop.SarajevoFacade.AVLIJA,
				Rooftop.SarajevoFacade.BAZAAR,
				Rooftop.SarajevoFacade.DOKSAT,
				Rooftop.SarajevoFacade.TOWNHOUSE,
				Rooftop.SarajevoFacade.MAHALA,
			]
			roof.sarajevo_facade = ESC_FACADES[facade_slot]
		elif geometry.step_index == 2:
			roof.sarajevo_facade = Rooftop.SarajevoFacade.BAZAAR
		elif geometry.step_index == 4:
			roof.sarajevo_facade = Rooftop.SarajevoFacade.AVLIJA
		elif geometry.step_index == 5:
			roof.sarajevo_facade = Rooftop.SarajevoFacade.DOKSAT
		elif geometry.step_index == 6:
			roof.sarajevo_facade = Rooftop.SarajevoFacade.TOWNHOUSE
	world.add_child(roof)
	roof.setup(geometry)
	roof.set_haze(_roof_haze if _roof_haze_on else null)
	roof.set_grounded(SARAJEVO_GRADE if _roof_haze_on else NAN)
	if city_id != "sarajevo":
		roof.def = CollectionCatalog.dress_roof(geometry.def, city_id)
	roof.set_jump_target(false)
	if EscapeRules.is_escape_route(route_id):
		var instab := RoofInstability.new()
		instab.name = "Instability"
		roof.add_child(instab)
		instab.setup(roof, geometry.step_index)
		_escape_instabilities[geometry.step_index] = instab
	return roof


func _add_roof(geometry: RooftopGeometry) -> void:
	var roof: Rooftop = _preview_roofs.get(geometry.step_index)
	if roof == null:
		roof = _make_roof(geometry)
	else:
		# Hand the existing picture to the original generator without rebuilding
		# the facade, moving its child nodes, or creating a second roof.
		_preview_roofs.erase(geometry.step_index)
		roof.geometry = geometry
		roof.position = Iso.project(geometry.center, geometry.elevation)
		if _escape_instabilities.has(geometry.step_index):
			var instab: RoofInstability = _escape_instabilities[geometry.step_index]
			if is_instance_valid(instab):
				instab.sync_base_position(roof.position)
	roof.z_index = _roof_z_index(geometry)
	rooftops.append(roof)


## Draw order inside the world layer. The cat, its shadow and the landing FX
## keep fixed z indices above every roof, so the roof band has to stay below
## them. Endless streams a step band; handcrafted routes sort by isometric
## depth (x + y). Classic and Bonus are short enough to stay under the cat, but
## a Journey level is not, so its depth is normalized into the same band: the
## order is unchanged and no roof can ever cover the cat.
func _roof_z_index(geometry: RooftopGeometry) -> int:
	if course != null or escape_course != null:
		return ROOF_Z_BASE + (geometry.step_index - _first_roof) * 2
	if route_id not in ["journey", "v2"]:
		return 100 + int((geometry.center.x + geometry.center.y) * 18.0)
	var depth := maxf(0.0, geometry.center.x + geometry.center.y)
	return ROOF_Z_BASE + int(depth / _roof_depth_max * ROOF_Z_SPAN)


func _sync_visual_runway(initial: bool = false) -> void:
	if (course == null and escape_course == null) or rooftops.is_empty():
		return
	var geometry: RooftopGeometry = rooftops.back().geometry
	var limit := mini(index + VISUAL_AHEAD, _challenge_total) if _challenge_total > 0 else index + VISUAL_AHEAD
	if escape_course != null:
		var e_ghost := EscapeCourse.new(escape_course.seed_value, escape_course.variant)
		e_ghost.restore_state(escape_course.clone_state())
		if not _preview_roofs.is_empty():
			var furthest_e := int(_preview_roofs.keys().max())
			var tail_e: Rooftop = _preview_roofs[furthest_e]
			geometry = tail_e.geometry
			e_ghost.restore_state(_escape_preview_state)
		while geometry.step_index < limit:
			geometry = e_ghost.next(geometry, tuning)
			if geometry == null:
				break
			if not _preview_roofs.has(geometry.step_index):
				var roof := _make_roof(geometry)
				if not initial and camera.roof_intersects_view(geometry):
					stream_visible_insertions += 1
				_preview_roofs[geometry.step_index] = roof
		_escape_preview_state = e_ghost.clone_state()
		_stream_layers()
		return
	var ghost := EndlessCourse.new(course.seed_value)
	ghost._state = course._state
	if not _preview_roofs.is_empty():
		var furthest := int(_preview_roofs.keys().max())
		var tail: Rooftop = _preview_roofs[furthest]
		geometry = tail.geometry
		ghost._state = _preview_tail_state
	while geometry.step_index < limit:
		geometry = ghost.next(geometry, tuning)
		if geometry == null:
			break
		if not _preview_roofs.has(geometry.step_index):
			var roof := _make_roof(geometry)
			if not initial and camera.roof_intersects_view(geometry):
				stream_visible_insertions += 1
			_preview_roofs[geometry.step_index] = roof
	_preview_tail_state = ghost._state
	_stream_layers()


func _stream_layers() -> void:
	for roof in rooftops:
		roof.z_index = 120 + (roof.geometry.step_index - _first_roof) * 2
	for roof: Rooftop in _preview_roofs.values():
		roof.z_index = 120 + (roof.geometry.step_index - _first_roof) * 2
	for roof in _retired_roofs:
		roof.z_index = 120 + (roof.geometry.step_index - _first_roof) * 2


## Single source of truth for the decorative city layers. Ground (here),
## horizon and backdrop fade (Main) all follow this, in every mode.
func city_decor_active() -> bool:
	return city_decor_enabled and visible and CITY_GROUNDS.has(city_id) and route_id in DECOR_ROUTES


func city_ground() -> Node2D:
	return _city_ground if is_instance_valid(_city_ground) else null


## Aerial haze on every house while city decor is on (see roof_haze.gdshader).
func _sync_roof_haze() -> void:
	var on := city_decor_active()
	if on and _roof_haze == null:
		_roof_haze = ShaderMaterial.new()
		_roof_haze.shader = ROOF_HAZE_SHADER
	if on:
		_roof_haze.set_shader_parameter("clear_from", decor_horizon_solid + .09)
	if on == _roof_haze_on:
		return
	_roof_haze_on = on
	var all: Array = rooftops.duplicate()
	all.append_array(_preview_roofs.values())
	all.append_array(_retired_roofs)
	all.append_array(_v2_alt_roofs.values())
	for roof: Rooftop in all:
		if is_instance_valid(roof):
			roof.set_haze(_roof_haze if on else null)
			roof.set_grounded(SARAJEVO_GRADE if on else NAN)


func roof_haze_enabled() -> bool:
	return _roof_haze_on


func _sync_city_ground() -> void:
	_sync_roof_haze()
	if not city_decor_active():
		_free_city_ground()
		return
	if _city_ground == null or not is_instance_valid(_city_ground) or _city_ground.get_meta("city", "") != city_id:
		_free_city_ground()
		_city_ground = CITY_GROUNDS[city_id].new()
		_city_ground.name = "CityGround"
		_city_ground.set_meta("city", city_id)
		world.add_child(_city_ground)
		world.move_child(_city_ground, 0)
	var ground_roofs: Array[RooftopGeometry] = []
	if route_id == "v2":
		for r in rooftops:
			if is_instance_valid(r) and r.geometry != null:
				ground_roofs.append(r.geometry)
		for ar: Rooftop in _v2_alt_roofs.values():
			if is_instance_valid(ar) and ar.geometry != null:
				ground_roofs.append(ar.geometry)
	elif course == null and route_manager != null:
		ground_roofs = route_manager.roofs.duplicate()
	else:
		# A retired roof keeps its walkways, alleys and props while any of its
		# street (or the alley toward the next roof) is still below the top of
		# the horizon band; above it the details are fully faded out, so
		# dropping them is invisible. The floor itself is continuous.
		var chain: Array[Rooftop] = _retired_roofs.duplicate()
		chain.sort_custom(func(a: Rooftop, b: Rooftop) -> bool: return a.geometry.step_index < b.geometry.step_index)
		chain.append_array(rooftops)
		for k in chain.size():
			var geometry := chain[k].geometry
			if k < _retired_roofs.size() and _street_hidden(geometry) \
					and (k + 1 >= chain.size() or _street_hidden(chain[k + 1].geometry)):
				continue
			ground_roofs.append(geometry)
		# Preview roofs are art prefetch. Dress those near the run and any whose
		# street is on screen or about to scroll in, so a preview building is
		# never shown without its walkways.
		for roof: Rooftop in _preview_roofs.values():
			if roof.geometry.step_index <= index + 4 or _street_ahead(roof.geometry):
				ground_roofs.append(roof.geometry)
	ground_roofs.sort_custom(func(a: RooftopGeometry, b: RooftopGeometry) -> bool: return a.step_index < b.step_index)
	_city_ground.set_horizon(decor_horizon_top, decor_horizon_solid)
	_city_ground.configure(ground_roofs, _decor_origin_x, _decor_origin_y)


## True when the lowest street point of a house (its front corner plus the
## alley and prop margin) is above the horizon band, with a safety margin for
## the camera glide that follows a landing.
func _street_hidden(geometry: RooftopGeometry) -> bool:
	var corner := geometry.center + Vector2(geometry.def.width, geometry.def.depth) * 0.5 + Vector2(1.3, 1.3)
	var base: Vector2 = camera.world_to_view(Iso.project(corner, SARAJEVO_GRADE))
	return base.y < camera.view_size.y * (decor_horizon_top - 0.03)


## Street of a preview roof is on screen, or within about one jump below it
## (the camera follows the cat after each landing).
func _street_ahead(geometry: RooftopGeometry) -> bool:
	var corner := geometry.center - Vector2(geometry.def.width, geometry.def.depth) * 0.5
	var base: Vector2 = camera.world_to_view(Iso.project(corner, SARAJEVO_GRADE))
	return base.y < camera.view_size.y + 420.0 * camera.zoom


## Frees the decorative ground when decor is no longer active (Main calls
## this together with the horizon/fade update).
func release_city_decor() -> void:
	_sync_roof_haze()
	if not city_decor_active():
		_free_city_ground()


func _free_city_ground() -> void:
	if is_instance_valid(_city_ground):
		_city_ground.hide()
		if _city_ground.get_parent() != null:
			_city_ground.get_parent().remove_child(_city_ground)
		_city_ground.queue_free()
	_city_ground = null


func _cull_retired_roofs() -> void:
	# Removing an offscreen facade changes neither the view nor the landing data.
	for i in range(_retired_roofs.size() - 1, -1, -1):
		var roof := _retired_roofs[i]
		if camera.roof_screen_bounds(roof.geometry).end.y < -96.0:
			if camera.roof_intersects_view(roof.geometry):
				stream_visible_removals += 1
			if roof.geometry != null:
				_escape_instabilities.erase(roof.geometry.step_index)
			_retired_roofs.remove_at(i)
			world.remove_child(roof)
			roof.queue_free()


func _extend_endless() -> bool:
	var target := mini(index + ENDLESS_AHEAD, _challenge_total) if _challenge_total > 0 else index + ENDLESS_AHEAD
	while target >= _first_roof + rooftops.size():
		var geometry: RooftopGeometry = escape_course.next(rooftops.back().geometry, tuning) if escape_course != null else course.next(rooftops.back().geometry, tuning)
		if geometry == null:
			return false
		_add_roof(geometry)
	return true


func _advance_endless() -> bool:
	while _first_roof < index - ENDLESS_BEHIND:
		var old: Rooftop = rooftops.pop_front()
		_retired_roofs.append(old)
		_first_roof += 1
	if index % REBASE_INTERVAL == 0:
		var shift := _roof(index).geometry.center
		var pixels := Iso.project(shift)
		var shifted: Array = rooftops.duplicate()
		shifted.append_array(_preview_roofs.values())
		shifted.append_array(_retired_roofs)
		for roof: Rooftop in shifted:
			roof.geometry.center -= shift
			roof.geometry.landing_rect.position -= shift
			roof.geometry.landing_center -= shift
			roof.position -= pixels
			if roof.geometry != null and _escape_instabilities.has(roof.geometry.step_index):
				var instab: RoofInstability = _escape_instabilities[roof.geometry.step_index]
				if is_instance_valid(instab):
					instab.sync_base_position(Iso.project(roof.geometry.center, roof.geometry.elevation))
		current_ground -= shift
		_decor_origin_x += shift.x
		_decor_origin_y += shift.y
		camera.translate_origin(pixels)
		fx.translate_origin(pixels)
	var valid := _extend_endless()
	_sync_visual_runway()
	_cull_retired_roofs()
	_sync_city_ground()
	return valid


func _total_jumps() -> int:
	return _challenge_total if (course != null or escape_course != null) else maxi(0, rooftops.size() - 1)


func _at_route_end() -> bool:
	return _total_jumps() > 0 and index >= _total_jumps()


func stop_run() -> void:
	_active = false
	state = State.IDLE
	_pending_press = false
	input.set_enabled(false)
	Audio.stop_gameplay_loops()
	_cam_pending = -1.0
	fx.clear()
	if is_instance_valid(_v2_overlay):
		_v2_overlay.reset()
		_v2_overlay.visible = false
	if is_instance_valid(_v2_diorama):
		_v2_diorama.visible = false


## Leave the current run (e.g. back to the menu). The score still counts as a
## finished run for best-score purposes, but no end screen is emitted.
func abandon_run() -> void:
	if not _active:
		return
	_finish_run("quit", false)


func is_running() -> bool:
	return _active


func can_pause() -> bool:
	return _active


func set_paused(paused: bool) -> void:
	if not _active:
		return
	if paused:
		# Drop any held pointer and cancel a charge in progress so pausing (or
		# losing focus) can never leave the cat stuck charging on resume.
		input.force_release()
		_pending_press = false
		if state == State.CHARGING:
			_abort_charge()
		Audio.stop_gameplay_loops()
		process_mode = Node.PROCESS_MODE_DISABLED
	else:
		process_mode = Node.PROCESS_MODE_INHERIT
		if state == State.AIRBORNE:
			Audio.start_air()


func _clear_world() -> void:
	_free_city_ground()
	_escape_instabilities.clear()
	for old: Rooftop in _preview_roofs.values():
		old.queue_free()
	_preview_roofs.clear()
	for old in _retired_roofs:
		old.queue_free()
	_retired_roofs.clear()
	for old_alt: Rooftop in _v2_alt_roofs.values():
		if is_instance_valid(old_alt):
			old_alt.queue_free()
	_v2_alt_roofs.clear()
	for r in rooftops:
		if is_instance_valid(r):
			r.queue_free()
	rooftops.clear()
	fx.clear()
	if is_instance_valid(_v2_overlay):
		_v2_overlay.reset()
		_v2_overlay.visible = false
	if is_instance_valid(_v2_diorama):
		_v2_diorama.configure([], false)
		_v2_diorama.visible = false
	if is_instance_valid(journey_destination):
		journey_destination.queue_free()
	journey_destination = null
	world.modulate = Color.WHITE


func camera_pan() -> Vector2:
	if not _active:
		return Vector2.ZERO
	return camera.pan()


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------
func _on_pressed() -> void:
	if not _active:
		return
	match state:
		State.IDLE:
			# On KROVOVI 2.0 branching steps, tapping directly on the unselected
			# branch roof toggles target selection cleanly without misfiring a jump.
			if route_id == "v2" and has_v2_branch_choice() and input.last_press_pos != Vector2.INF:
				if _hit_unselected_v2_branch(input.last_press_pos):
					toggle_v2_branch()
					input.force_release()
					return
			_begin_charge()
		State.AIRBORNE:
			# Hold through the landing: if the pointer is still down when the
			# cat lands, the next charge starts on contact (see _land_success).
			# Releasing before the landing cancels it (_on_released).
			_pending_press = true
		State.LANDING, State.PERFECT:
			# No pause after a landing: an early press starts the next charge
			# at once instead of waiting out the landing pose. At the route
			# end the landing pose still leads into the celebration.
			if not _at_route_end():
				_begin_charge()
		State.TEETER:
			if ledge_saves_left > 0:
				_perform_ledge_save()


## Starts a charge from a fresh press. Callers guarantee the cat is on a roof,
## the run is live and this is not the final roof.
func _begin_charge() -> void:
	state = State.CHARGING
	_pending_press = false
	if not ranked_ticket.is_empty():
		_rank_press = Time.get_ticks_msec() - _rank_started_ms
	state_time = 0.0
	_hold = 0.0
	charge_timer.max_time = tuning.max_charge_time
	charge_timer.press()
	_charge_ratio = 0.0
	_full_announced = false
	_face_next_jump()
	cat.set_charge(0.0)
	cat.set_state(Cat.State.CHARGING)
	Audio.start_charge()
	_refresh_hints()


func _on_released() -> void:
	if state == State.AIRBORNE:
		# A press let go before the landing does not carry over to the next roof.
		_pending_press = false
	if state == State.CHARGING:
		if not ranked_ticket.is_empty() and _rank_press >= 0:
			var released := Time.get_ticks_msec() - _rank_started_ms
			_hold = minf((released - _rank_press) / 1000.0, tuning.max_charge_time)
			ranked_inputs.append([_rank_press, released])
			_rank_press = -1
		else:
			# A release that waited through a stall is handled before the
			# next charge tick: count the time since the last tick.
			_hold = charge_timer.release()
			_charge_ratio = tuning.charge_ratio(_hold)
		_launch_jump()


func _on_cancelled() -> void:
	# Interrupted touch, focus loss or an overlapping pointer: abort the charge
	# without jumping so the cat is never lost to a stray gesture.
	_pending_press = false
	if state == State.CHARGING:
		_abort_charge()


func _abort_charge() -> void:
	_rank_press = -1
	Audio.stop_charge()
	_hold = 0.0
	_charge_ratio = 0.0
	fx.set_charge_ring(false)
	if is_instance_valid(_v2_overlay):
		_v2_overlay.charging = false
	cat.set_charge(0.0)
	cat.set_state(Cat.State.IDLE)
	state = State.IDLE
	state_time = 0.0
	_refresh_hints()


# ---------------------------------------------------------------------------
# Jump
# ---------------------------------------------------------------------------
func _next_roof() -> RooftopGeometry:
	var next := _next_roof_node()
	return next.geometry if next != null else null


## Edge relief the landing rule gives the current jump (the first two jumps
## of the Classic route are a little more forgiving at the rim).
func landing_relief() -> float:
	var intro := route_id == "main" or (route_id == "journey" and journey_level.intro_relief) \
		or (route_id == "v2" and v2_level != null and v2_level.intro_onboarding)
	return EARLY_EDGE_RELIEF if intro and index < 2 else 0.0


func _next_center_distance() -> float:
	var next := _next_roof()
	if next == null:
		return 0.0
	return current_ground.distance_to(next.landing_center)


func _face_next_jump(instant: bool = false) -> void:
	var next := _next_roof()
	if next == null:
		return
	var delta := next.landing_center - current_ground
	var dz := next.elevation - _current_elevation()
	var screen := Iso.project(delta, dz)
	if absf(screen.x) > 2.0:
		var want := 1.0 if screen.x > 0.0 else -1.0
		if instant:
			cat.snap_facing(want)
		else:
			cat.facing = want
		if shadow != null:
			shadow.facing = want


func _launch_jump() -> void:
	var held := clampf(_hold, 0.0, tuning.max_charge_time)
	last_launch_hold = held
	last_launch_ratio = tuning.charge_ratio(held)
	launches += 1
	var distance := tuning.distance_for_charge(held)
	var next := _next_roof()
	var from := current_ground
	var dir := Vector2.RIGHT
	if next != null:
		var delta := next.landing_center - from
		if delta.length() > 0.0001:
			dir = delta.normalized()
	# Face the direction of travel on screen.
	var screen_dir := Iso.project(dir, 0.0)
	if absf(screen_dir.x) > 2.0:
		var dir_sign := 1.0 if screen_dir.x > 0.0 else -1.0
		cat.snap_facing(dir_sign)
		if shadow != null:
			shadow.facing = dir_sign

	_flight_from_elevation = _current_elevation()
	_flight_to_elevation = next.elevation if next != null else _flight_from_elevation
	var dz := _flight_to_elevation - _flight_from_elevation
	_flight_from = from
	_flight_dir = dir
	_flight_dist = distance
	# Climbing onto a taller building boosts apex to clear the roof edge;
	# dropping onto a lower building extends air time slightly for natural gravity.
	_flight_apex = tuning.apex_for_distance(distance) + maxf(0.0, dz) * 0.36
	_flight_time = maxf(tuning.air_time_for_distance(distance) + maxf(0.0, -dz) * 0.045, 0.12)
	_flight_t = 0.0
	_landing_ground = JumpCalculator.landing_point(from, dir, distance)

	state = State.AIRBORNE
	_pending_press = false
	state_time = 0.0
	if EscapeRules.is_escape_route(route_id):
		# Timer never runs while airborne; the unstable roof we just leapt off
		# collapses dramatically behind the cat without moving the camera.
		escape_elapsed = 0.0
		escape_deadline = INF
		escape_grace = 0.0
		_escape_stage = -1
		if index >= 1:
			var left_instab: RoofInstability = _escape_instabilities.get(index)
			if is_instance_valid(left_instab):
				left_instab.trigger_collapse()
				Audio.play_escape_collapse()
		_emit_escape_state()
	fx.set_charge_ring(false)
	if is_instance_valid(_v2_overlay):
		_v2_overlay.charging = false
	cat.set_charge(0.0)
	cat.flight_progress = 0.0
	cat.set_state(Cat.State.TAKEOFF)
	Audio.stop_charge()
	Audio.play_sfx("takeoff", 0.05, -3.0, 0.95 + 0.2 * tuning.distance_norm(distance))
	Audio.start_air()
	_refresh_hints()


func _update_airborne(delta: float) -> void:
	_flight_t += delta
	var k := clampf(_flight_t / _flight_time, 0.0, 1.0)
	cat.flight_progress = k
	var arc := JumpCalculator.arc_point(_flight_from, _flight_dir, _flight_dist, _flight_apex, k)
	var ground: Vector2 = arc["ground"]
	var z: float = arc["z"]
	var surface := lerpf(_flight_from_elevation, _flight_to_elevation, k)
	cat.position = Iso.project(ground, surface + z)
	# Trajectory-aligned pitch including real building elevation slope.
	var dz_rate := (_flight_to_elevation - _flight_from_elevation) / maxf(_flight_time, 0.12)
	var vz := JumpCalculator.vertical_speed(_flight_apex, _flight_time, k) + dz_rate
	var vh := maxf(_flight_dist / _flight_time, 2.5)
	var pitch := clampf(atan2(vz * 0.42, vh), -0.38, 0.38)
	cat.rotation = -pitch * cat.facing
	shadow.position = Iso.project(ground, surface)
	shadow.amount = clampf(1.0 - z / (_flight_apex * 1.9), 0.22, 1.0)
	shadow.foot_scale = clampf(1.0 - z * 0.16, 0.5, 1.0)
	var active_streak := maxi(score.consecutive, v2_flow.streak) if (route_id == "v2" or EscapeRules.is_escape_route(route_id)) else score.consecutive
	fx.trail_step(cat.position, _run_trail, active_streak, delta)
	if cat.state == Cat.State.TAKEOFF and _flight_t > 0.08:
		cat.set_state(Cat.State.AIRBORNE)
	if _flight_t >= _flight_time:
		_resolve_landing()


func _resolve_landing() -> void:
	var next := _next_roof()
	if next == null:
		return
	var result := LandingEvaluator.evaluate(_landing_ground, next, tuning, _flight_dir, landing_relief())
	_failure_reason = result.failure_key()
	landings += 1
	last_landing = LandingEvaluator.Outcome.keys()[result.outcome]
	Audio.stop_air()
	cat.rotation = 0.0
	cat.position = Iso.project(_landing_ground, _flight_to_elevation)
	shadow.position = Iso.project(_landing_ground, _flight_to_elevation)
	shadow.amount = 1.0
	shadow.foot_scale = 1.0
	_charge_ratio = 0.0

	match result.outcome:
		LandingEvaluator.Outcome.PERFECT, LandingEvaluator.Outcome.NORMAL:
			_land_success(result)
		LandingEvaluator.Outcome.TEETER:
			_land_teeter(result)
		_:
			_start_fall(_landing_ground, _flight_dir, result.radial_dir)


func _land_success(result: LandingEvaluator.LandingResult) -> void:
	var perfect := result.outcome == LandingEvaluator.Outcome.PERFECT
	var ground := result.resolved_ground
	current_ground = ground
	var landed_on_alt := route_id == "v2" and _v2_selected_alt and _v2_alt_roofs.has(index + 1)
	index += 1
	if route_id == "v2":
		if _v2_alt_roofs.has(index):
			_v2_on_alt_at_step[index] = landed_on_alt
			if landed_on_alt:
				_v2_branches_taken += 1
			var alt_r: Rooftop = _v2_alt_roofs[index]
			if is_instance_valid(alt_r):
				alt_r.set_jump_target(false)
		_v2_selected_alt = false
	_roof(index).set_jump_target(false)
	if (course != null or escape_course != null) and not _advance_endless():
		_finish_run("course_unavailable", true)
		return
	var next := _roof(index + 1)
	if next != null:
		next.set_jump_target(true)
	_face_next_jump()
	_update_passed_roof_depth()
	ground = current_ground
	state_time = 0.0
	cat.position = Iso.project(ground, _current_elevation())
	shadow.position = Iso.project(ground, _current_elevation())
	var feet := Iso.project(ground, _current_elevation())
	var gained := 0
	var bonus := 0
	var streak_count := 0

	var outcome := score.register_landing(perfect)
	gained = int(outcome["gained"])
	bonus = int(outcome["bonus"])
	if route_id == "v2" or EscapeRules.is_escape_route(route_id):
		var f_ev := v2_flow.register_landing(perfect)
		var surge := int(f_ev.get("surge_bonus", 0))
		if surge > 0:
			score.score += surge
			gained += surge
		cat.flow_tier = v2_flow.tier
		if bool(f_ev.get("just_activated", false)) or bool(f_ev.get("just_radiant", false)):
			Audio.play_v2_flow(v2_flow.tier)
			fx.fever_burst(feet + Vector2(0, -10), maxi(1, v2_flow.tier - 2))
			fx.popup(Loc.t("v2.flow.radiant" if v2_flow.is_radiant() else "v2.flow.active"), feet + Vector2(0.0, -96.0), Color("ffe58f"), 28, 0.08)
		if route_id == "v2":
			_resolve_v2_roof_interactions(index, landed_on_alt, ground, feet)
		else:
			_activate_escape_roof(index)

	if perfect:
		streak_count = score.consecutive
		state = State.PERFECT
		cat.set_state(Cat.State.PERFECT)
		Audio.play_landing(true)
		Audio.play_perfect_streak(score.consecutive)
		camera.pulse(1.35 if bonus > 0 else 1.0)
		fx.dust(feet, 1.0)
		fx.perfect(feet + Vector2(0, -8))
	else:
		state = State.LANDING
		cat.set_state(Cat.State.LANDING)
		Audio.play_landing(false)
		fx.dust(feet, 0.8)

	var gain_text := Loc.t("feedback.gain", [gained])
	fx.popup(gain_text, feet + Vector2(0.0, -52.0), Pal.AMBER if perfect else Pal.CREAM, 34 if perfect else 28)
	if bonus > 0:
		Audio.play_sfx("perfect_combo", 0.02, -1.0)
		fx.bonus_confetti(feet + Vector2(0.0, -16.0))
		fx.fever_burst(feet + Vector2(0.0, -8.0), maxi(1, score.consecutive / 3))
		fx.popup(Loc.t("feedback.gain", [bonus]), feet + Vector2(74.0, -78.0), Pal.CREAM, 30, 0.12)
	Audio.haptic("perfect" if perfect else "landing")

	# Live best announcement.
	if not _best_announced and score.score > _best_at_start:
		_best_announced = true
		Audio.play_sfx("new_best", 0.02, -2.0)

	# Tutorial completion and gentle hints for the first jumps.
	if route_id == "v2":
		if index >= 1 and _tutorial:
			_tutorial = false
		if v2_level != null and v2_level.intro_onboarding and index == 1:
			_hint = "v2.hint.center"
		elif has_v2_branch_choice():
			_hint = "v2.hint.branch"
		else:
			_hint = ""
	elif EscapeRules.is_escape_route(route_id):
		if index == 1:
			_hint = "escape.hint.cracking"
		else:
			_hint = ""
	else:
		if index == 1 and _tutorial and not Save.is_tutorial_done():
			Save.mark_tutorial_done()
			_tutorial = false
		if _first_run and index == 1:
			_hint = "hint.perfect"
		elif _first_run and index == 2:
			_hint = "hint.streak"
		else:
			_hint = ""

	_emit_score()
	if route_id == "v2":
		_sync_v2_overlay()
		_emit_v2_state()
	elif EscapeRules.is_escape_route(route_id):
		_emit_escape_state()
	# Score/banner signals after the base numbers have been updated.
	if perfect:
		perfect_feedback.emit(streak_count, bonus)

	# Start the glide at contact, not after the player can already charge.
	var at_end := _at_route_end()
	if at_end:
		_cam_pending = 0.34
	else:
		_cam_pending = -1.0
		camera.set_target(_camera_roofs())
	# A pointer held through the flight begins the next charge on contact, so
	# a chained jump has no landing pause. At the route end the landing pose
	# leads into the celebration instead.
	var held_through := _pending_press
	_pending_press = false
	if held_through and not at_end:
		_begin_charge()
	_refresh_hints()


func _land_teeter(result: LandingEvaluator.LandingResult) -> void:
	_pending_press = false
	state = State.TEETER
	state_time = 0.0
	_charge_ratio = 0.0
	cat.position = Iso.project(result.resolved_ground, _flight_to_elevation)
	shadow.position = Iso.project(result.resolved_ground, _flight_to_elevation)
	cat.set_state(Cat.State.TEETER)
	Audio.play_sfx("teeter", 0.04, -2.0)
	Audio.haptic("landing")
	camera.bump(0.8)
	var rim_pos := Iso.project(result.resolved_ground, _flight_to_elevation)
	fx.teeter(rim_pos)
	_teeter_ground = result.resolved_ground
	_teeter_out = result.radial_dir
	if ledge_saves_left > 0:
		_hint = "ledge.tap_prompt"
		fx.popup(Loc.t("ledge.tap_prompt"), rim_pos + Vector2(0.0, -64.0), Pal.AMBER, 30)
	_refresh_hints()


func _perform_ledge_save() -> void:
	var next := _next_roof()
	if next == null:
		return
	ledge_saves_left = maxi(0, ledge_saves_left - 1)
	fx.set_charge_ring(false)
	cat.rotation = 0.0
	var safe_rect := next.landing_rect.grow(-tuning.edge_safe)
	if safe_rect.size.x <= 0.05 or safe_rect.size.y <= 0.05:
		safe_rect = next.landing_rect
	var pulled := _teeter_ground - _teeter_out * 0.44
	pulled.x = clampf(pulled.x, safe_rect.position.x, safe_rect.end.x)
	pulled.y = clampf(pulled.y, safe_rect.position.y, safe_rect.end.y)
	var saved_result := LandingEvaluator.LandingResult.new()
	saved_result.outcome = LandingEvaluator.Outcome.NORMAL
	saved_result.resolved_ground = pulled
	_hint = ""
	_land_success(saved_result)
	var feet := Iso.project(pulled, _current_elevation())
	fx.dust(feet, 1.15)
	fx.popup(Loc.t("ledge.saved"), feet + Vector2(0.0, -88.0), Pal.AMBER, 32)
	camera.pulse(0.95)
	Audio.haptic("perfect")


func _start_fall(ground: Vector2, drift_dir: Vector2, radial: Vector2) -> void:
	_pending_press = false
	fx.set_charge_ring(false)
	if route_id == "v2":
		v2_flow.register_fall()
		cat.flow_tier = 0
		if is_instance_valid(_v2_overlay):
			_v2_overlay.charging = false
			_v2_overlay.show_miss_marker(Iso.project(ground, _flight_to_elevation), _failure_reason)
		_emit_v2_state()
	elif EscapeRules.is_escape_route(route_id):
		v2_flow.register_fall()
		cat.flow_tier = 0
		_emit_escape_state()
	state = State.FALLING
	state_time = 0.0
	_fall_t = 0.0
	_fall_ground = ground - drift_dir * 0.2
	_fall_dir = radial if radial.length() > 0.01 else drift_dir
	cat.position = Iso.project(_fall_ground, _flight_to_elevation)
	shadow.position = Iso.project(_fall_ground, _flight_to_elevation)
	cat.set_state(Cat.State.FALLING)
	Audio.stop_air()
	Audio.play_sfx("fall", 0.05, -2.0)
	Audio.haptic("fall")
	if _failure_reason != "roof_collapsed":
		camera.bump(0.55)
	_refresh_hints()


# ---------------------------------------------------------------------------
# Per-frame update
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not _active:
		return
	state_time += delta

	if _cam_pending > 0.0:
		_cam_pending -= delta
		if _cam_pending <= 0.0:
			camera.set_target(_camera_roofs())

	camera.update(delta)

	match state:
		State.CHARGING:
			_update_charge(delta)
		State.AIRBORNE:
			_update_airborne(delta)
		State.LANDING:
			if state_time >= LANDING_HOLD:
				if _at_route_end():
					_start_celebration()
				else:
					_enter_idle()
		State.PERFECT:
			if state_time >= PERFECT_HOLD:
				if _at_route_end():
					_start_celebration()
				else:
					_enter_idle()
		State.TEETER:
			# Wobble on the rim, then slip off (unless the player taps to grab!).
			var wob := sin(state_time * 19.0) * 0.085 * clampf(1.0 - state_time / 1.6, 0.2, 1.0)
			cat.rotation = wob * cat.facing
			var rim_pos := Iso.project(_teeter_ground, _flight_to_elevation)
			cat.position = rim_pos
			if ledge_saves_left > 0:
				fx.set_charge_ring(true, rim_pos, 1.0 - clampf(state_time / TEETER_TIME, 0.0, 1.0))
			if state_time >= TEETER_TIME:
				fx.set_charge_ring(false)
				cat.rotation = 0.0
				_hint = ""
				_start_fall(_teeter_ground, _teeter_out, _teeter_out)
		State.FALLING:
			_update_falling(delta)
		State.CELEBRATING:
			if state_time >= CELEBRATE_TIME:
				_finish_run("complete", true)

	if EscapeRules.is_escape_route(route_id):
		_update_escape_instability(delta)

	if state == State.IDLE or state == State.CHARGING:
		camera.ensure_roofs_visible(_camera_roofs())
	_cull_retired_roofs()
	camera.apply(world)


func _update_charge(delta: float) -> void:
	_hold = charge_timer.tick(delta)
	_charge_ratio = tuning.charge_ratio(_hold)
	cat.set_charge(_charge_ratio)
	# Subtle elevation aim lean: look slightly up toward tall towers, down toward low roofs.
	var next := _next_roof()
	if next != null:
		var dz := next.elevation - _current_elevation()
		var aim_tilt := clampf(dz * 0.09, -0.11, 0.13) * _charge_ratio
		cat.rotation = -aim_tilt * cat.facing
	fx.set_charge_ring(true, Iso.project(current_ground, _current_elevation()), _charge_ratio)
	if route_id == "v2" and is_instance_valid(_v2_overlay) and next != null:
		var dist := tuning.distance_for_charge(_hold)
		var dvec := next.landing_center - current_ground
		var dir := dvec.normalized() if dvec.length() > 0.0001 else Vector2.RIGHT
		_v2_overlay.charging = true
		_v2_overlay.cat_ground = current_ground
		_v2_overlay.cat_elev = _current_elevation()
		_v2_overlay.charge_ratio = _charge_ratio
		_v2_overlay.guide_alpha = _v2_guide_alpha()
		_v2_overlay.charge_preview_ground = JumpCalculator.landing_point(current_ground, dir, dist)
		_v2_overlay.charge_preview_elev = next.elevation
	Audio.update_charge(_charge_ratio)
	if _charge_ratio >= 0.999 and not _full_announced:
		_full_announced = true
		Audio.haptic("charge_full")


func _update_passed_roof_depth() -> void:
	var cur_z := _current_elevation()
	var list: Array = rooftops.duplicate()
	list.append_array(_v2_alt_roofs.values())
	for r: Rooftop in list:
		if not is_instance_valid(r) or r.geometry == null:
			continue
		if r.geometry.step_index < index:
			var tall_behind := r.geometry.elevation > cur_z + 0.35
			r.modulate = Color(0.88, 0.88, 0.94, 0.86 if tall_behind else 0.95)
		else:
			r.modulate = Color.WHITE


func _enter_idle() -> void:
	state = State.IDLE
	_pending_press = false
	state_time = 0.0
	cat.rotation = 0.0
	cat.set_charge(0.0)
	cat.set_state(Cat.State.IDLE)
	_face_next_jump()
	if route_id == "v2":
		_sync_v2_overlay()
		_emit_v2_state()
	_refresh_hints()


func _start_celebration() -> void:
	state = State.CELEBRATING
	_pending_press = false
	state_time = 0.0
	cat.set_state(Cat.State.CELEBRATE)
	Audio.play_sfx("complete", 0.0, -1.0)
	fx.bonus_confetti(Iso.project(current_ground, _current_elevation()) + Vector2(0.0, -30.0))
	Audio.haptic("perfect")
	if is_instance_valid(journey_destination):
		journey_destination.arrive()
	if route_id == "v2" and is_instance_valid(_v2_overlay):
		_v2_overlay.trigger_sebilj_arrival()
	_refresh_hints()


func _update_falling(delta: float) -> void:
	_fall_t += delta
	var t := _fall_t
	var z := -8.4 * t * t
	var drift := minf(t * 1.5, 1.4)
	var ground := _fall_ground + _fall_dir * drift
	cat.position = Iso.project(ground, _flight_to_elevation + z)
	cat.rotation = cat.facing * minf(t * 1.15, 0.85)
	shadow.amount = clampf(1.0 - t * 2.2, 0.0, 1.0)
	shadow.position = Iso.project(ground, _flight_to_elevation)
	if t >= FALL_TIME:
		_finish_run("fall", true)


func can_revive(context: String) -> bool:
	return not _active and state == State.FALLING and not assisted and route_id in ["endless", "journey", EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH] and ranked_ticket.is_empty() and index > 0 and not context.is_empty() and context == revive_context


func revive_practice(context: String) -> bool:
	if not can_revive(context):
		return false
	revive_context = ""
	assisted = true
	if route_id == "endless":
		_best_at_start = int(Save.get_value("assisted_best_score"))
	elif EscapeRules.is_escape_route(route_id):
		_best_at_start = EscapeBook.best_score(Collection.escape(), route_id, true)
	score.streak = 0
	score.consecutive = 0
	v2_flow.reset()
	cat.flow_tier = 0
	_failure_reason = ""
	_fall_t = 0.0
	_hold = 0.0
	_charge_ratio = 0.0
	_pending_press = false
	_tutorial = false
	_hint = ""
	fx.clear()
	process_mode = Node.PROCESS_MODE_INHERIT
	_active = true
	if EscapeRules.is_escape_route(route_id):
		# Restore the last safe rooftop cleanly and grant a calm restart grace window
		# before cracks resume (never insta-collapses the player on revive!).
		var cur_r := _roof(index)
		var next_r := _roof(index + 1)
		if cur_r != null:
			current_ground = cur_r.geometry.landing_center
		var grace := EscapeRules.revive_grace_window(escape_variant())
		escape_elapsed = 0.0
		escape_grace = grace
		_escape_stage = -1
		escape_deadline = EscapeRules.compute_deadline(
			index,
			cur_r.geometry if cur_r != null else null,
			next_r.geometry if next_r != null else null,
			tuning,
			escape_variant(),
			0
		)
		var instab: RoofInstability = _escape_instabilities.get(index)
		if is_instance_valid(instab):
			instab.reset_safe(grace)
	_set_cat_ground(current_ground,0.0)
	shadow.amount = 1.0
	shadow.foot_scale = 1.0
	camera.set_target(_camera_roofs(),true)
	camera.apply(world)
	input.set_enabled(true)
	_enter_idle()
	_emit_score()
	if EscapeRules.is_escape_route(route_id):
		_emit_escape_state()
	return true


func _finish_run(kind: String, emit_signal: bool) -> void:
	if not _active:
		return
	_active = false
	_pending_press = false
	input.set_enabled(false)
	Audio.stop_gameplay_loops()
	fx.set_charge_ring(false)
	if is_instance_valid(_v2_overlay):
		_v2_overlay.charging = false
	_cam_pending = -1.0
	var completed := kind == "complete"
	var is_escape := EscapeRules.is_escape_route(route_id)
	var is_legacy_mode := not assisted and route_id in ["main", "bonus", "endless"]
	var summary := Save.submit_run(score.score, score.perfects, completed, route_id) if is_legacy_mode else {
		"score": score.score, "previous_best": _best_at_start, "best": maxi(_best_at_start, score.score), "new_record": score.score > _best_at_start,
	}
	summary.merge({
		"route_id": route_id, "failure_reason": _failure_reason if kind == "fall" else "",
		"perfects": score.perfects, "normals": score.normals, "jumps": index, "total_jumps": _total_jumps(), "kind": kind,
		"city": city_id, "cat": _run_cat, "scarf": _run_scarf,
	})
	if course != null:
		summary["seed"] = course.seed_value
		summary["ruleset"] = EndlessCourse.RULESET
		summary["period"] = _challenge_id
	elif escape_course != null:
		summary["seed"] = escape_course.seed_value
		summary["escape_variant"] = EscapeRules.route_for_variant(escape_course.variant)
	summary["assisted"] = assisted
	if assisted and route_id == "endless" and score.score > _best_at_start and kind == "fall":
		Save.set_value("assisted_best_score",score.score)
	var grants := {"total": 0, "base": 0, "daily": 0, "new_achievements": []}
	if route_id != "v2" and not is_escape:
		grants = Collection.finish(_collection_run if (not assisted or (route_id == "journey" and completed)) else 0, {
			"mode": route_id, "roofs": index, "perfects": score.perfects, "streak": score.best_streak, "combos": score.combos,
			"score": score.score, "record": summary["new_record"], "ended": kind, "period": _challenge_id, "week": _start_week, "city": city_id,
		}, int(Time.get_unix_time_from_system()))
	if route_id == "journey" and kind in ["complete", "fall"]:
		journey_result = Collection.record_journey(journey_level, {
			"completed": completed, "score": score.score, "perfects": score.perfects, "streak": score.best_streak,
		})
		summary["journey"] = journey_result
		summary["level_id"] = String(journey_level.id)
		if completed:
			summary["best"] = int(journey_result.best)
			summary["new_record"] = bool(journey_result.new_record)
		else:
			summary["new_record"] = false
	elif is_escape and kind in ["complete", "fall"]:
		escape_result = Collection.record_escape(route_id, score.score, index, assisted)
		summary["escape"] = escape_result
		summary["best"] = int(escape_result.best)
		summary["previous_best"] = int(escape_result.previous_best)
		summary["new_record"] = bool(escape_result.new_record)
	elif route_id == "v2" and v2_level != null and kind in ["complete", "fall"]:
		var v2_run := {
			"completed": completed,
			"score": score.score,
			"perfects": score.perfects,
			"jumps": index,
			"peak_flow_streak": v2_flow.peak_streak,
			"peak_flow_tier": v2_flow.peak_tier,
			"flow_activations": v2_flow.activations,
			"collectibles": _v2_collectibles_got,
			"collectibles_total": v2_level.total_collectibles(),
			"lanterns_lit": _v2_lanterns_lit,
			"lanterns_total": v2_level.total_lanterns(),
			"branches_taken": _v2_branches_taken,
		}
		v2_result = Collection.record_v2(v2_level, v2_run)
		summary["v2"] = v2_result
		summary["v2_run"] = v2_run
		summary["level_id"] = v2_level.id
		if completed:
			summary["best"] = int(v2_result.best)
			summary["new_record"] = bool(v2_result.new_record)
		else:
			summary["new_record"] = false
	summary["coins_earned"] = int(grants.total)
	summary["base_coins"] = int(grants.get("base", 0))
	summary["challenge_reward"] = int(grants.get("daily", 0))
	summary["grants"] = grants
	if kind == "fall" and not assisted and route_id in ["endless", "journey", EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH] and ranked_ticket.is_empty() and index > 0:
		revive_context = Online.uid_request_id()
	else:
		revive_context = ""
	if revive_context.is_empty():
		Collection.consume_trials()
	if not assisted and not ranked_ticket.is_empty() and kind in ["fall","complete"]:
		Online.submit_replay(ranked_ticket, ranked_inputs)
	if emit_signal:
		for ach_id: Variant in grants.get("new_achievements", []):
			achievement_unlocked.emit(str(ach_id))
		_refresh_hints()
		run_ended.emit(kind, summary)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _current_elevation() -> float:
	var current := _current_roof()
	return current.geometry.elevation if current != null else 0.0


func _set_cat_ground(ground: Vector2, z: float) -> void:
	var surface := _current_elevation()
	cat.position = Iso.project(ground, surface + z)
	shadow.position = Iso.project(ground, surface)


func _emit_score() -> void:
	var best := maxi(_best_at_start, score.score)
	score_changed.emit(score.score, best)
	progress_changed.emit(index, _total_jumps(), score.perfects)


func _refresh_hints() -> void:
	var on_ground := state == State.IDLE or state == State.CHARGING
	var tutorial_visible := _tutorial and on_ground
	var tutorial_text := Loc.t("v2.tutorial.first_jump" if route_id == "v2" else "tutorial.hold_release") if tutorial_visible else ""
	var hint_text := Loc.t(_hint) if (_hint != "" and on_ground) else ""
	hints_changed.emit(tutorial_visible, tutorial_text, hint_text)


## Current charge ratio (0..1); exposed for screenshots and tests.
func charge_ratio() -> float:
	return _charge_ratio


# ---------------------------------------------------------------------------
# KROVOVI 2.0 interactive mechanics (branching, charms, lanterns, guide, HUD)
# ---------------------------------------------------------------------------
func has_v2_branch_choice() -> bool:
	return route_id == "v2" and _v2_alt_roofs.has(index + 1) and not _at_route_end()


func is_v2_alt_selected() -> bool:
	return has_v2_branch_choice() and _v2_selected_alt


func set_v2_branch(use_alt: bool) -> bool:
	if not _active or state != State.IDLE or not has_v2_branch_choice():
		return false
	if _v2_selected_alt == use_alt:
		return false
	_v2_selected_alt = use_alt
	var pri := _roof(index + 1)
	var alt_r: Rooftop = _v2_alt_roofs.get(index + 1)
	if pri != null:
		pri.set_jump_target(not _v2_selected_alt)
	if is_instance_valid(alt_r):
		alt_r.set_jump_target(_v2_selected_alt)
	_face_next_jump()
	Audio.play_v2_branch_toggle()
	Audio.haptic("ui")
	_sync_v2_overlay()
	_emit_v2_state()
	return true


func toggle_v2_branch() -> bool:
	return set_v2_branch(not _v2_selected_alt)


func _hit_unselected_v2_branch(screen_pos: Vector2) -> bool:
	if not has_v2_branch_choice():
		return false
	var unselected: Rooftop = _roof(index + 1) if _v2_selected_alt else (_v2_alt_roofs[index + 1] as Rooftop)
	if not is_instance_valid(unselected):
		return false
	var bounds := camera.roof_screen_bounds(unselected.geometry).grow(24.0)
	return bounds.has_point(screen_pos)


func _v2_guide_alpha() -> float:
	if route_id != "v2" or v2_level == null:
		return 0.0
	if bool(Save.get_value("v2_charge_guide")):
		return 0.85
	if v2_level.intro_onboarding:
		const FADE := [1.0, 0.55, 0.25]
		return FADE[index] if index < FADE.size() else 0.0
	return 0.0


func _resolve_v2_roof_interactions(step_i: int, on_alt: bool, land_ground: Vector2, feet_px: Vector2) -> void:
	for c: Dictionary in _v2_collectibles:
		if bool(c.get("collected", false)):
			continue
		if int(c.step_index) != step_i or bool(c.on_alt) != on_alt:
			continue
		var rad := V2Level.COLLECT_RADIUS
		if bool(c.get("flow_bonus", false)) and v2_flow.is_active():
			rad = 1.65
		if land_ground.distance_to(c.ground as Vector2) <= rad:
			c["collected"] = true
			_v2_collectibles_got += 1
			score.score += 3
			Audio.play_v2_charm()
			var cpos := Iso.project(c.ground as Vector2, float(c.elevation))
			fx.perfect(cpos + Vector2(0, -18))
			fx.popup(Loc.t("v2.popup.charm"), cpos + Vector2(0, -64), Color("ffd97d"), 28, 0.04)

	for l: Dictionary in _v2_lanterns:
		if bool(l.get("lit", false)):
			continue
		if int(l.step_index) != step_i or bool(l.on_alt) != on_alt:
			continue
		l["lit"] = true
		_v2_lanterns_lit += 1
		score.score += 2
		Audio.play_v2_lantern(_v2_lanterns_lit)
		var lpos := Iso.project(l.ground as Vector2, float(l.elevation))
		fx.fever_burst(lpos + Vector2(0, -34), 1)
		fx.popup(Loc.t("v2.popup.lantern", [_v2_lanterns_lit, _v2_lanterns.size()]), feet_px + Vector2(0, -82), Color("ffb85c"), 26, 0.06)
		if is_instance_valid(_v2_diorama) and not _v2_lanterns.is_empty():
			_v2_diorama.set_bazaar_warmth(float(_v2_lanterns_lit) / float(_v2_lanterns.size()))


func _sync_v2_overlay() -> void:
	if not is_instance_valid(_v2_overlay) or route_id != "v2":
		return
	_v2_overlay.cat_ground = current_ground
	_v2_overlay.cat_elev = _current_elevation()
	_v2_overlay.flow_tier = v2_flow.tier
	_v2_overlay.guide_alpha = _v2_guide_alpha()
	var pri := _roof(index + 1)
	var alt_r: Rooftop = _v2_alt_roofs.get(index + 1)
	var pri_g: RooftopGeometry = pri.geometry if (pri != null and not _at_route_end()) else null
	var alt_g: RooftopGeometry = alt_r.geometry if (is_instance_valid(alt_r) and not _at_route_end()) else null
	_v2_overlay.set_targets(pri_g, alt_g, _v2_selected_alt)


func v2_snapshot() -> Dictionary:
	var pri_lbl := Loc.t("v2.branch.safe_btn")
	var alt_lbl := Loc.t("v2.branch.risk_btn")
	if v2_level != null and index + 1 < v2_level.steps.size():
		var next_step := v2_level.steps[index + 1]
		pri_lbl = Loc.t(next_step.primary_label_key)
		alt_lbl = Loc.t(next_step.alt_label_key)
	return {
		"level": v2_level,
		"jumps": index,
		"total_jumps": _total_jumps(),
		"score": score.score,
		"perfects": score.perfects,
		"completed": _at_route_end(),
		"flow_streak": v2_flow.streak,
		"flow_tier": v2_flow.tier,
		"flow_ratio": v2_flow.meter_ratio(),
		"peak_flow_streak": v2_flow.peak_streak,
		"collectibles": _v2_collectibles_got,
		"collectibles_total": v2_level.total_collectibles() if v2_level != null else 0,
		"lanterns_lit": _v2_lanterns_lit,
		"lanterns_total": v2_level.total_lanterns() if v2_level != null else 0,
		"branches_taken": _v2_branches_taken,
		"branch_active": has_v2_branch_choice() and state == State.IDLE,
		"branch_alt": _v2_selected_alt,
		"branch_primary_label": pri_lbl,
		"branch_alt_label": alt_lbl,
		"guide_active": _v2_guide_alpha() > 0.01,
	}


func _emit_v2_state() -> void:
	if route_id == "v2":
		v2_state_changed.emit(v2_snapshot())


# ---------------------------------------------------------------------------
# Endless Mode — Rooftop Escape (Flow & Rush) helpers
# ---------------------------------------------------------------------------
func escape_variant() -> EscapeRules.Variant:
	return EscapeRules.variant_for_route(route_id)


func escape_urgency() -> float:
	if not EscapeRules.is_escape_route(route_id) or index <= 0 or escape_grace > 0.0:
		return 0.0
	return EscapeRules.urgency(escape_elapsed, escape_deadline)


func current_escape_instability() -> RoofInstability:
	var instab: RoofInstability = _escape_instabilities.get(index)
	return instab if is_instance_valid(instab) else null


func _activate_escape_roof(step_i: int) -> void:
	var cur_r := _roof(step_i)
	var next_r := _roof(step_i + 1)
	escape_elapsed = 0.0
	escape_grace = 0.0
	_escape_stage = 0
	escape_deadline = EscapeRules.compute_deadline(
		step_i,
		cur_r.geometry if cur_r != null else null,
		next_r.geometry if next_r != null else null,
		tuning,
		escape_variant(),
		v2_flow.tier
	)
	var instab := current_escape_instability()
	if instab != null:
		instab.activate_unstable()
	Audio.play_escape_crack(0)


func _update_escape_instability(delta: float) -> void:
	if index <= 0:
		return
	if state not in [State.IDLE, State.LANDING, State.PERFECT, State.CHARGING, State.TEETER]:
		return
	if is_inf(escape_deadline):
		return
	# Clamp single-frame stalls so an OS hitch can never unfairly insta-collapse a roof.
	var edt := minf(delta, EscapeRules.MAX_TIMER_STEP)
	var instab := current_escape_instability()
	if escape_grace > 0.0:
		if state == State.CHARGING:
			escape_grace = 0.0
		else:
			escape_grace = maxf(0.0, escape_grace - edt)
			if instab != null:
				instab.grace_remaining = escape_grace
				instab.queue_redraw()
			return
		if instab != null:
			instab.grace_remaining = 0.0
			instab.activate_unstable()

	escape_elapsed += edt
	var u := EscapeRules.urgency(escape_elapsed, escape_deadline)
	if instab != null:
		instab.set_urgency(u)
	var st := EscapeRules.warning_stage(u)
	if st > _escape_stage and st < 3:
		_escape_stage = st
		Audio.play_escape_crack(st)
		if st == 1:
			Audio.haptic("landing")
		elif st >= 2:
			Audio.haptic("charge_full")
		_emit_escape_state()
	if u >= 1.0:
		_trigger_escape_collapse()


func _trigger_escape_collapse() -> void:
	if state == State.CHARGING:
		Audio.stop_charge()
		_hold = 0.0
		_charge_ratio = 0.0
		fx.set_charge_ring(false)
	var instab := current_escape_instability()
	if instab != null:
		instab.trigger_collapse()
	Audio.play_escape_collapse()
	_failure_reason = "roof_collapsed"
	_flight_to_elevation = _current_elevation()
	_escape_stage = 3
	escape_deadline = INF
	_emit_escape_state()
	_start_fall(current_ground, Vector2.ZERO, Vector2(0.0, 0.25))


func escape_snapshot() -> Dictionary:
	var active := EscapeRules.is_escape_route(route_id)
	return {
		"active": active,
		"route_id": route_id,
		"variant": escape_variant(),
		"jumps": index,
		"deadline": escape_deadline,
		"elapsed": escape_elapsed,
		"urgency": escape_urgency(),
		"stage": _escape_stage,
		"grace": escape_grace,
		"flow_streak": v2_flow.streak,
		"flow_tier": v2_flow.tier,
		"flow_ratio": v2_flow.meter_ratio(),
		"assisted": assisted,
	}


func _emit_escape_state() -> void:
	if EscapeRules.is_escape_route(route_id):
		escape_state_changed.emit(escape_snapshot())

