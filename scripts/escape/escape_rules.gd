class_name EscapeRules
extends RefCounted
## Pure, deterministic rules and configurable difficulty curves for Endless
## Mode — Rooftop Escape (Flow & Rush variants).
##
## Core fairness contract:
##   A rooftop's collapse deadline is NEVER shorter than the worst-case jump
##   charge time from ANY legal landing point on the current roof to the next
##   roof's center, PLUS a variant-specific human reaction margin.
##   Collapse starts ONLY when the cat lands on roof index >= 1 (never while
##   airborne, never on the calm starting roof 0).

enum Variant { FLOW, RUSH }

const ROUTE_FLOW := "escape_flow"
const ROUTE_RUSH := "escape_rush"

## Configurable variant curves (starting tuning values; easy to iterate).
const PROFILES := {
	Variant.FLOW: {
		"id": ROUTE_FLOW,
		"name_key": "escape.variant.flow",
		"early_deadline": 3.65,
		"late_deadline": 2.15,
		"ramp_steps": 38.0,
		"curve_exp": 0.85,
		"reaction_margin": 0.72,
		"flow_breath": 0.16,      # gentle poise bonus when arriving in active Roof Flow (tier >= 3)
		"revive_grace": 1.35,     # calm recovery window after voluntary continue
		"gap_min_early": 1.05,
		"gap_max_late": 2.15,
		"width_scale_late": 0.90,
		"elev_ramp_steps": 28.0,
	},
	Variant.RUSH: {
		"id": ROUTE_RUSH,
		"name_key": "escape.variant.rush",
		"early_deadline": 3.20,
		"late_deadline": 1.75,
		"ramp_steps": 24.0,
		"curve_exp": 0.72,
		"reaction_margin": 0.56,
		"flow_breath": 0.12,
		"revive_grace": 1.15,
		"gap_min_early": 1.15,
		"gap_max_late": 2.35,
		"width_scale_late": 0.85,
		"elev_ramp_steps": 18.0,
	},
}

## Single-frame delta clamp so an OS/GC stall never unfairly collapses a roof.
const MAX_TIMER_STEP := 0.05


static func is_escape_route(route_id: String) -> bool:
	return route_id == ROUTE_FLOW or route_id == ROUTE_RUSH


static func variant_for_route(route_id: String) -> Variant:
	return Variant.RUSH if route_id == ROUTE_RUSH else Variant.FLOW


static func route_for_variant(variant: Variant) -> String:
	return ROUTE_RUSH if variant == Variant.RUSH else ROUTE_FLOW


static func profile(variant: Variant) -> Dictionary:
	return PROFILES.get(variant, PROFILES[Variant.FLOW])


## Normalized escalation 0..1 across rooftops (roof 1 = 0.0).
static func intensity(step_index: int, variant: Variant) -> float:
	if step_index <= 1:
		return 0.0
	var p := profile(variant)
	var raw := clampf(float(step_index - 1) / float(p.ramp_steps), 0.0, 1.0)
	return pow(raw, float(p.curve_exp))


## Worst-case charge duration required to reach next_roof.landing_center from
## ANY legal landing corner inside from_roof.landing_rect.
static func worst_case_charge_time(from_roof: RooftopGeometry, next_roof: RooftopGeometry, tuning: JumpTuning) -> float:
	if from_roof == null or next_roof == null or tuning == null:
		return 0.45
	var r := from_roof.landing_rect
	var c := next_roof.landing_center
	var far_dx := maxf(absf(c.x - r.position.x), absf(c.x - r.end.x))
	var far_dy := maxf(absf(c.y - r.position.y), absf(c.y - r.end.y))
	var farthest := Vector2(far_dx, far_dy).length()
	return tuning.charge_time_for_distance(farthest)


## Minimum mathematically fair deadline for jumping from from_roof -> next_roof.
static func minimum_safe_deadline(from_roof: RooftopGeometry, next_roof: RooftopGeometry, tuning: JumpTuning, variant: Variant) -> float:
	var p := profile(variant)
	var worst_charge := worst_case_charge_time(from_roof, next_roof, tuning)
	return worst_charge + float(p.reaction_margin)


## Authoritative collapse deadline in seconds upon landing on step_index >= 1.
## Returns INF for step_index <= 0 (starting rooftop is calm & stable).
static func compute_deadline(
	step_index: int,
	from_roof: RooftopGeometry,
	next_roof: RooftopGeometry,
	tuning: JumpTuning,
	variant: Variant,
	flow_tier: int = 0
) -> float:
	if step_index <= 0:
		return INF
	var p := profile(variant)
	var t := intensity(step_index, variant)
	var curve_sec := lerpf(float(p.early_deadline), float(p.late_deadline), t)
	var min_safe := minimum_safe_deadline(from_roof, next_roof, tuning, variant)
	var base := maxf(curve_sec, min_safe)
	if flow_tier >= 3:
		base += float(p.flow_breath)
	return base


## Calm recovery window (seconds) granted before cracking resumes after a
## voluntary rewarded continue restores the last safe rooftop.
static func revive_grace_window(variant: Variant) -> float:
	return float(profile(variant).revive_grace)


## Urgency ratio 0.0 (freshly landed) -> 1.0 (collapsing).
static func urgency(elapsed: float, deadline: float) -> float:
	if is_inf(deadline) or deadline <= 0.001:
		return 0.0
	return clampf(elapsed / deadline, 0.0, 1.0)


## Warning stage 0 (calm/hairline) -> 1 (cracking) -> 2 (imminent) -> 3 (collapsed).
static func warning_stage(u: float) -> int:
	if u >= 1.0:
		return 3
	if u >= 0.76:
		return 2
	if u >= 0.44:
		return 1
	return 0


## Validates that a transition satisfies BOTH physical reachability AND Escape's
## timing fairness invariant (positive reaction headroom above worst-case charge).
static func is_fair_transition(
	step_index: int,
	from_roof: RooftopGeometry,
	next_roof: RooftopGeometry,
	tuning: JumpTuning,
	variant: Variant
) -> bool:
	if from_roof == null or next_roof == null or tuning == null:
		return false
	if not EndlessCourse.has_safe_window(from_roof, next_roof, tuning):
		return false
	var deadline := compute_deadline(step_index, from_roof, next_roof, tuning, variant, 0)
	var worst_charge := worst_case_charge_time(from_roof, next_roof, tuning)
	var p := profile(variant)
	return deadline >= worst_charge + float(p.reaction_margin) - 0.0005
