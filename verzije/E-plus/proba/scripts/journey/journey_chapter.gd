class_name JourneyChapter
extends Resource
## One city of the Journey: up to [constant SLOTS] handcrafted levels in order.
## Levels that are not authored yet are simply absent; the chapter screen shows
## them as quiet "coming later" steps.

const SLOTS := 20

@export var city: String = "sarajevo"
@export var title_key: String = ""
@export var levels: Array[JourneyLevel] = []


func level_count() -> int:
	return levels.size()


func max_stars() -> int:
	return levels.size() * 3


func level_at(number: int) -> JourneyLevel:
	for level in levels:
		if level != null and level.number == number:
			return level
	return null
