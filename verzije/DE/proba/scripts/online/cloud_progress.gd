class_name CloudProgress
extends RefCounted
## Portable offline recovery only. None of this snapshot becomes verified.
const MODES := ["", "bonus_", "endless_"]
const FIELDS := ["best_score", "best_perfects", "runs_played", "route_completions"]


static func snapshot() -> Dictionary:
	var scores := {}
	for prefix: String in MODES:
		for field: String in FIELDS:
			var key := prefix + field
			scores[key] = int(Save.get_value(key))
	return {"format":1,"collection":Collection.ledger.state.duplicate(true),"scores":scores}


static func restore(payload: Dictionary) -> bool:
	if payload.get("format") != 1 or not payload.get("collection") is Dictionary or not payload.get("scores") is Dictionary:
		return false
	# Keep a private recovery before explicit restore, and never sum balances.
	var recovery := FileAccess.open("user://krovovi-before-cloud-restore.json", FileAccess.WRITE)
	if recovery == null:
		return false
	recovery.store_string(JSON.stringify(snapshot()))
	recovery.flush()
	recovery.close()
	var candidate: Dictionary = payload.collection
	if candidate.get("version") != 2 or not RankedReplay.whole(candidate.get("coins"),0,ProgressionStore.LIMIT):
		return false
	if not candidate.get("owned") is Dictionary or not candidate.get("selected") is Dictionary or not candidate.get("stats") is Dictionary:
		return false
	var next := Collection.ledger.state.duplicate(true)
	# Snapshot balance is selected as a whole, never summed with device coins.
	next.coins = int(candidate.coins)
	for group: String in ["city","cat","scarf"]:
		var owned: Variant = candidate.owned.get(group)
		if not owned is Array or owned.size() > 32:
			return false
		for id: Variant in owned:
			if not id is String or CollectionCatalog.price(group,id)<0:
				return false
			if not next.owned[group].has(id):
				next.owned[group].append(id)
		var selection: Variant = candidate.selected.get(group)
		if selection is String and next.owned[group].has(selection):
			next.selected[group] = selection
	for key: String in next.stats:
		var value: Variant = candidate.stats.get(key,0)
		if not RankedReplay.whole(value,0,ProgressionStore.LIMIT):
			return false
		next.stats[key] = maxi(int(next.stats[key]),int(value))
	var earned: Variant = candidate.get("achievements", [])
	if not earned is Array or earned.size() > AchievementBook.ENTRIES.size():
		return false
	for e in AchievementBook.ENTRIES:
		if earned.has(e[0]) and not next.achievements.has(e[0]):
			next.achievements.append(e[0])
	for section in ["daily","weekly"]:
		var remote: Variant = candidate.get(section, {})
		if not remote is Dictionary or not RankedReplay.whole(remote.get("period",-1),-1,100000):
			return false
		var phase: int = int(remote.get("period",-1))
		if phase >= int(next[section].period):
			var newer: bool = phase > int(next[section].period)
			next[section].period = phase
			for key: String in next[section]:
				if key == "period":
					continue
				if next[section][key] is bool:
					if not remote.get(key) is bool:
						return false
					next[section][key] = bool(remote[key]) if newer else (bool(next[section][key]) or bool(remote[key]))
				else:
					if not RankedReplay.whole(remote.get(key),0,ProgressionStore.LIMIT):
						return false
					next[section][key] = int(remote[key]) if newer else maxi(int(next[section][key]),int(remote[key]))
	var upgrades := {}
	for key in snapshot().scores:
		var score: Variant = payload.scores.get(key,0)
		if not RankedReplay.whole(score,0,ProgressionStore.LIMIT):
			return false
		upgrades[key] = maxi(int(Save.get_value(key)),int(score))
	if not Collection.ledger.commit(next):
		return false
	for key in upgrades:
		Save.set_value(key,upgrades[key],false)
	Save.save_data()
	Collection.changed.emit()
	return true
