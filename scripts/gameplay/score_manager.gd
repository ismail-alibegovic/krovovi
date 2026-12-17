class_name ScoreManager
extends RefCounted
## Scoring rules for one run:
##   normal landing  : +1
##   perfect landing : +2
##   every third consecutive perfect landing: additional +3 (the streak resets)
##   normal landing  : resets the perfect streak

const POINTS_NORMAL := 1
const POINTS_PERFECT := 2
const POINTS_STREAK_BONUS := 3
const STREAK_LENGTH := 3

var score: int = 0
var streak: int = 0
var best_streak: int = 0
var combos: int = 0
var consecutive: int = 0
var perfects: int = 0
var normals: int = 0


func reset() -> void:
	score = 0
	streak = 0
	best_streak = 0
	combos = 0
	consecutive = 0
	perfects = 0
	normals = 0


## Register a successful landing. Returns a summary dictionary:
## {"perfect": bool, "gained": int, "base": int, "bonus": int,
##  "streak_before": int, "streak_after": int, "streak_bonus": bool}
func register_landing(perfect: bool) -> Dictionary:
	var streak_before := streak
	var base := 0
	var bonus := 0
	var streak_bonus := false
	if perfect:
		perfects += 1
		consecutive += 1
		streak += 1
		base = POINTS_PERFECT
		if streak >= STREAK_LENGTH:
			streak_bonus = true
			combos += 1
			bonus = POINTS_STREAK_BONUS
			streak = 0
	else:
		normals += 1
		consecutive = 0
		streak = 0
		base = POINTS_NORMAL
	score += base + bonus
	best_streak = maxi(best_streak, consecutive)
	return {
		"perfect": perfect,
		"base": base,
		"bonus": bonus,
		"gained": base + bonus,
		"streak_before": streak_before,
		"streak_after": streak,
		"streak_bonus": streak_bonus,
	}


## Consecutive perfect landings counted in the current streak.
func current_streak() -> int:
	return streak
