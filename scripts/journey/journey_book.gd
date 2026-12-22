class_name JourneyBook
extends RefCounted
## Journey progression rules on the shared offline ledger (ProgressionStore).
##
## The "journey" section lives inside the same checksummed, double-slotted
## save as the collection, without a schema version bump: older builds ignore
## the key and carry it forward untouched when they write. Shape:
##   {"levels": {level_id: {"stars": bitmask 0..7, "best": int,
##               "perfects": int, "clears": int, "plays": int}},
##    "postcards": [postcard_id, ...]}
## Stars are earned once and kept forever. Levels unlock in order by
## completing the previous one; stars never gate progress.

const LIMIT := 1000000000
const MAX_LEVELS := 200


static func empty() -> Dictionary:
	return {"levels": {}, "postcards": []}


## Returns a clean copy of a saved journey section, dropping anything malformed
## (a damaged entry costs that entry, never the rest of the save).
static func sanitize(raw: Variant) -> Dictionary:
	var out := empty()
	if not raw is Dictionary:
		return out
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
			for field in ["stars", "best", "perfects", "clears", "plays"]:
				var v: Variant = entry.get(field, 0)
				if not (v is int or v is float) or v < 0 or v > LIMIT or v != floorf(v):
					ok = false
					break
				clean[field] = int(v)
			if ok:
				clean.stars = clean.stars & 7
				out.levels[key] = clean
	var cards: Variant = raw.get("postcards")
	if cards is Array:
		for c: Variant in cards:
			if c is String and JourneyCatalog.POSTCARDS.has(c) and not out.postcards.has(c):
				out.postcards.append(c)
	return out


static func entry(journey: Dictionary, level_id: String) -> Dictionary:
	var levels: Dictionary = journey.get("levels", {})
	return levels.get(level_id, {"stars": 0, "best": 0, "perfects": 0, "clears": 0, "plays": 0})


static func star_mask(journey: Dictionary, level_id: String) -> int:
	return int(entry(journey, level_id).stars)


static func stars(journey: Dictionary, level_id: String) -> int:
	return count_bits(star_mask(journey, level_id))


static func count_bits(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)


static func is_cleared(journey: Dictionary, level_id: String) -> bool:
	return int(entry(journey, level_id).clears) > 0


## True when every level of [param chapter] has been completed at least once.
static func chapter_cleared(journey: Dictionary, chapter: JourneyChapter) -> bool:
	if chapter == null or chapter.levels.is_empty():
		return false
	for level in chapter.levels:
		if not is_cleared(journey, String(level.id)):
			return false
	return true


## Chapters are travelled in order: the first city is open from the start and
## each later city opens once the chapter before it is cleared (or immediately
## when the player owns the Grand Tour / Founder Pass).
static func is_chapter_open(journey: Dictionary, chapter: JourneyChapter, all_chapters_open: bool = false) -> bool:
	if chapter == null or chapter.levels.is_empty():
		return false
	if all_chapters_open:
		return true
	for id: String in JourneyCatalog.CITY_ORDER:
		if id == chapter.city:
			return true
		var before := JourneyCatalog.chapter(id)
		if before != null and not before.levels.is_empty() and not chapter_cleared(journey, before):
			return false
	return false


static func is_unlocked(journey: Dictionary, level: JourneyLevel, all_chapters_open: bool = false) -> bool:
	if level == null:
		return false
	var ch := JourneyCatalog.chapter(level.city)
	if ch == null:
		return false
	if level.number <= 1:
		return is_chapter_open(journey, ch, all_chapters_open)
	var previous := ch.level_at(level.number - 1)
	return previous != null and is_cleared(journey, String(previous.id))


static func chapter_stars(journey: Dictionary, chapter: JourneyChapter) -> int:
	var total := 0
	if chapter != null:
		for level in chapter.levels:
			total += stars(journey, String(level.id))
	return total


## First unlocked level that is not cleared yet (the "you are here" step), or
## the last level when the whole chapter is cleared.
static func current_level(journey: Dictionary, chapter: JourneyChapter) -> JourneyLevel:
	if chapter == null or chapter.levels.is_empty():
		return null
	if not is_chapter_open(journey, chapter):
		return chapter.level_at(1)
	for level in chapter.levels:
		if is_unlocked(journey, level) and not is_cleared(journey, String(level.id)):
			return level
	return chapter.levels.back()


## Stars collected across every chapter of the Journey.
static func total_stars(journey: Dictionary) -> int:
	var total := 0
	for city: String in JourneyCatalog.CITY_ORDER:
		var ch := JourneyCatalog.chapter(city)
		if ch != null:
			total += chapter_stars(journey, ch)
	return total


## Stars available across every playable chapter.
static func total_max_stars() -> int:
	var total := 0
	for city: String in JourneyCatalog.CITY_ORDER:
		var ch := JourneyCatalog.chapter(city)
		if ch != null:
			total += ch.max_stars()
	return total


## Levels completed at least once across the whole Journey.
static func total_cleared(journey: Dictionary) -> int:
	var total := 0
	for city: String in JourneyCatalog.CITY_ORDER:
		var ch := JourneyCatalog.chapter(city)
		if ch == null:
			continue
		for level in ch.levels:
			if is_cleared(journey, String(level.id)):
				total += 1
	return total


## Levels available across every playable chapter.
static func total_levels() -> int:
	var total := 0
	for city: String in JourneyCatalog.CITY_ORDER:
		var ch := JourneyCatalog.chapter(city)
		if ch != null:
			total += ch.level_count()
	return total


static func has_postcard(journey: Dictionary, postcard_id: String) -> bool:
	return journey.get("postcards", []).has(postcard_id)


## Applies a finished run to [param state] (a ledger state copy) and returns a
## summary for the result screen. [param run] keys: completed, score,
## perfects, streak. Pure apart from mutating [param state].
static func record(state: Dictionary, level: JourneyLevel, run: Dictionary) -> Dictionary:
	var journey := sanitize(state.get("journey"))
	var level_id := String(level.id)
	var before := entry(journey, level_id).duplicate()
	var met := level.evaluate(run)
	var mask := 0
	for i in met.size():
		if met[i]:
			mask |= 1 << i
	var completed := bool(run.get("completed", false))
	var score := clampi(int(run.get("score", 0)), 0, LIMIT)
	var after := before.duplicate()
	after.plays = mini(LIMIT, int(before.plays) + 1)
	after.stars = int(before.stars) | mask
	if completed:
		after.clears = mini(LIMIT, int(before.clears) + 1)
		after.best = maxi(int(before.best), score)
		after.perfects = maxi(int(before.perfects), clampi(int(run.get("perfects", 0)), 0, LIMIT))
	journey.levels[level_id] = after
	var postcard := ""
	if completed and level.reward_postcard != "" and JourneyCatalog.POSTCARDS.has(level.reward_postcard) \
			and not journey.postcards.has(level.reward_postcard):
		journey.postcards.append(level.reward_postcard)
		postcard = level.reward_postcard
	state["journey"] = journey
	var new_stars: Array[int] = []
	for i in 3:
		if (mask & (1 << i)) != 0 and (int(before.stars) & (1 << i)) == 0:
			new_stars.append(i)
	var next := JourneyCatalog.next_level(level_id)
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
		"postcard": postcard,
		"next_level": String(next.id) if next != null else "",
		"next_unlocked": next != null and is_unlocked(journey, next),
	}
