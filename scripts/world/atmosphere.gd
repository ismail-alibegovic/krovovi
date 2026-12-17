class_name Atmosphere
extends RefCounted
## The player's chosen scene atmosphere (Settings): dusk, night, rain or snow.
## Purely visual: it changes sky, light and weather particles, never timing,
## physics or course generation.

const KEY := "atmosphere"


static func current() -> String:
	var value := str(Save.get_value(KEY)) if Save != null else "dusk"
	return value if value in CityStyle.ATMOSPHERES else "dusk"


## Share of lit windows: more lights after dark and in bad weather.
static func lit_chance(mode: String = "") -> float:
	match mode if not mode.is_empty() else current():
		"night":
			return 0.62
		"rain", "snow":
			return 0.55
	return 0.42


static func is_night(mode: String = "") -> bool:
	return (mode if not mode.is_empty() else current()) != "dusk"


## Light on the painted building art: warm at dusk, cooler after dark.
static func art_tint(mode: String = "") -> Color:
	match mode if not mode.is_empty() else current():
		"night":
			return Color(0.74, 0.76, 0.9)
		"rain":
			return Color(0.84, 0.86, 0.94)
		"snow":
			return Color(0.92, 0.94, 1.0)
	return Color(0.97, 0.94, 0.94)
