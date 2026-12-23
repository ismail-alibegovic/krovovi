class_name PulseRoute
extends RefCounted
## Primary indices measure progress. Both branches meet at the same index.
## A fork has two broad stepping stones on the left, one high spire on the right.
const FACES := [Rooftop.SarajevoFacade.MAHALA, Rooftop.SarajevoFacade.BAZAAR,
	Rooftop.SarajevoFacade.AVLIJA, Rooftop.SarajevoFacade.DOKSAT,
	Rooftop.SarajevoFacade.TOWNHOUSE]
const REACTION := 0.72 # includes input/render latency
const CYCLE := 13
var tuning := JumpTuning.new()
var roofs: Dictionary[int, RooftopGeometry] = {}
var cuts: Dictionary[int, RooftopGeometry] = {}
var rng := RandomNumberGenerator.new()
var tail := 0
var side := 1
var climb_first := false

func _init(run_seed: int) -> void:
	rng.seed = run_seed
	tuning.max_charge_time = 0.96
	tuning.min_distance = 2.12
	tuning.max_distance = 10.0
	tuning.charge_exponent = 0.96
	tuning.air_time_min = 0.29
	tuning.air_time_max = 0.45
	tuning.apex_min = 1.23
	tuning.apex_max = 2.15
	tuning.edge_safe = 0.025
	tuning.perfect_radius = 0.66
	roofs[0] = _make(0, Vector2.ZERO, 0, 4.1, 0)

func _make(n: int, pos: Vector2, height: float, size: float, style: int) -> RooftopGeometry:
	var art := EndlessCourse.POOL[style].duplicate() as RooftopDef
	art.width = size
	art.depth = size
	# The playable terraces use the entire tile surface, without prop strips.
	art.landing_inset_u = 0
	art.landing_inset_v = 0
	return RooftopGeometry.new(art, pos, n, height)

func _step(gap: float, height: float, size: float, style: int) -> void:
	var p := roofs[tail].center
	var axis := Vector2.UP if side == 1 else Vector2.LEFT
	tail += 1
	roofs[tail] = _make(tail, p + axis * gap, height, size, style)
	side *= -1

func _triple() -> void:
	_step(4.75, 0.34 if tail == 0 else 0.96, 3.85, 2)
	_step(4.15, 0.38 if tail == 1 else 0.94, 3.42, 1)
	_step(4.06, 0.44 if tail == 2 else 0.89, 3.20, 0)

func _reach() -> void:
	_step(rng.randf_range(6.95, 7.45), 0.66, 3.80, 4)
	_step(rng.randf_range(5.0, 5.85), 0.88, 2.55, 6)

func _stairs() -> void:
	_step(4.80, 1.44, 3.40, 2)
	_step(rng.randf_range(4.85, 5.45), 2.28, 3.16, 1)
	_step(rng.randf_range(5.55, 6.15), 3.26, 3.00, 6)
	_step(7.30, 1.65, 4.46, 4)
	_step(6.62, 0.76, 3.84, 0)
	# Turn into the valley so the high tower cannot mask the next terrace.
	var g := roofs[tail]
	roofs[tail] = RooftopGeometry.new(g.def, g.center + (Vector2.UP if side == 1 else Vector2.LEFT)*1.8, tail, g.elevation)

func _fork() -> void:
	var p := roofs[tail].center
	cuts[tail] = _make(tail + 2, p - Vector2(1.74, 5.96), 1.30, 2.22, 6)
	roofs[tail + 1] = _make(tail + 1, p - Vector2(4.60, 0), 0.88, 3.55, 1)
	roofs[tail + 2] = _make(tail + 2, p - Vector2(8.35, 2.1), 1.39, 3.52, 2)
	roofs[tail + 3] = _make(tail + 3, p - Vector2(8.35, 7.2), 1.02, 3.85, 0)
	tail += 3

func extend() -> void:
	# Shuffle short phrases as units, preserving their internal timing contrast.
	if tail > 0:
		side = 1 if rng.randf() < 0.5 else -1
		climb_first = rng.randf() < 0.5
	_triple()
	if climb_first:
		_stairs()
		_reach()
	else:
		_reach()
		_stairs()
	_fork()

func choices(i: int) -> Array[RooftopGeometry]:
	var result: Array[RooftopGeometry] = [roofs[i+1]]
	if cuts.has(i):
		result.append(cuts[i])
	return result

static func effort(a: RooftopGeometry, b: RooftopGeometry) -> float:
	var rise := b.elevation - a.elevation
	return 1.0 + rise * (0.135 if rise > 0 else 0.085)

func hold_for(a: RooftopGeometry, b: RooftopGeometry, feet: Vector2) -> float:
	return tuning.charge_time_for_distance(feet.distance_to(b.landing_center) * effort(a,b))

func margin(a: RooftopGeometry, feet: Vector2) -> float:
	var charge := 0.0
	for b in choices(a.step_index):
		charge = maxf(charge, hold_for(a, b, feet))
	return charge + REACTION

func flight(distance: float, dz: float) -> float:
	return minf(0.45, tuning.air_time_for_distance(distance) + maxf(0, -dz) * 0.021)
