class_name KrovoviWebAdProvider
extends KrovoviAdProvider
## Browser ad adapter bridging Godot Web builds to window.KrovoviAds
## (supports Google AdSense H5 Games Ads `adBreak`, Poki SDK, CrazyGames SDK, or local preview).

var _js_event_cb: Variant = null
var _bridge: Variant = null


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	# get_interface() logs an engine error for missing globals; probe first.
	var present: Variant = JavaScriptBridge.eval("typeof window.KrovoviAds !== 'undefined' && window.KrovoviAds !== null", true)
	if not bool(present):
		return
	_bridge = JavaScriptBridge.get_interface("KrovoviAds")
	if _bridge == null:
		return
	_js_event_cb = JavaScriptBridge.create_callback(_on_js_event)
	permits_requests = bool(_bridge.isAvailable())


func is_ready(placement: String) -> bool:
	if _bridge == null or not permits_requests:
		return false
	return bool(_bridge.isReady(placement))


func show_test(placement: String, token: int, custom_data: String = "") -> void:
	if _bridge == null or not is_ready(placement):
		ad_event.emit(token, "no_fill")
		return
	_bridge.show(placement, token, custom_data, _js_event_cb)


func cancel(token: int) -> void:
	if _bridge != null and _bridge.cancel != null:
		_bridge.cancel(token)


func open_privacy_options() -> bool:
	if _bridge != null and _bridge.openPrivacy != null:
		return bool(_bridge.openPrivacy())
	return false


func _on_js_event(args: Array) -> void:
	if args.size() < 2:
		return
	var token := int(args[0])
	var event := str(args[1])
	if event in ["shown", "earned", "closed", "no_fill", "error"]:
		ad_event.emit(token, event)
