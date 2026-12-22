class_name KrovoviMockAdProvider
extends KrovoviAdProvider
## No network. Cases reproduce ordering and failure modes deterministically.
var scenario := "reward"
var manual := false
var starts := 0


func _init() -> void:
	permits_requests = true


func is_ready(placement: String) -> bool:
	return permits_requests and placement in ["revive", "double", "daily_double", "free_coins", "trial", "cosmetic", "challenge", "interstitial"]


func show_test(_placement: String, token: int, _custom_data: String = "") -> void:
	starts += 1
	if manual:
		return
	_simulate.call_deferred(token)


func _simulate(token: int) -> void:
	if scenario == "timeout":
		return
	if scenario == "no_fill":
		ad_event.emit(token,"no_fill")
		return
	ad_event.emit(token,"shown")
	await get_tree().create_timer(0.40,true).timeout
	match scenario:
		"reward":
			ad_event.emit(token,"earned")
			ad_event.emit(token,"closed")
		"duplicate":
			ad_event.emit(token,"earned")
			ad_event.emit(token,"earned")
			ad_event.emit(token,"closed")
		"reordered":
			ad_event.emit(token,"closed")
			ad_event.emit(token,"earned")
		_:
			ad_event.emit(token,"closed")
