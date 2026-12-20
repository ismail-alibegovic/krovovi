class_name ChallengeRules
extends RefCounted
## UTC only. Declared IDs/seed namespace stay stable for future server rulesets.
const DAY_SECONDS := 86400
const VERSION := 1
const DAILY_ROOFS := 12
const DAILY_REWARD := 20
const WEEKLY_REWARD := 45
const WEEKLY_GOALS := ["roofs", "streak", "record", "coins", "route"]
const TARGETS := [35, 3, 1, 45, 10]


static func day(now: int) -> int:
	return floori(float(now) / DAY_SECONDS)


static func week(now: int) -> int:
	return floori(float(day(now) + 3) / 7.0)


static func seed_for(scope: String, id: int) -> int:
	return ("krovovi:v%d:%s:%d" % [VERSION, scope, id]).sha256_text().substr(0, 7).hex_to_int()


static func daily(now: int) -> Dictionary:
	var id := day(now)
	return {"id": id, "seed": seed_for("daily", id), "ends": (id + 1) * DAY_SECONDS, "target": DAILY_ROOFS}


static func weekly(now: int) -> Dictionary:
	var id := week(now)
	var kind := posmod(id, WEEKLY_GOALS.size())
	return {"id": id, "seed": seed_for("weekly", id), "ends": ((id + 1) * 7 - 3) * DAY_SECONDS, "kind": WEEKLY_GOALS[kind], "target": TARGETS[kind]}


static func remaining(ends: int, now: int) -> String:
	var seconds := maxi(0, ends - now)
	var hours := floori(seconds / 3600.0)
	return "%02d:%02d:%02d" % [hours, floori(seconds / 60.0) % 60, seconds % 60]


static func friend_code(value: int) -> String:
	return "KRV1-%08X" % (value & EndlessCourse.MASK)


static func decode_friend_code(value: String) -> int:
	var code := value.strip_edges().to_upper()
	if code.length() != 13 or not code.begins_with("KRV1-"):
		return -1
	var tail := code.substr(5)
	if not tail.is_valid_hex_number(false):
		return -1
	var parsed := tail.hex_to_int()
	return parsed if parsed >= 0 and parsed <= EndlessCourse.MASK else -1


static func weekly_progress(previous: int, goal: String, result: Dictionary, coins: int, id: int) -> int:
	var mode := str(result.get("mode", ""))
	if mode not in ["endless", "daily", "weekly"]:
		return previous
	match goal:
		"roofs": return previous + int(result.get("roofs", 0))
		"streak": return maxi(previous, int(result.get("streak", 0)))
		"record": return 1 if bool(result.get("record", false)) and mode == "endless" and int(result.get("score", 0)) > 0 else previous
		"coins": return previous + coins
		"route": return maxi(previous, int(result.get("roofs", 0))) if mode == "weekly" and int(result.get("period", -1)) == id else previous
	return previous
