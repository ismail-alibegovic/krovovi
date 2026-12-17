extends Node
## Offline production-shaped default is inert. All offers are QA-only, opt-in.
signal rewarded(context: String, placement: String, earned: bool, reason: String)
signal changed
var flow: KrovoviRewardFlow
var mode := "off"
var mock_course_seed := -1
var demo_entitlements: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	flow = KrovoviRewardFlow.new()
	add_child(flow)
	flow.settled.connect(func(ctx,slot,earned,why): rewarded.emit(ctx,slot,earned,why))
	flow.state_changed.connect(func(): changed.emit())
	var cfg := ConfigFile.new()
	if cfg.load("res://krovovi-monetization-qa.cfg") == OK:
		var qa := str(cfg.get_value("qa","provider","off"))
		if qa == "mock":
			enable_mock(str(cfg.get_value("qa","scenario","reward")))
			mock_course_seed = int(cfg.get_value("qa","seed",-1))
		elif qa == "admob_test":
			_try_native_test()


func enable_mock(scenario: String = "reward") -> void:
	mode = "mock"
	var mock := KrovoviMockAdProvider.new()
	mock.scenario = scenario
	flow.set_provider(mock)
	flow.allowed = true


func _try_native_test() -> void:
	const DRIVER := "res://addons/krovovi_admob_test/driver.gd"
	if not OS.is_debug_build() or not (OS.has_feature("android") or OS.has_feature("ios")) or not ResourceLoader.exists(DRIVER):
		return
	var script: Script = load(DRIVER)
	if script == null or not script.can_instantiate():
		return
	var driver := script.new() as KrovoviAdProvider
	if driver == null:
		return
	mode = "admob_test"
	flow.set_provider(driver)
	flow.allowed = true


func can_revive() -> bool:
	return mode != "off" and flow.can_offer("revive")


func revive(context: String) -> bool:
	return mode != "off" and flow.request(context,"revive")


func cancel() -> void:
	if flow.busy:
		flow.cancel()


func simulate_purchase(product: String) -> bool:
	# Session-only local test. Never invokes an SDK, store, or authoritative wallet.
	if mode != "mock" or product not in ["remove_interstitial","cosmetic_pack","city_pack","theme_pack"]:
		return false
	demo_entitlements[product] = true
	return true
