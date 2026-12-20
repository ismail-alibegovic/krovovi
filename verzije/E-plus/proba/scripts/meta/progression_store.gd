class_name ProgressionStore
extends RefCounted
## One offline writer. A versioned state is committed to alternating slots.
## The prior valid slot survives an interrupted/corrupt write.
const DEFAULT_PATH := "user://collection-v1"
const LIMIT := 1000000000
const DEFAULTS := {
	"version": 2, "revision": 0, "coins": 0, "last_run": 0, "settled_run": 0,
	"owned": {"city": ["sarajevo"], "cat": ["black"], "scarf": ["dusk"]},
	"selected": {"city": "sarajevo", "cat": "black", "scarf": "dusk"},
	"daily": {"period": -1, "best": 0, "played": 0, "awarded": false},
	"weekly": {"period": -1, "progress": 0, "awarded": false},
	"stats": {"runs": 0, "roofs": 0, "streak": 0, "perfects": 0, "sarajevo": 0, "endless": 0, "classic": 0, "bonus": 0, "dailies": 0, "weeklies": 0, "daily_best": 0, "weekly_best": 0},
	"achievements": [],
	"legacy_imported": false,
	# Journey Mode progress (see JourneyBook). Optional on disk: saves written
	# before Journey simply start with an empty journey.
	"journey": {"levels": {}, "postcards": []},
}
var path := DEFAULT_PATH
var state := DEFAULTS.duplicate(true)
var available := true


func read() -> void:
	var a := _read_slot(0)
	var b := _read_slot(1)
	var any_file := FileAccess.file_exists(path + ".0") or FileAccess.file_exists(path + ".1")
	available = not any_file or not a.is_empty() or not b.is_empty()
	state = DEFAULTS.duplicate(true)
	if not a.is_empty():
		state = a
	if not b.is_empty() and int(b.revision) > int(state.revision):
		state = b
	state["journey"] = JourneyBook.sanitize(state.get("journey"))


func _read_slot(slot: int) -> Dictionary:
	var file := FileAccess.open(path + "." + str(slot), FileAccess.READ)
	if file == null or file.get_length() > 32768:
		return {}
	var envelope: Variant = JSON.parse_string(file.get_as_text())
	if not envelope is Dictionary or not envelope.get("payload") is String:
		return {}
	var payload: String = envelope.payload
	if payload.sha256_text() != envelope.get("checksum"):
		return {}
	var candidate: Variant = JSON.parse_string(payload)
	if not candidate is Dictionary or int(candidate.get("version", -1)) not in [1, 2]:
		return {}
	for k in ["revision", "coins", "last_run", "settled_run"]:
		var v: Variant = candidate.get(k)
		if not (v is int or v is float) or v < 0 or v > LIMIT or v != floorf(v):
			return {}
	if int(candidate.settled_run) > int(candidate.last_run) or candidate.coins > LIMIT:
		return {}
	if not candidate.get("owned") is Dictionary or not candidate.get("selected") is Dictionary:
		return {}
	for group: String in DEFAULTS.owned:
		var owned: Variant = candidate.owned.get(group)
		if not owned is Array or not owned.has(DEFAULTS.selected[group]) or not owned.has(candidate.selected.get(group)):
			return {}
	if candidate.version == 1:
		for key in ["daily", "weekly", "stats", "achievements", "legacy_imported"]:
			candidate[key] = DEFAULTS.duplicate(true)[key]
		candidate.version = 2
	else:
		for section in ["daily", "weekly", "stats"]:
			if not candidate.get(section) is Dictionary:
				return {}
			for key in DEFAULTS[section]:
				var default_value: Variant = DEFAULTS[section][key]
				var saved: Variant = candidate[section].get(key)
				if default_value is bool:
					if not saved is bool:
						return {}
				elif not (saved is float or saved is int) or saved < int(default_value) or saved > LIMIT or saved != floorf(saved):
					return {}
		if not candidate.get("achievements") is Array or candidate.achievements.size() > AchievementBook.ENTRIES.size() or not candidate.get("legacy_imported") is bool:
			return {}
	return candidate


func import_legacy(run_count: int, classic_wins: int, bonus_wins: int) -> void:
	if bool(state.legacy_imported):
		return
	var next := state.duplicate(true)
	next.legacy_imported = true
	next.stats.runs = clampi(run_count, 0, LIMIT)
	next.stats.classic = clampi(classic_wins, 0, LIMIT)
	next.stats.bonus = clampi(bonus_wins, 0, LIMIT)
	next.coins = mini(LIMIT, int(next.coins) + AchievementBook.award(next))
	commit(next)


func finish(run: int, outcome: Dictionary, now: int) -> Dictionary:
	var amounts := {"base": 0, "daily": 0, "weekly": 0, "achievements": 0, "total": 0}
	if run <= 0 or run != int(state.last_run) or run <= int(state.settled_run):
		return amounts
	var next := state.duplicate(true)
	next.settled_run = run
	var mode := str(outcome.get("mode", ""))
	var roofs := clampi(int(outcome.get("roofs", 0)), 0, LIMIT)
	var perfects := clampi(int(outcome.get("perfects", 0)), 0, roofs)
	var streak := clampi(int(outcome.get("streak", 0)), 0, perfects)
	var score := clampi(int(outcome.get("score", 0)), 0, LIMIT)
	var period := int(outcome.get("period", -1))
	var ended := str(outcome.get("ended", ""))
	if mode != "friend":
		next.stats.runs = mini(LIMIT, int(next.stats.runs) + 1)
		next.stats.roofs = mini(LIMIT, int(next.stats.roofs) + roofs)
		next.stats.perfects = mini(LIMIT, int(next.stats.perfects) + perfects)
		next.stats.streak = maxi(int(next.stats.streak), streak)
		if outcome.get("city") == "sarajevo":
			next.stats.sarajevo = mini(LIMIT, int(next.stats.sarajevo) + roofs)
		if mode == "endless":
			next.stats.endless = maxi(int(next.stats.endless), roofs)
		if ended == "complete" and mode in ["main", "bonus"]:
			var stat_key := "classic" if mode == "main" else "bonus"
			next.stats[stat_key] = mini(LIMIT, int(next.stats[stat_key]) + 1)
	if mode == "endless" and ended == "fall":
		amounts.base = reward(roofs, int(outcome.get("combos", 0)))
	var today := ChallengeRules.daily(now)
	if mode == "daily" and period == today.id and period >= int(next.daily.period) and ended != "quit":
		if period > int(next.daily.period):
			next.daily = {"period": period, "best": 0, "played": 0, "awarded": false}
		next.daily.best = maxi(int(next.daily.best), score)
		next.daily.played = mini(LIMIT, int(next.daily.played) + 1)
		next.stats.daily_best = maxi(int(next.stats.daily_best), score)
		if not bool(next.daily.awarded) and ended == "complete" and roofs >= ChallengeRules.DAILY_ROOFS:
			next.daily.awarded = true
			next.stats.dailies = mini(LIMIT, int(next.stats.dailies) + 1)
			amounts.daily = ChallengeRules.DAILY_REWARD
	var this_week := ChallengeRules.weekly(now)
	if mode in ["daily", "weekly", "endless"] and ended != "quit" and int(outcome.get("week", -1)) == this_week.id and this_week.id >= int(next.weekly.period):
		if this_week.id > int(next.weekly.period):
			next.weekly = {"period": this_week.id, "progress": 0, "awarded": false}
		if mode == "weekly" and period == this_week.id:
			next.stats.weekly_best = maxi(int(next.stats.weekly_best), score)
		next.weekly.progress = mini(int(this_week.target), ChallengeRules.weekly_progress(int(next.weekly.progress), this_week.kind, outcome, int(amounts.base), int(this_week.id)))
		if not bool(next.weekly.awarded) and int(next.weekly.progress) >= int(this_week.target):
			next.weekly.awarded = true
			next.stats.weeklies = mini(LIMIT, int(next.stats.weeklies) + 1)
			amounts.weekly = ChallengeRules.WEEKLY_REWARD
	amounts.achievements = AchievementBook.award(next)
	amounts.total = mini(LIMIT - int(next.coins), int(amounts.base) + int(amounts.daily) + int(amounts.weekly) + int(amounts.achievements))
	next.coins = int(next.coins) + int(amounts.total)
	return amounts if commit(next) else {"base": 0, "daily": 0, "weekly": 0, "achievements": 0, "total": 0}


func commit(next: Dictionary) -> bool:
	if not available or int(state.revision) >= LIMIT:
		return false
	next["revision"] = int(state.revision) + 1
	var slot := int(next.revision) % 2
	var file := FileAccess.open(path + "." + str(slot), FileAccess.WRITE)
	if file == null:
		return false
	var payload := JSON.stringify(next)
	file.store_string(JSON.stringify({"payload": payload, "checksum": payload.sha256_text()}))
	file.flush()
	file.close()
	var verified := _read_slot(slot)
	if verified.is_empty() or int(verified.revision) != int(next.revision):
		return false
	state = verified
	return true


func reserve_run() -> int:
	var next := state.duplicate(true)
	if int(next.last_run) == LIMIT:
		return 0
	next.last_run = int(next.last_run) + 1
	return int(next.last_run) if commit(next) else 0


func settle(run: int, earned: int) -> int:
	if run <= 0 or run != int(state.last_run) or run <= int(state.settled_run):
		return 0
	var next := state.duplicate(true)
	next.settled_run = run
	var grant := clampi(earned, 0, LIMIT - int(next.coins))
	next.coins = int(next.coins) + grant
	return grant if commit(next) else 0


func has_item(group: String, item: String) -> bool:
	return state.owned.get(group, []).has(item)


func chosen(group: String) -> String:
	return str(state.selected.get(group, ""))


func choose(group: String, item: String, purchase: bool = false) -> bool:
	var price := CollectionCatalog.price(group, item)
	if price < 0:
		return false
	if chosen(group) == item:
		return true
	var next := state.duplicate(true)
	if not has_item(group, item):
		if not purchase or int(next.coins) < price:
			return false
		next.coins = int(next.coins) - price
		next.owned[group].append(item)
	next.selected[group] = item
	next.coins = mini(LIMIT, int(next.coins) + AchievementBook.award(next))
	return commit(next)


static func reward(roofs: int, triples: int) -> int:
	if roofs < 3:
		return 0
	return mini(roofs, 5000) + mini(maxi(triples, 0), mini(roofs, 5000) / 3) * 2 + (3 if roofs >= 5 else 0)
