extends Node
## Autoload "Save": persistent player data, settings and personal bests.
## Stored in a ConfigFile under user:// so it works identically on web (IndexedDB
## backed storage), desktop and future native mobile builds.

signal setting_changed(key: String, value: Variant)
signal best_changed(best_score: int)

const DEFAULT_PATH := "user://krovovi_save.cfg"
const SECTION := "krovovi"
const SAVE_VERSION := 4

const DEFAULTS := {
	"save_version": SAVE_VERSION,
	"best_score": 0,
	"best_perfects": 0,
	"runs_played": 0,
	"route_completions": 0,
	"bonus_best_score": 0,
	"bonus_best_perfects": 0,
	"bonus_runs_played": 0,
	"bonus_route_completions": 0,
	"endless_best_score": 0,
	"endless_best_perfects": 0,
	"endless_runs_played": 0,
	"endless_route_completions": 0,
	"assisted_best_score": 0,
	"tutorial_done": false,
	"language": "",
	"music_on": true,
	"sfx_on": true,
	"haptics_on": true,
	"reduced_motion": false,
	"v2_charge_guide": false,
}

## Overridable so automated tests never touch the player's real save file.
var save_path: String = DEFAULT_PATH
var _data: Dictionary = {}
var _loaded: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_data()


func load_data() -> void:
	_data = DEFAULTS.duplicate(true)
	_loaded = false
	var cfg := ConfigFile.new()
	var err := cfg.load(save_path)
	if err == OK:
		for key in DEFAULTS.keys():
			if cfg.has_section_key(SECTION, key):
				var value: Variant = cfg.get_value(SECTION, key)
				# Guard against corrupted or hand-edited values.
				if typeof(value) == typeof(DEFAULTS[key]):
					_data[key] = value
		_loaded = true
	_data["save_version"] = SAVE_VERSION
	for prefix in ["", "bonus_", "endless_"]:
		for field in ["best_score", "best_perfects", "runs_played", "route_completions"]:
			var key: String = prefix + field
			_data[key] = maxi(0, int(_data[key]))


func save_data() -> void:
	var cfg := ConfigFile.new()
	for key in _data.keys():
		cfg.set_value(SECTION, key, _data[key])
	var err := cfg.save(save_path)
	if err != OK:
		push_warning("KROVOVI: could not write save file (%s): %s" % [save_path, error_string(err)])


## Wipe everything and start fresh (used by tests and a future reset option).
func reset_all() -> void:
	_data = DEFAULTS.duplicate(true)
	save_data()
	for key in DEFAULTS.keys():
		setting_changed.emit(key, _data[key])
	best_changed.emit(best_score())


func get_value(key: String) -> Variant:
	if _data.has(key):
		return _data[key]
	return DEFAULTS.get(key)


func set_value(key: String, value: Variant, persist: bool = true) -> void:
	if not DEFAULTS.has(key):
		push_warning("KROVOVI: unknown save key '%s'" % key)
		return
	if _data.get(key) == value:
		return
	_data[key] = value
	if persist:
		save_data()
	setting_changed.emit(key, value)


func best_score(route_id: String = "main") -> int:
	return int(_data.get(_score_prefix(route_id) + "best_score", 0))


func _score_prefix(route_id: String) -> String:
	return route_id + "_" if route_id in ["bonus", "endless"] else ""


func bonus_unlocked() -> bool:
	# The main completion counter is the authoritative unlock, including old saves.
	return int(_data.get("route_completions", 0)) > 0


func is_tutorial_done() -> bool:
	return bool(_data.get("tutorial_done", false))


func mark_tutorial_done() -> void:
	set_value("tutorial_done", true)


## Record a finished run. Returns:
## {"score": int, "previous_best": int, "best": int, "new_record": bool}
## A new record requires beating a previous best greater than zero, or scoring
## above zero when there was no record yet.
func submit_run(score: int, perfects: int = 0, completed: bool = false, route_id: String = "main") -> Dictionary:
	var prefix := _score_prefix(route_id)
	var previous_best := best_score(route_id)
	var was_unlocked := bonus_unlocked()
	var new_record := score > previous_best and score > 0
	if new_record:
		_data[prefix + "best_score"] = score
		_data[prefix + "best_perfects"] = perfects
	elif score == previous_best and score > 0:
		_data[prefix + "best_perfects"] = maxi(perfects, int(_data[prefix + "best_perfects"]))
	_data[prefix + "runs_played"] = int(_data[prefix + "runs_played"]) + 1
	if completed:
		_data[prefix + "route_completions"] = int(_data[prefix + "route_completions"]) + 1
	save_data()
	if new_record and prefix == "":
		best_changed.emit(score)
	return {
		"score": score,
		"previous_best": previous_best,
		"best": best_score(route_id),
		"new_record": new_record,
		"bonus_just_unlocked": not was_unlocked and bonus_unlocked(),
	}
