class_name JumpTuning
extends Resource
## Tunable jump and landing parameters. Stored as a resource so balancing
## never requires touching gameplay code.

@export_group("Charge")
## Maximum hold time in seconds. Holding longer has no additional effect.
@export_range(0.3, 3.0, 0.01) var max_charge_time: float = 1.4
## Distance covered by the shortest possible tap, in ground units.
@export_range(0.0, 6.0, 0.01) var min_distance: float = 1.0
## Distance covered by a full charge, in ground units.
@export_range(2.0, 16.0, 0.01) var max_distance: float = 8.8
## Shape of the charge response curve: distance grows with ratio^exponent.
## 1.0 is linear; values above 1.0 make the start gentler and the end faster.
@export_range(0.5, 3.0, 0.01) var charge_exponent: float = 1.2

@export_group("Arc")
## Jump apex (z units) for the shortest and longest jumps.
@export_range(0.5, 5.0, 0.01) var apex_min: float = 1.55
@export_range(0.5, 6.0, 0.01) var apex_max: float = 2.35
## Time spent airborne for the shortest and longest jumps, in seconds.
@export_range(0.15, 1.5, 0.01) var air_time_min: float = 0.42
@export_range(0.15, 1.5, 0.01) var air_time_max: float = 0.62

@export_group("Landing")
## Radius around the rooftop's landing centre that counts as a perfect landing.
@export_range(0.1, 2.0, 0.01) var perfect_radius: float = 0.6
## Landings closer than this to the rim are treated as a teeter instead of safe.
@export_range(0.0, 1.0, 0.01) var edge_safe: float = 0.18
## Landings outside the surface but within this distance catch the edge.
@export_range(0.0, 1.0, 0.01) var teeter_band: float = 0.34


## Normalised charge amount for a hold of [param held] seconds.
func charge_ratio(held: float) -> float:
	if max_charge_time <= 0.0:
		return 1.0
	return clampf(held / max_charge_time, 0.0, 1.0)


## Jump distance in ground units for a hold of [param held] seconds.
func distance_for_charge(held: float) -> float:
	var r := charge_ratio(held)
	return lerpf(min_distance, max_distance, pow(r, charge_exponent))


## Hold time in seconds needed to reach [param distance] ground units.
## Returns a value larger than max_charge_time when unreachable.
func charge_time_for_distance(distance: float) -> float:
	var span := max_distance - min_distance
	if span <= 0.0001:
		return 0.0
	var r := (distance - min_distance) / span
	if r <= 0.0:
		return 0.0
	if r > 1.0:
		return max_charge_time * pow(r, 1.0 / charge_exponent)
	return max_charge_time * pow(r, 1.0 / charge_exponent)


## Marginal distance gained per extra second of charge at [param distance].
## Used by the tuning docs and tests to reason about timing windows.
func distance_rate(distance: float) -> float:
	var span := max_distance - min_distance
	if span <= 0.0001 or max_charge_time <= 0.0:
		return 0.0
	var r := clampf((distance - min_distance) / span, 0.0001, 1.0)
	return span * charge_exponent / max_charge_time * pow(r, (charge_exponent - 1.0) / charge_exponent)


## Instantaneous rate of change of distance (ground units per second) at the
## moment the hold time reaches [param held] seconds. Zero once fully charged.
func distance_rate_at_time(held: float) -> float:
	var span := max_distance - min_distance
	if span <= 0.0001 or max_charge_time <= 0.0 or held <= 0.0 or held >= max_charge_time:
		return 0.0
	return span * charge_exponent / max_charge_time * pow(held / max_charge_time, charge_exponent - 1.0)


## Hold time window (seconds) that lands within [param radius] of [param distance].
func time_window_for_radius(distance: float, radius: float) -> Vector2:
	var lo := charge_time_for_distance(distance - radius)
	var hi := charge_time_for_distance(distance + radius)
	return Vector2(lo, minf(hi, max_charge_time))


func distance_norm(distance: float) -> float:
	return clampf((distance - min_distance) / maxf(max_distance - min_distance, 0.0001), 0.0, 1.0)


func apex_for_distance(distance: float) -> float:
	return lerpf(apex_min, apex_max, distance_norm(distance))


func air_time_for_distance(distance: float) -> float:
	return lerpf(air_time_min, air_time_max, distance_norm(distance))
