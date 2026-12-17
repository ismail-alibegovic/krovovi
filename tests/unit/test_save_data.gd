extends TestCase
## SaveData autoload: personal best persistence and settings.

const TEST_PATH := "user://test_krovovi_save.cfg"


func setup() -> void:
	Save.save_path = TEST_PATH
	_remove_test_file()
	Save.load_data()


func teardown() -> void:
	Save.save_path = Save.DEFAULT_PATH
	Save.load_data()
	_remove_test_file()


func _remove_test_file() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_defaults_on_fresh_save() -> void:
	check_eq(Save.best_score(), 0)
	check_eq(Save.is_tutorial_done(), false)
	check_eq(Save.get_value("music_on"), true)
	check_eq(Save.get_value("sfx_on"), true)
	check_eq(Save.get_value("haptics_on"), true)
	check_eq(Save.get_value("language"), "")


func test_corrupt_values_fall_back_to_defaults() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("krovovi", "best_score", "not a number")
	cfg.set_value("krovovi", "music_on", 5)
	cfg.set_value("krovovi", "unknown_key", 1)
	cfg.save(TEST_PATH)
	Save.load_data()
	check_eq(Save.best_score(), 0, "corrupt best score ignored")
	check_eq(Save.get_value("music_on"), true, "wrong-typed setting ignored")
	check_eq(Save.get_value("unknown_key"), null, "unknown keys are not loaded")


func test_first_scoring_run_sets_a_record() -> void:
	var r := Save.submit_run(0, 0, false)
	check_eq(r["new_record"], false, "zero score is not a record")
	check_eq(Save.best_score(), 0)
	r = Save.submit_run(5, 2, false)
	check_eq(r["new_record"], true)
	check_eq(r["previous_best"], 0)
	check_eq(r["best"], 5)
	check_eq(Save.best_score(), 5)


func test_record_requires_strictly_higher_score() -> void:
	Save.submit_run(10, 4, true)
	var lower := Save.submit_run(7, 3, false)
	check_eq(lower["new_record"], false)
	check_eq(lower["best"], 10)
	var equal := Save.submit_run(10, 4, false)
	check_eq(equal["new_record"], false, "tying the best is not a new record")
	var higher := Save.submit_run(12, 5, true)
	check_eq(higher["new_record"], true)
	check_eq(higher["previous_best"], 10)
	check_eq(Save.best_score(), 12)
	check_eq(Save.get_value("best_perfects"), 5)


func test_run_counters() -> void:
	Save.submit_run(3, 1, false)
	Save.submit_run(9, 3, true)
	Save.submit_run(2, 0, false)
	check_eq(Save.get_value("runs_played"), 3)
	check_eq(Save.get_value("route_completions"), 1)


func test_best_score_persists_across_reload() -> void:
	Save.submit_run(17, 6, true)
	# Simulate an app restart: wipe memory and load from disk again.
	Save._data = {}
	Save.load_data()
	check_eq(Save.best_score(), 17)
	check_eq(Save.get_value("route_completions"), 1)
	check_eq(Save.get_value("runs_played"), 1)


func test_settings_persist_and_emit_signal() -> void:
	var seen: Array = []
	var handler := func(key: String, value: Variant) -> void:
		seen.append([key, value])
	Save.setting_changed.connect(handler)
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Save.set_value("language", "bs")
	Save.set_value("haptics_on", false)
	Save.set_value("tutorial_done", true)
	Save.setting_changed.disconnect(handler)
	check_eq(seen.size(), 5, "each change emits once")
	check_eq(seen[0][0], "music_on")
	check_eq(seen[0][1], false)
	# No signal when the value does not change.
	var count_before := seen.size()
	Save.setting_changed.connect(handler)
	Save.set_value("music_on", false)
	Save.setting_changed.disconnect(handler)
	check_eq(seen.size(), count_before, "unchanged values do not emit")
	Save.load_data()
	check_eq(Save.get_value("music_on"), false)
	check_eq(Save.get_value("sfx_on"), false)
	check_eq(Save.get_value("language"), "bs")
	check_eq(Save.get_value("haptics_on"), false)
	check_eq(Save.is_tutorial_done(), true)


func test_reset_all_restores_defaults() -> void:
	Save.submit_run(20, 8, true)
	Save.set_value("music_on", false)
	Save.set_value("language", "bs")
	Save.reset_all()
	check_eq(Save.best_score(), 0)
	check_eq(Save.get_value("music_on"), true)
	check_eq(Save.get_value("language"), "")
	check_eq(Save.get_value("runs_played"), 0)


func test_bonus_unlock_and_independent_records_survive_reload() -> void:
	check_eq(Save.bonus_unlocked(), false)
	Save.submit_run(7, 3, false)
	check_eq(Save.bonus_unlocked(), false)
	var result := Save.submit_run(24, 9, true)
	check_eq(result["bonus_just_unlocked"], true)
	Save.submit_run(14, 5, true, "bonus")
	Save.load_data()
	check_eq(Save.bonus_unlocked(), true)
	check_eq(Save.best_score(), 24)
	check_eq(Save.best_score("bonus"), 14)
	check_eq(Save.get_value("route_completions"), 1)
	check_eq(Save.get_value("bonus_route_completions"), 1)


func test_v1_completed_save_unlocks_bonus_without_resetting_record() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("krovovi", "save_version", 1)
	legacy.set_value("krovovi", "best_score", 21)
	legacy.set_value("krovovi", "route_completions", 1)
	legacy.save(TEST_PATH)
	Save.load_data()
	check_eq(Save.bonus_unlocked(), true)
	check_eq(Save.best_score(), 21)
	check_eq(Save.best_score("bonus"), 0)
