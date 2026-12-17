class_name TestCase
extends RefCounted
## Minimal zero-dependency test base class. Each test script extends this and
## defines methods named test_*. The runner (tests/test_runner.gd) calls
## before_all -> (setup -> test -> teardown)* -> after_all.

var failures: Array[String] = []
var checks: int = 0
var _current_test: String = ""


func before_all() -> void:
	pass


func after_all() -> void:
	pass


func setup() -> void:
	pass


func teardown() -> void:
	pass


func check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append("%s: %s" % [_current_test, message])
	return condition


func check_eq(actual: Variant, expected: Variant, message: String = "") -> bool:
	return check(actual == expected, "%s expected <%s> but was <%s>" % [message, str(expected), str(actual)])


func check_ne(actual: Variant, unexpected: Variant, message: String = "") -> bool:
	return check(actual != unexpected, "%s did not expect <%s>" % [message, str(unexpected)])


func check_almost(actual: float, expected: float, tolerance: float = 0.0001, message: String = "") -> bool:
	var delta := absf(actual - expected)
	return check(delta <= tolerance, "%s expected %.5f ± %.5f but was %.5f" % [message, expected, tolerance, actual])


## Runs by the runner; kept public so tests can be invoked individually.
func run_test(test_name: String) -> void:
	_current_test = test_name
	setup()
	call(test_name)
	teardown()


func set_current(test_name: String) -> void:
	_current_test = test_name
