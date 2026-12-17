extends TestCase

const FILE := "user://m3_claim_spec"
const MONDAY := 1704067200


func setup() -> void:
	for suffix in [".0", ".1"]:
		DirAccess.remove_absolute(FILE + suffix)


func teardown() -> void:
	setup()


func store() -> ProgressionStore:
	var s := ProgressionStore.new()
	s.path = FILE
	s.read()
	return s


func result(now: int, mode: String = "daily", roofs: int = 12) -> Dictionary:
	return {"mode": mode, "week": ChallengeRules.week(now), "period": ChallengeRules.day(now) if mode == "daily" else ChallengeRules.week(now), "ended": "complete" if mode in ["daily", "weekly"] else "fall", "roofs": roofs, "perfects": 3, "streak": 3, "combos": 1, "score": roofs + 3, "city": "sarajevo", "record": true}


func test_utc_midnight_and_monday_boundaries() -> void:
	var before := MONDAY - 1
	check_eq(ChallengeRules.day(MONDAY) - ChallengeRules.day(before), 1)
	check_eq(ChallengeRules.week(MONDAY) - ChallengeRules.week(before), 1)
	check_eq(ChallengeRules.daily(before).ends, MONDAY)
	check_eq(ChallengeRules.weekly(before).ends, MONDAY)
	check_eq(ChallengeRules.remaining(MONDAY, before), "00:00:01")
	check_eq(ChallengeRules.daily(MONDAY).seed, ChallengeRules.daily(MONDAY + 86399).seed)
	check_ne(ChallengeRules.daily(MONDAY).seed, ChallengeRules.daily(MONDAY + 86400).seed)
	check_ne(ChallengeRules.daily(MONDAY).seed, ChallengeRules.weekly(MONDAY).seed)
	check_eq(ChallengeRules.remaining(MONDAY, MONDAY + 1), "00:00:00")


func test_daily_award_once_attempt_replay_clock_rollback_and_save_reload() -> void:
	var now := MONDAY + 15
	var s := store()
	var attempt := s.reserve_run()
	check_eq(s.finish(attempt, result(now), now).daily, 20)
	check_eq(s.finish(attempt, result(now), now).total, 0)
	check_eq(s.finish(s.reserve_run(), result(now), now).daily, 0)
	s = store()
	check_eq(int(s.state.daily.played), 2)
	check_eq(int(s.state.stats.dailies), 1)
	var next := now + ChallengeRules.DAY_SECONDS
	check_eq(s.finish(s.reserve_run(), result(now), next).daily, 0)
	check_eq(s.finish(s.reserve_run(), result(next), next).daily, 20)
	check_eq(s.finish(s.reserve_run(), result(now), now).daily, 0)
	check_eq(int(s.state.stats.dailies), 2)
	check_eq(int(s.state.stats.runs), 5)


func test_five_weekly_goals_allow_one_award_each() -> void:
	var s := store()
	for offset in 5:
		var now := MONDAY + offset * 7 * ChallengeRules.DAY_SECONDS
		var week := ChallengeRules.weekly(now)
		var mode := "weekly" if week.kind == "route" else "endless"
		var awards := 0
		for _j in 4:
			awards += int(s.finish(s.reserve_run(), result(now, mode, 45), now).weekly)
		check_eq(awards, ChallengeRules.WEEKLY_REWARD, str(week.kind))
		s = store()
		check(bool(s.state.weekly.awarded), "persists " + str(week.kind))
	check_eq(int(s.state.stats.weeklies), 5)


func test_superseded_week_and_friend_code_never_pay() -> void:
	var s := store()
	var now := MONDAY + ChallengeRules.DAY_SECONDS * 7
	var old := now - ChallengeRules.DAY_SECONDS
	check_eq(s.finish(s.reserve_run(), result(old, "endless", 50), now).weekly, 0)
	check_eq(s.finish(s.reserve_run(), result(now, "friend", 50), now).total, 0)
	check_eq(ChallengeRules.decode_friend_code("krv1-0023cafe"), 0x23cafe)
	check_eq(ChallengeRules.decode_friend_code("KRV1-FFFFFFFF"), -1)
	check_eq(ChallengeRules.decode_friend_code("KRV2-00000010"), -1)
	check_eq(ChallengeRules.decode_friend_code(ChallengeRules.friend_code(812318)), 812318)


func test_preserves_m2_inventory_and_migrates_counts_only_once() -> void:
	var old := {"version": 1, "revision": 9, "coins": 141, "last_run": 11, "settled_run": 11, "owned": {"city": ["sarajevo","istanbul"],"cat": ["black","orange"], "scarf": ["dusk"]}, "selected": {"city":"istanbul","cat":"orange","scarf":"dusk"}}
	var body := JSON.stringify(old)
	var f := FileAccess.open(FILE + ".1", FileAccess.WRITE)
	f.store_string(JSON.stringify({"payload":body,"checksum":body.sha256_text()}))
	f.close()
	var s := store()
	check_eq(int(s.state.coins), 141)
	check_eq(s.chosen("city"), "istanbul")
	check_eq(s.chosen("cat"), "orange")
	s.import_legacy(10, 0, 0)
	s.import_legacy(20, 0, 0)
	s = store()
	check_eq(int(s.state.stats.runs), 10)
	check_eq(int(s.state.coins), 141)
	check_eq(int(s.state.version), 2)
	check(s.state.achievements.has("first_coat"), "retroactive nonmonetary coat achievement")


func test_achievement_catalog_keys_unique_and_complete_in_both_locales() -> void:
	var ids := {}
	for item in AchievementBook.ENTRIES:
		check(not ids.has(item[0]), "unique achievement")
		ids[item[0]] = true
	for language in ["bs", "en"]:
		var literal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/%s.json" % language))
		for id in ids:
			check(literal.has("achievement." + id + ".name") and literal.has("achievement." + id + ".desc"), "translated " + id)
	check(ids.size() >= 15, "minimum catalogue count")
