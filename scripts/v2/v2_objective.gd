class_name V2Objective
extends RefCounted
## Data-driven objective for KROVOVI 2.0 levels.
## Extends beyond passive score/perfect thresholds to reward collectibles,
## Roof Flow chains, shortcut branch choices, and interactive bazaar lanterns.

enum Kind {
	COMPLETE,
	SCORE_AT_LEAST,
	PERFECTS_AT_LEAST,
	COLLECT_AT_LEAST,
	FLOW_STREAK_AT_LEAST,
	BRANCH_TAKEN,
	LANTERNS_LIT,
}

var kind: Kind = Kind.COMPLETE
var target: int = 0


func _init(p_kind: Kind = Kind.COMPLETE, p_target: int = 0) -> void:
	kind = p_kind
	target = p_target


## Evaluates whether this objective is satisfied by a run summary dictionary.
## Expected run keys: completed, score, perfects, collectibles, peak_flow_streak,
## branches_taken, lanterns_lit.
func is_met(run: Dictionary) -> bool:
	if not bool(run.get("completed", false)):
		return false
	match kind:
		Kind.COMPLETE:
			return true
		Kind.SCORE_AT_LEAST:
			return int(run.get("score", 0)) >= target
		Kind.PERFECTS_AT_LEAST:
			return int(run.get("perfects", 0)) >= target
		Kind.COLLECT_AT_LEAST:
			return int(run.get("collectibles", 0)) >= target
		Kind.FLOW_STREAK_AT_LEAST:
			return int(run.get("peak_flow_streak", 0)) >= target
		Kind.BRANCH_TAKEN:
			return int(run.get("branches_taken", 0)) >= target
		Kind.LANTERNS_LIT:
			return int(run.get("lanterns_lit", 0)) >= target
	return false


## Current progress integer for live HUD chips.
func current_value(run: Dictionary) -> int:
	match kind:
		Kind.COMPLETE:
			return 1 if bool(run.get("completed", false)) else 0
		Kind.SCORE_AT_LEAST:
			return int(run.get("score", 0))
		Kind.PERFECTS_AT_LEAST:
			return int(run.get("perfects", 0))
		Kind.COLLECT_AT_LEAST:
			return int(run.get("collectibles", 0))
		Kind.FLOW_STREAK_AT_LEAST:
			return int(run.get("peak_flow_streak", 0))
		Kind.BRANCH_TAKEN:
			return int(run.get("branches_taken", 0))
		Kind.LANTERNS_LIT:
			return int(run.get("lanterns_lit", 0))
	return 0


func is_live_met(run: Dictionary) -> bool:
	if kind == Kind.COMPLETE:
		return bool(run.get("completed", false))
	return current_value(run) >= target


func describe() -> String:
	match kind:
		Kind.COMPLETE:
			return Loc.t("journey.goal.complete")
		Kind.SCORE_AT_LEAST:
			return Loc.t("journey.goal.score", [target])
		Kind.PERFECTS_AT_LEAST:
			return Loc.t("journey.goal.perfects", [target])
		Kind.COLLECT_AT_LEAST:
			return Loc.t("v2.goal.collect", [target])
		Kind.FLOW_STREAK_AT_LEAST:
			return Loc.t("v2.goal.flow", [target])
		Kind.BRANCH_TAKEN:
			return Loc.t("v2.goal.branch", [target])
		Kind.LANTERNS_LIT:
			return Loc.t("v2.goal.lanterns", [target])
	return ""


func chip_text(run: Dictionary) -> String:
	var val := mini(current_value(run), target) if target > 0 else current_value(run)
	match kind:
		Kind.SCORE_AT_LEAST:
			return Loc.t("hud.goal.score", [val, target])
		Kind.PERFECTS_AT_LEAST:
			return Loc.t("hud.goal.perfects", [val, target])
		Kind.COLLECT_AT_LEAST:
			return Loc.t("v2.hud.collect", [val, target])
		Kind.FLOW_STREAK_AT_LEAST:
			return Loc.t("v2.hud.flow", [val, target])
		Kind.BRANCH_TAKEN:
			return Loc.t("v2.hud.branch", [val, target])
		Kind.LANTERNS_LIT:
			return Loc.t("v2.hud.lanterns", [val, target])
	return describe()
