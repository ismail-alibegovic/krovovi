class_name V2Book
extends RefCounted
## Isolated experimental progression for KROVOVI 2.0 ("krovovi2" section in
## ProgressionStore). Never modifies legacy Journey stars, Classic/Bonus/Endless
## records, achievements, or ranked scores.
##
## Stored inside the existing checksummed two-slot ProgressionStore ledger so it
## enjoys atomic double-slot corruption safety and backward compatibility with
## v1/v2 saves (older builds ignore unknown keys; v2 saves preserve legacy data).
##
## Shape:
## {
##   "cat_name": "Maza",
##   "guide_jumps": 0,
##   "levels": {
##     level_id: {
##       "stars": bitmask 0..7, "best": int, "perfects": int, "clears": int,
##       "plays": int, "best_flow": int, "collectibles": int, "lanterns": int,
##       "branches": int
##     }
##   },
##   "keepsakes": [keepsake_id, ...]
## }

const LIMIT := 1000000000
const MAX_LEVELS := 40
const MAX_NAME_LEN := 16
const DEFAULT_CAT_NAME := "Maza"
const PRESET_NAMES := ["Maza", "Ćiro", "Luna", "Biber", "Zlatko", "Nora"]


static func empty() -> Dictionary:
	return {
		"cat_name": DEFAULT_CAT_NAME,
		"guide_jumps": 0,
		"levels": {},
		"keepsakes": [],
	}


static func sanitize_cat_name(raw: Variant) -> String:
	if not raw is String:
		return DEFAULT_CAT_NAME
	var cleaned := (raw as String).strip_edges()
	cleaned = cleaned.replace("\n", " ").replace("\r", " ").replace("\t", " ")
	if cleaned.length() > MAX_NAME_LEN:
		cleaned = cleaned.substr(0, MAX_NAME_LEN).strip_edges()
	return cleaned if not cleaned.is_empty() else DEFAULT_CAT_NAME


static func sanitize(raw: Variant) -> Dictionary:
	var out := empty()
	if not raw is Dictionary:
		return out
	out["cat_name"] = sanitize_cat_name(raw.get("cat_name", DEFAULT_CAT_NAME))
	var gj: Variant = raw.get("guide_jumps", 0)
	if (gj is int or gj is float) and gj >= 0 and gj <= LIMIT and gj == floorf(gj):
		out["guide_jumps"] = int(gj)
	var levels: Variant = raw.get("levels")
	if levels is Dictionary:
		for key: Variant in levels:
			if out.levels.size() >= MAX_LEVELS:
				break
			var entry: Variant = levels[key]
			if not key is String or not entry is Dictionary:
				continue
			var clean := {}
			var ok := true
			for field in ["stars", "best", "perfects", "clears", "plays", "best_flow", "collectibles", "lanterns", "branches"]:
				var v: Variant = entry.get(field, 0)
				if not (v is int or v is float) or v < 0 or v > LIMIT or v != floorf(v):
					ok = false
					break
				clean[field] = int(v)
			if ok:
				clean.stars = clean.stars & 7
				out.levels[key] = clean
	var ks: Variant = raw.get("keepsakes")
	if ks is Array:
		for item: Variant in ks:
			if item is String and V2Catalog.KEEPSAKES.has(item) and not out.keepsakes.has(item):
				out.keepsakes.append(item)
	return out


static func entry(v2: Dictionary, level_id: String) -> Dictionary:
	var levels: Dictionary = v2.get("levels", {})
	return levels.get(level_id, {
		"stars": 0, "best": 0, "perfects": 0, "clears": 0, "plays": 0,
		"best_flow": 0, "collectibles": 0, "lanterns": 0, "branches": 0,
	})


static func count_bits(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)


static func star_mask(v2: Dictionary, level_id: String) -> int:
	return int(entry(v2, level_id).stars)


static func stars(v2: Dictionary, level_id: String) -> int:
	return count_bits(star_mask(v2, level_id))


static func is_cleared(v2: Dictionary, level_id: String) -> bool:
	return int(entry(v2, level_id).clears) > 0


## Experimental chapter keeps Level 1 always open and unlocks subsequent levels
## sequentially as each is cleared (or lets testers jump in via unlocked chain).
static func is_unlocked(v2: Dictionary, level: V2Level) -> bool:
	if level == null:
		return false
	if level.number <= 1:
		return true
	var prev := V2Catalog.level_at(level.number - 1)
	return prev != null and is_cleared(v2, prev.id)


static func total_stars(v2: Dictionary) -> int:
	var n := 0
	for lv in V2Catalog.all_levels():
		n += stars(v2, lv.id)
	return n


static func total_max_stars() -> int:
	return V2Catalog.all_levels().size() * 3


static func total_cleared(v2: Dictionary) -> int:
	var n := 0
	for lv in V2Catalog.all_levels():
		if is_cleared(v2, lv.id):
			n += 1
	return n


static func has_keepsake(v2: Dictionary, keepsake_id: String) -> bool:
	return (v2.get("keepsakes", []) as Array).has(keepsake_id)


static func cat_name(v2: Dictionary) -> String:
	return sanitize_cat_name(v2.get("cat_name", DEFAULT_CAT_NAME))


## Applies a finished KROVOVI 2.0 run into [param state] (a ledger state copy).
## Pure apart from mutating [param state]. Awards keepsakes exactly once.
static func record(state: Dictionary, level: V2Level, run: Dictionary) -> Dictionary:
	var v2 := sanitize(state.get("krovovi2"))
	var level_id := level.id
	var before := entry(v2, level_id).duplicate()
	var met := level.evaluate(run)
	var mask := 0
	for i in met.size():
		if met[i]:
			mask |= 1 << i
	var completed := bool(run.get("completed", false))
	var score := clampi(int(run.get("score", 0)), 0, LIMIT)
	var perfects := clampi(int(run.get("perfects", 0)), 0, LIMIT)
	var peak_flow := clampi(int(run.get("peak_flow_streak", 0)), 0, LIMIT)
	var collectibles := clampi(int(run.get("collectibles", 0)), 0, LIMIT)
	var lanterns := clampi(int(run.get("lanterns_lit", 0)), 0, LIMIT)
	var branches := clampi(int(run.get("branches_taken", 0)), 0, LIMIT)
	var jumps := clampi(int(run.get("jumps", 0)), 0, LIMIT)

	v2["guide_jumps"] = mini(LIMIT, int(v2.get("guide_jumps", 0)) + jumps)

	var after := before.duplicate()
	after.plays = mini(LIMIT, int(before.plays) + 1)
	after.stars = int(before.stars) | mask
	after.best_flow = maxi(int(before.best_flow), peak_flow)
	if completed:
		after.clears = mini(LIMIT, int(before.clears) + 1)
		after.best = maxi(int(before.best), score)
		after.perfects = maxi(int(before.perfects), perfects)
		after.collectibles = maxi(int(before.collectibles), collectibles)
		after.lanterns = maxi(int(before.lanterns), lanterns)
		after.branches = maxi(int(before.branches), branches)
	v2.levels[level_id] = after

	var new_keepsake := ""
	if completed and level.keepsake_id != "" and V2Catalog.KEEPSAKES.has(level.keepsake_id) \
			and not v2.keepsakes.has(level.keepsake_id):
		v2.keepsakes.append(level.keepsake_id)
		new_keepsake = level.keepsake_id

	state["krovovi2"] = v2

	var new_stars: Array[int] = []
	for i in 3:
		if (mask & (1 << i)) != 0 and (int(before.stars) & (1 << i)) == 0:
			new_stars.append(i)
	var next := V2Catalog.next_level(level_id)
	return {
		"level_id": level_id,
		"met": met,
		"mask": mask,
		"stars": count_bits(int(after.stars)),
		"star_mask": int(after.stars),
		"new_stars": new_stars,
		"first_clear": completed and int(before.clears) == 0,
		"best": int(after.best),
		"previous_best": int(before.best),
		"new_record": completed and int(before.clears) > 0 and score > int(before.best),
		"best_flow": int(after.best_flow),
		"new_keepsake": new_keepsake,
		"cat_name": cat_name(v2),
		"next_level": next.id if next != null else "",
		"next_unlocked": next != null and is_unlocked(v2, next),
	}
