extends Node
## Autoload "Loc": tiny JSON-backed localisation system.
## Translations live in res://localization/<code>.json, completely separate from
## gameplay and UI logic. Adding a language only requires a new JSON file and
## one entry in SUPPORTED.

signal language_changed(language: String)

const SUPPORTED: Array[String] = ["en", "bs"]
const DEFAULT_LANGUAGE := "en"
const TABLE_DIR := "res://localization"

var language: String = DEFAULT_LANGUAGE
var _tables: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_tables()
	var initial := DEFAULT_LANGUAGE
	var saved := str(Save.get_value("language"))
	if SUPPORTED.has(saved):
		initial = saved
	else:
		initial = _detect_device_language()
	_apply(initial)


func _load_tables() -> void:
	_tables.clear()
	for code in SUPPORTED:
		var path := "%s/%s.json" % [TABLE_DIR, code]
		var text := FileAccess.get_file_as_string(path)
		var parsed: Variant = JSON.parse_string(text) if text != "" else null
		if typeof(parsed) == TYPE_DICTIONARY:
			_tables[code] = parsed
		else:
			push_warning("KROVOVI: could not load translation table %s" % path)
			_tables[code] = {}


func _detect_device_language() -> String:
	var locale := OS.get_locale().to_lower()
	var lang := locale.get_slice("_", 0).get_slice("-", 0)
	# Bosnian, Croatian, Serbian and Serbo-Croatian locales are served Bosnian.
	if lang == "bs" or lang == "hr" or lang == "sr" or lang == "sh":
		return "bs"
	return DEFAULT_LANGUAGE


func _apply(code: String) -> void:
	language = code if SUPPORTED.has(code) else DEFAULT_LANGUAGE
	TranslationServer.set_locale(language)


## Change the active language. Persists the explicit choice unless [param persist] is false.
func set_language(code: String, persist: bool = true) -> void:
	if not SUPPORTED.has(code):
		code = DEFAULT_LANGUAGE
	if persist:
		Save.set_value("language", code)
	if code == language:
		return
	_apply(code)
	language_changed.emit(language)


func toggle_language() -> String:
	var idx := SUPPORTED.find(language)
	var next := SUPPORTED[(idx + 1) % SUPPORTED.size()]
	set_language(next)
	return next


func language_name(code: String) -> String:
	## Endonyms shown in the language switch.
	match code:
		"en": return "English"
		"bs": return "Bosanski"
	return code.to_upper()


## Translate [param key]. [param args] are applied with the % operator when the
## string contains placeholders. Falls back to English, then to the key itself.
func t(key: String, args: Array = []) -> String:
	var s: Variant = null
	if _tables.has(language):
		s = _tables[language].get(key)
	if s == null:
		s = _tables.get(DEFAULT_LANGUAGE, {}).get(key, key)
	var text := str(s)
	if not args.is_empty():
		text = text % args
	return text


func has_key(key: String) -> bool:
	return _tables.get(language, {}).has(key)
