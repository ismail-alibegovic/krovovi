class_name JourneyObjective
extends Resource
## One star of a Journey level. Every level has three: completing the route,
## and two optional goals measured from the same run summary the other modes
## use (score, perfect landings, consecutive perfects). Objectives only read
## the result of a run; they never change scoring, physics or tuning.

enum Kind { COMPLETE, SCORE_AT_LEAST, PERFECTS_AT_LEAST, PERFECT_STREAK_AT_LEAST }

@export var kind: Kind = Kind.COMPLETE
## Threshold for the counting kinds; ignored by COMPLETE.
@export_range(0, 200) var target: int = 0


static func make(p_kind: Kind, p_target: int = 0) -> JourneyObjective:
	var o := JourneyObjective.new()
	o.kind = p_kind
	o.target = p_target
	return o


## True when a finished run meets this objective. Every objective requires the
## route to be completed: a fall never earns a star.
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
		Kind.PERFECT_STREAK_AT_LEAST:
			return int(run.get("streak", 0)) >= target
	return false


## Localized one-line description, e.g. "Land 3 Perfect jumps".
func describe() -> String:
	match kind:
		Kind.COMPLETE:
			return Loc.t("journey.goal.complete")
		Kind.SCORE_AT_LEAST:
			return Loc.t("journey.goal.score", [target])
		Kind.PERFECTS_AT_LEAST:
			return Loc.t("journey.goal.perfects", [target])
		Kind.PERFECT_STREAK_AT_LEAST:
			return Loc.t("journey.goal.streak", [target])
	return ""
