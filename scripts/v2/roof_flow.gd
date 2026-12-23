class_name RoofFlow
extends RefCounted
## Deterministic momentum state machine for KROVOVI 2.0 ("Roof Flow").
##
## Isolated from legacy Classic/Bonus/Endless/Ranked scoring so old records and
## ranked replays remain unaffected. Consecutive Perfect landings build Flow
## through clear tiers:
##   0 = Calm
##   1 = Warm      (1 Perfect)
##   2 = Rhythm    (2 Perfects)
##   3 = Roof Flow (3–4 Perfects) — active golden aura, harmonic chime, +2 Flow Surge
##   4 = Radiant   (5+ Perfects)  — peak aura, maximum harmony, +3 Flow Surge
##
## A Normal landing gently cools down active Flow (3+ -> 1) instead of a harsh
## wipe, giving players one forgiving beat to recover rhythm; a second Normal
## landing returns to Calm (0). Falls and retries always reset completely.

const FLOW_THRESHOLD := 3
const RADIANT_THRESHOLD := 5

var streak: int = 0
var tier: int = 0
var peak_streak: int = 0
var peak_tier: int = 0
var activations: int = 0
var surge_points_earned: int = 0


func reset() -> void:
	streak = 0
	tier = 0
	peak_streak = 0
	peak_tier = 0
	activations = 0
	surge_points_earned = 0


static func tier_for_streak(p_streak: int) -> int:
	if p_streak >= RADIANT_THRESHOLD:
		return 4
	if p_streak >= FLOW_THRESHOLD:
		return 3
	if p_streak == 2:
		return 2
	if p_streak == 1:
		return 1
	return 0


func is_active() -> bool:
	return tier >= 3


func is_radiant() -> bool:
	return tier >= 4


## Registers a successful landing and returns a deterministic transition event:
## { "perfect": bool, "streak_before": int, "streak_after": int,
##   "tier_before": int, "tier_after": int, "just_activated": bool,
##   "just_radiant": bool, "cooled_down": bool, "surge_bonus": int }
func register_landing(perfect: bool) -> Dictionary:
	var streak_before := streak
	var tier_before := tier
	var just_activated := false
	var just_radiant := false
	var cooled_down := false
	var surge_bonus := 0

	if perfect:
		streak += 1
		tier = tier_for_streak(streak)
		if tier_before < 3 and tier >= 3:
			just_activated = true
			activations += 1
		if tier_before < 4 and tier >= 4:
			just_radiant = true
		if tier == 3:
			surge_bonus = 2
		elif tier >= 4:
			surge_bonus = 3
		surge_points_earned += surge_bonus
	else:
		if tier_before >= 3:
			# Graceful cool-down: one Normal landing from active Flow drops to Warm (1)
			# so a near-miss doesn't feel punishing, while another Normal drops to 0.
			streak = 1
			tier = 1
			cooled_down = true
		else:
			streak = 0
			tier = 0

	peak_streak = maxi(peak_streak, streak)
	peak_tier = maxi(peak_tier, tier)

	return {
		"perfect": perfect,
		"streak_before": streak_before,
		"streak_after": streak,
		"tier_before": tier_before,
		"tier_after": tier,
		"just_activated": just_activated,
		"just_radiant": just_radiant,
		"cooled_down": cooled_down,
		"surge_bonus": surge_bonus,
	}


func register_fall() -> void:
	streak = 0
	tier = 0


## Progress toward activating Roof Flow (0.0 .. 1.0).
func meter_ratio() -> float:
	if streak >= RADIANT_THRESHOLD:
		return 1.0
	if streak >= FLOW_THRESHOLD:
		return 0.72 + 0.28 * float(streak - FLOW_THRESHOLD) / float(RADIANT_THRESHOLD - FLOW_THRESHOLD)
	return clampf(float(streak) / float(FLOW_THRESHOLD) * 0.72, 0.0, 0.72)


## Musical pitch multiplier for audio chime layers (pentatonic rise).
func pitch_scale() -> float:
	const STEPS := [1.0, 1.06, 1.122, 1.26, 1.414]
	return STEPS[clampi(tier, 0, STEPS.size() - 1)]
