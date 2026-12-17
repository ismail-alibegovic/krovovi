extends Node
## Autoload "Save": persistent player data, settings and personal bests.
## Stored in a ConfigFile under user:// so it works identically on web (IndexedDB
## backed storage), desktop and future native mobile builds.

signal setting_changed(key: String, value: Variant)
signal best_changed(best_score: int)

const DEFAULT_PATH := "user://krovovi_save.cfg"
const SECTION := "krovovi"
const SAVE_VERSION := 1

const DEFAULTS := {
	"save_version": SAVE_VERSION,
	"best_score": 0,
	"best_perfects": 0,
	"runs_played": 0,
	"route_completions": 0,
	"tutorial_done": false,
	"language": "",
	"music_on": true,
	"sfx_on": true,
	"haptics_on": true,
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
	_data["best_score"] = maxi(0, int(_data["best_score"]))
	_data["runs_played"] = maxi(0, int(_data["runs_played"]))
	_data["route_completions"] = maxi(0, int(_data["route_completions"]))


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


func best_score() -> int:
	return int(_data.get("best_score", 0))


func is_tutorial_done() -> bool:
	return bool(_data.get("tutorial_done", false))


func mark_tutorial_done() -> void:
	set_value("tutorial_done", true)


## Record a finished run. Returns:
## {"score": int, "previous_best": int, "best": int, "new_record": bool}
## A new record requires beating a previous best greater than zero, or scoring
## above zero when there was no record yet.
func submit_run(score: int, perfects: int = 0, completed: bool = false) -> Dictionary:
	var previous_best := best_score()
	var new_record := score > previous_best and score > 0
	if new_record:
		_data["best_score"] = score
		_data["best_perfects"] = perfects
	elif score == previous_best and score > 0 and perfects > int(_data.get("best_perfects", 0)):
		_data["best_perfects"] = perfects
	_data["runs_played"] = int(_data.get("runs_played", 0)) + 1
	if completed:
		_data["route_completions"] = int(_data.get("route_completions", 0)) + 1
	save_data()
	if new_record:
		best_changed.emit(score)
	return {
		"score": score,
		"previous_best": previous_best,
		"best": best_score(),
		"new_record": new_record,
	}
