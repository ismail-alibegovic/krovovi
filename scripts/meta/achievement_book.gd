class_name AchievementBook
extends RefCounted

# [id, metric, target, one-time coin bonus, glyph code].
const ENTRIES := [
	["first", "roofs", 1, 0, 0],
	["explorer", "roofs", 20, 3, 1],
	["nightwalker", "sarajevo", 30, 5, 2],
	["paws", "streak", 3, 4, 3],
	["skyline", "endless", 35, 7, 4],
	["world", "cities", 3, 10, 5],
	["collector", "cats", 6, 10, 6],
	["hundred", "roofs", 100, 7, 7],
	["first_light", "dailies", 1, 4, 8],
	["seven_skies", "dailies", 7, 10, 9],
	["steady", "weeklies", 1, 5, 10],
	["precision", "perfects", 25, 6, 11],
	["crossing", "classic", 1, 4, 12],
	["secret", "bonus", 1, 5, 13],
	["first_coat", "cats", 2, 0, 14],
	["warm_threads", "scarves", 2, 3, 15],
]


static func value(metric: String, snapshot: Dictionary) -> int:
	if metric == "cats":
		return snapshot.owned.cat.size()
	if metric == "cities":
		return snapshot.owned.city.size()
	if metric == "scarves":
		return snapshot.owned.scarf.size()
	return int(snapshot.stats.get(metric, 0))


static func award(snapshot: Dictionary) -> int:
	var coins := 0
	for entry in ENTRIES:
		if not snapshot.achievements.has(entry[0]) and value(entry[1], snapshot) >= entry[2]:
			snapshot.achievements.append(entry[0])
			coins += int(entry[3])
	return coins
