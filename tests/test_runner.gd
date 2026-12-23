extends Node
## Automated test runner. Usage:
##   godot --headless --path . res://tests/test_runner.tscn
## Exits with code 0 when every test passes, 1 otherwise. A plain-text report is
## written to res://tests/reports/last_run.txt.

const TEST_SCRIPTS: Array[String] = [
	"res://tests/unit/test_tuning.gd",
	"res://tests/unit/test_jump_calculator.gd",
	"res://tests/unit/test_landing_evaluator.gd",
	"res://tests/unit/test_score_manager.gd",
	"res://tests/unit/test_route.gd",
	"res://tests/unit/test_endless_course.gd",
	"res://tests/unit/test_progression.gd",
	"res://tests/unit/test_challenges.gd",
	"res://tests/unit/test_frame_rate.gd",
	"res://tests/unit/test_save_data.gd",
	"res://tests/unit/test_localization.gd",
	"res://tests/unit/test_cat_art.gd",
	"res://tests/unit/test_charge_timer.gd",
	"res://tests/unit/test_journey.gd",
	"res://tests/unit/test_commerce.gd",
	"res://tests/unit/test_krovovi_v2.gd",
	"res://tests/unit/test_escape_and_puzzles.gd",
]
const REPORT_PATH := "res://tests/reports/last_run.txt"


func _ready() -> void:
	# Let autoloads finish _ready before tests touch them.
	await get_tree().process_frame
	var exit_code := _run_all()
	TestExit.quit(self, exit_code)


func _run_all() -> int:
	var started := Time.get_ticks_msec()
	var lines := PackedStringArray()
	var total := 0
	var failed := 0
	var checks := 0
	for path in TEST_SCRIPTS:
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			lines.append("ERROR could not load %s" % path)
			failed += 1
			total += 1
			continue
		var case_obj: TestCase = script.new()
		var methods: Array[String] = []
		for m in case_obj.get_method_list():
			var method_name := str(m["name"])
			if method_name.begins_with("test_"):
				methods.append(method_name)
		methods.sort()
		case_obj.before_all()
		var file_name := path.get_file()
		for method_name in methods:
			var before := case_obj.failures.size()
			case_obj.set_current(method_name)
			case_obj.run_test(method_name)
			total += 1
			var ok := case_obj.failures.size() == before
			if not ok:
				failed += 1
			lines.append("%s  %s :: %s" % ["PASS" if ok else "FAIL", file_name, method_name])
			for i in range(before, case_obj.failures.size()):
				lines.append("      " + case_obj.failures[i])
		case_obj.after_all()
		checks += case_obj.checks
	var elapsed := Time.get_ticks_msec() - started
	var summary := "%d tests, %d passed, %d failed, %d assertions, %d ms" % [total, total - failed, failed, checks, elapsed]
	lines.append("")
	lines.append(summary)
	var report := "\n".join(lines) + "\n"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/reports"))
	var f := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(report)
		f.close()
	print(report)
	return 0 if failed == 0 else 1
