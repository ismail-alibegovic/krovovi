class_name KrovoviOfferPolicy
extends RefCounted
## Pure UI policy. Never passed to jump physics, scoring or course generation.
const COHORTS := ["A", "B", "C", "D"]
var cohort := "A"
var free_rounds := 5
var min_session_ms := 300000
var cooldown_ms := 120000
var max_interstitials := 2
var min_after_reward_ms := 180000
var max_ads := 3
var rewarded := true

func apply_test_flags(flags: Dictionary) -> void:
	var label := str(flags.get("cohort", "A"))
	cohort = label if label in COHORTS else "A"
	free_rounds = _safe_int(flags, "free_rounds", 5, 5, 50)
	min_session_ms = _safe_int(flags, "min_session_ms", 300000, 300000, 3600000)
	cooldown_ms = _safe_int(flags, "cooldown_ms", 180000 if cohort == "C" else 120000, 120000, 3600000)
	max_interstitials = _safe_int(flags, "max_interstitials", 2, 0, 2)
	min_after_reward_ms = _safe_int(flags, "min_after_reward_ms", 180000, 120000, 3600000)
	max_ads = _safe_int(flags, "max_ads", 3, 0, 5)
	rewarded = flags.get("rewarded", true) == true

func allows_break(session_ms: int, finished: int, natural_break: bool, now: int, last: int, reward_last: int, impressions: int, total_ads: int) -> bool:
	return cohort in ["B", "C"] and natural_break and finished > free_rounds and session_ms >= min_session_ms and now - last >= cooldown_ms and now - reward_last >= min_after_reward_ms and impressions < max_interstitials and total_ads < max_ads

func reward_order(summary: Dictionary, accepted: int, impressions: int) -> Array[String]:
	if not rewarded or impressions >= max_ads:
		return []
	var proposals: Array[String] = []
	if bool(summary.get("revive", false)):
		proposals.append("revive")
	var monetary: Array[String] = []
	if int(summary.get("base_coins", 0)) > 0:
		monetary.append("double")
	if bool(summary.get("challenge", false)):
		monetary.append("challenge")
	if cohort == "D" or accepted > 0:
		monetary.push_front("cosmetic")
	else:
		monetary.append("cosmetic")
	if not proposals.is_empty() and (int(summary.get("record_delta", -999)) < -2 or int(summary.get("roofs", 0)) < 2):
		proposals = monetary + proposals
	else:
		proposals.append_array(monetary)
	return proposals

func _safe_int(flags: Dictionary, key: String, default: int, lower: int, upper: int) -> int:
	var v: Variant = flags.get(key, default)
	if v is int or (v is float and is_finite(v) and floor(v) == v):
		return clampi(int(clampf(float(v), float(lower), float(upper))), lower, upper)
	return default
