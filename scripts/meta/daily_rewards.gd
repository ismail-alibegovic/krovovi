class_name DailyRewards
extends RefCounted
## 7-day retention login bonus backed by ProgressionStore.
## Pure UTC day arithmetic: idempotent, tamper-safe, and supports 2x rewarded video.

const REWARDS := [
	{"day": 1, "coins": 15},
	{"day": 2, "coins": 25},
	{"day": 3, "coins": 35},
	{"day": 4, "coins": 50},
	{"day": 5, "coins": 75},
	{"day": 6, "coins": 100},
	{"day": 7, "coins": 150, "bonus_group": "scarf", "bonus_item": "gold", "fallback_coins": 75},
]


static func status(ledger: ProgressionStore, now: int) -> Dictionary:
	var today := ChallengeRules.day(now)
	var dl: Dictionary = ledger.state.get("daily_login", {"last_day": -1, "streak": 0, "doubled_day": -1})
	var last_day := int(dl.get("last_day", -1))
	var streak := int(dl.get("streak", 0))
	var doubled_day := int(dl.get("doubled_day", -1))
	var claimed_today := last_day == today
	var next_streak := 1
	if claimed_today:
		next_streak = clampi(streak, 1, 7)
	elif last_day == today - 1 and streak >= 1 and streak < 7:
		next_streak = streak + 1
	else:
		next_streak = 1
	var entry: Dictionary = REWARDS[next_streak - 1]
	return {
		"today": today,
		"claimed_today": claimed_today,
		"can_claim": not claimed_today and today > last_day,
		"can_double": claimed_today and doubled_day < today,
		"day_index": next_streak,
		"coins": int(entry.coins),
		"entry": entry,
		"streak": streak,
	}


static func claim(ledger: ProgressionStore, now: int) -> Dictionary:
	var st := status(ledger, now)
	if not bool(st.can_claim) or not ledger.available:
		return {"ok": false, "coins": 0, "bonus_item": ""}
	var next := ledger.state.duplicate(true)
	var dl: Dictionary = ProgressionStore._sanitize_daily_login(next.get("daily_login"))
	var day_idx := int(st.day_index)
	var entry: Dictionary = REWARDS[day_idx - 1]
	var coins := int(entry.coins)
	var granted_item := ""
	if entry.has("bonus_group") and entry.has("bonus_item"):
		var grp := str(entry.bonus_group)
		var itm := str(entry.bonus_item)
		if next.owned.has(grp) and not next.owned[grp].has(itm):
			next.owned[grp].append(itm)
			granted_item = itm
		else:
			coins += int(entry.get("fallback_coins", 0))
	dl.last_day = int(st.today)
	dl.streak = day_idx
	next["daily_login"] = dl
	next.coins = mini(ProgressionStore.LIMIT, int(next.coins) + coins)
	next.coins = mini(ProgressionStore.LIMIT, int(next.coins) + AchievementBook.award(next))
	if not ledger.commit(next):
		return {"ok": false, "coins": 0, "bonus_item": ""}
	return {"ok": true, "coins": coins, "day_index": day_idx, "bonus_item": granted_item}


static func claim_double(ledger: ProgressionStore, now: int) -> Dictionary:
	var st := status(ledger, now)
	if not bool(st.can_double) or not ledger.available:
		return {"ok": false, "coins": 0}
	var next := ledger.state.duplicate(true)
	var dl: Dictionary = ProgressionStore._sanitize_daily_login(next.get("daily_login"))
	var extra := int(st.coins)
	dl.doubled_day = int(st.today)
	next["daily_login"] = dl
	next.coins = mini(ProgressionStore.LIMIT, int(next.coins) + extra)
	if not ledger.commit(next):
		return {"ok": false, "coins": 0}
	return {"ok": true, "coins": extra}
