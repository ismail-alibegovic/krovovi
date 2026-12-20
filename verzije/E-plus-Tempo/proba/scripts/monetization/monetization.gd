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
			var flags: Variant = cfg.get_value("qa","policy",{})
			flow.policy.apply_test_flags(flags if flags is Dictionary else {})
			flow.interstitials = flow.policy.cohort in ["B","C"]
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
	return mode != "off" and flow.impressions < flow.policy.max_ads and flow.policy.rewarded and flow.can_offer("revive")


func revive(context: String) -> bool:
	if not can_revive() or not flow.request(context,"revive"):
		return false
	accepted += 1
	flow._count("revive", "accepted")
	return true


func cancel() -> void:
	if flow.busy:
		flow.cancel()


func simulate_purchase(product: String) -> bool:
	# Session-only local test. Never invokes an SDK, store, or authoritative wallet.
	if mode != "mock" or product not in ["remove_interstitial","cosmetic_pack","city_pack","theme_pack"]:
		return false
	if not offers.apply_mock_receipt("demo:" + product, product, "verified"):
		return false
	demo_entitlements[product] = true
	return true


var offers := KrovoviTestEntitlements.new()
var round_key := ""
var base_coins := 0
var challenge_period := -1
var finished_rounds := 0
var accepted := 0
var round_offers: Array[String] = []
var _boot_ms := Time.get_ticks_msec()

func prepare_result(summary: Dictionary, usable: bool) -> void:
	round_key = ""
	round_offers.clear()
	if mode == "off" or not usable:
		return
	finished_rounds += 1
	round_key = Online.uid_request_id()
	base_coins = int(summary.get("base_coins", 0))
	challenge_period = int(summary.get("period", -1))
	var details := {
		"base_coins": base_coins,
		"challenge": int(summary.get("challenge_reward", 0)) > 0,
		"revive": not str(summary.get("revive_token", "")).is_empty(),
		"roofs": int(summary.get("jumps", 0)),
		"record_delta": int(summary.get("score", 0)) - int(summary.get("previous_best", 0)),
	}
	round_offers = flow.policy.reward_order(details, accepted, flow.impressions)
	for slot: String in round_offers:
		flow._count(slot, "offered")

func offer_allowed(slot: String) -> bool:
	if round_key.is_empty() or slot not in round_offers or flow.impressions >= flow.policy.max_ads:
		return false
	if slot != "revive" and mode != "mock":
		# Keep time-limited native QA isolated: server-backed rewards are not routed.
		return false
	if slot == "cosmetic" and offers.wardrobe:
		return false
	return not offers.earned.has(round_key + ":" + slot) and flow.can_offer(slot)

func take_offer(slot: String) -> bool:
	if slot == "revive" or not offer_allowed(slot):
		return false
	var started := flow.request(round_key, slot)
	if started:
		accepted += 1
		flow._count(slot, "accepted")
	return started

func settle_bonus(context: String, slot: String) -> bool:
	if mode != "mock" or context != round_key or slot not in round_offers:
		return false
	return offers.grant(context + ":" + slot, slot, 5 if slot == "challenge" else base_coins, challenge_period)

func test_break() -> bool:
	if mode != "mock" or round_key.is_empty() or offers.owns("remove_interstitial"):
		return false
	return flow.request(round_key, "interstitial", "", Time.get_ticks_msec() - _boot_ms, finished_rounds, true)
