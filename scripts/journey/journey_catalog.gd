class_name JourneyCatalog
extends RefCounted
## Content index for Journey Mode. Cities are travelled in this order; only
## chapters with a resource file are playable, the rest show as coming later.

const CITY_ORDER := ["sarajevo", "istanbul", "paris"]
const CHAPTER_PATHS := {
	"sarajevo": "res://resources/journey/sarajevo/chapter.tres",
	"istanbul": "res://resources/journey/istanbul/chapter.tres",
	"paris": "res://resources/journey/paris/chapter.tres",
}
## Collectible postcards: id -> PostcardDef resource.
const POSTCARDS := {
	"sarajevo_letter": "res://resources/journey/postcards/sarajevo_letter.tres",
	"istanbul_letter": "res://resources/journey/postcards/istanbul_letter.tres",
	"paris_letter": "res://resources/journey/postcards/paris_letter.tres",
}

static var _cache: Dictionary = {}


static func chapter(city: String) -> JourneyChapter:
	if _cache.has(city):
		return _cache[city]
	if not CHAPTER_PATHS.has(city):
		return null
	var res := load(CHAPTER_PATHS[city]) as JourneyChapter
	_cache[city] = res
	return res


static func postcard(id: String) -> PostcardDef:
	var key := "postcard:" + id
	if not _cache.has(key):
		_cache[key] = load(POSTCARDS[id]) as PostcardDef if POSTCARDS.has(id) else null
	return _cache[key]


static func has_chapter(city: String) -> bool:
	return CHAPTER_PATHS.has(city)


static func level(level_id: String) -> JourneyLevel:
	for city: String in CHAPTER_PATHS:
		var ch := chapter(city)
		if ch == null:
			continue
		for lv in ch.levels:
			if lv != null and String(lv.id) == level_id:
				return lv
	return null


## The city whose chapter comes before [param city] in travel order ("" = first).
static func previous_city(city: String) -> String:
	var i := CITY_ORDER.find(city)
	for k in range(i - 1, -1, -1):
		if CHAPTER_PATHS.has(CITY_ORDER[k]):
			return CITY_ORDER[k]
	return ""


## The next chapter city in travel order that has content ("" = none).
static func next_city(city: String) -> String:
	var i := CITY_ORDER.find(city)
	for k in range(i + 1, CITY_ORDER.size()):
		if CHAPTER_PATHS.has(CITY_ORDER[k]):
			return CITY_ORDER[k]
	return ""


## The last level of the chapter [param level] belongs to, or null.
static func chapter_finale(level: JourneyLevel) -> JourneyLevel:
	var ch := chapter(level.city) if level != null else null
	return ch.levels.back() as JourneyLevel if ch != null and not ch.levels.is_empty() else null


## The level after [param level_id] in the same chapter, or null at the end.
static func next_level(level_id: String) -> JourneyLevel:
	var current := level(level_id)
	if current == null:
		return null
	var ch := chapter(current.city)
	return ch.level_at(current.number + 1) if ch != null else null


static func all_levels() -> Array[JourneyLevel]:
	var out: Array[JourneyLevel] = []
	for city: String in CITY_ORDER:
		var ch := chapter(city)
		if ch != null:
			out.append_array(ch.levels)
	return out
