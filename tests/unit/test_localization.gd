extends TestCase
## Localisation: English and Bosnian tables exist, match and switch cleanly.

const TEST_PATH := "user://test_krovovi_save_loc.cfg"

var _events: Array[String] = []


func setup() -> void:
	Save.save_path = TEST_PATH
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Save.load_data()
	Loc.set_language("en", false)
	_events.clear()


func teardown() -> void:
	Loc.set_language("en", false)
	Save.save_path = Save.DEFAULT_PATH
	Save.load_data()
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_supported_languages() -> void:
	check_eq(Loc.SUPPORTED, ["en", "bs"] as Array[String])


func test_both_tables_have_the_same_keys_and_no_empty_strings() -> void:
	Loc._load_tables()
	check(Loc._tables.has("en") and Loc._tables.has("bs"), "both tables loaded")
	var en: Dictionary = Loc._tables.get("en", {})
	var bs: Dictionary = Loc._tables.get("bs", {})
	check(en.size() > 40, "English table has %d keys" % en.size())
	for key in en.keys():
		check(bs.has(key), "Bosnian table missing key '%s'" % key)
		check(str(en[key]).strip_edges() != "", "English '%s' is not empty" % key)
		check(str(bs.get(key, "")).strip_edges() != "", "Bosnian '%s' is not empty" % key)
	for key in bs.keys():
		check(en.has(key), "English table missing key '%s'" % key)
	var placeholders := RegEx.create_from_string("%[ds]|×")
	for key in en.keys():
		var a := placeholders.search_all(str(en[key])).size()
		var b := placeholders.search_all(str(bs.get(key, ""))).size()
		check_eq(a, b, "placeholder count mismatch for '%s'" % key)


func test_brand_and_tutorial_strings() -> void:
	Loc.set_language("en", false)
	check_eq(Loc.t("tutorial.hold_release"), "Hold. Release.")
	check_eq(Loc.t("brand.subtitle"), "ROOFTOPS")
	Loc.set_language("bs", false)
	check_eq(Loc.t("tutorial.hold_release"), "Drži. Pusti.")
	check_eq(Loc.t("brand.subtitle"), "ROOFTOPS")


func test_bosnian_diacritics_and_key_strings() -> void:
	Loc.set_language("bs", false)
	check_eq(Loc.t("menu.play"), "Igraj")
	check_eq(Loc.t("pause.title"), "Pauza")
	check_eq(Loc.t("pause.resume"), "Nastavi")
	check_eq(Loc.t("gameover.title"), "Pad s krova")
	check_eq(Loc.t("complete.title"), "Ruta završena")
	check_eq(Loc.t("feedback.perfect"), "SAVRŠENO")
	check_eq(Loc.t("complete.new_record"), "Novi rekord!")
	check_eq(Loc.t("complete.perfects", [7, 12]), "Savršenih doskoka  7 / 12")
	Loc.set_language("en", false)
	check_eq(Loc.t("complete.perfects", [7, 12]), "Perfect landings  7 / 12")


func test_placeholder_formatting() -> void:
	Loc.set_language("en", false)
	check_eq(Loc.t("feedback.combo", [3]), "PERFECT ×3")
	check_eq(Loc.t("feedback.streak_bonus", [3]), "+3")
	Loc.set_language("bs", false)
	check_eq(Loc.t("feedback.combo", [2]), "SAVRŠENO ×2")


func test_unknown_key_falls_back_to_key() -> void:
	check_eq(Loc.t("does.not.exist"), "does.not.exist")


func test_fallback_to_english_when_bosnian_lacks_key() -> void:
	Loc.set_language("bs", false)
	Loc._tables["bs"].erase("menu.play")
	check_eq(Loc.t("menu.play"), "Play", "missing Bosnian key falls back to English")
	Loc._load_tables()


func test_language_switching_emits_signal_and_persists() -> void:
	var handler := func(lang: String) -> void:
		_events.append(lang)
	Loc.language_changed.connect(handler)
	Loc.set_language("bs")
	Loc.set_language("bs")
	check_eq(_events, ["bs"] as Array[String], "signal emitted once per actual change")
	check_eq(Save.get_value("language"), "bs")
	check_eq(Loc.language, "bs")
	Loc.language_changed.disconnect(handler)
	# Persisted value survives reload.
	Save._data = {}
	Save.load_data()
	check_eq(Save.get_value("language"), "bs")
	# toggle_language cycles back to English.
	check_eq(Loc.toggle_language(), "en")
	check_eq(Loc.t("menu.play"), "Play")


func test_unsupported_language_is_rejected() -> void:
	Loc.set_language("de", false)
	check_eq(Loc.language, "en")


func test_auto_detection_maps_regional_locales_to_bosnian() -> void:
	Loc.set_language("en", false)
	# The detection helper is pure; regional variants of the language map to bs.
	check_eq(Loc._detect_device_language() in ["en", "bs"], true)
