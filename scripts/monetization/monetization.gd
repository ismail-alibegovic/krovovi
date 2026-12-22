extends Node
## Commercial & QA monetization orchestrator.
## Stays inert ("off") in unconfigured headless/test builds; activates live/web/native
## ads & IAP automatically when configured via krovovi-monetization.cfg or Web bridge.
signal rewarded(context: String, placement: String, earned: bool, reason: String)
signal purchase_settled(sku: String, ok: bool, reason: String)
signal restore_settled(count: int)
signal changed

var flow: KrovoviRewardFlow
var billing: KrovoviBillingProvider
var mode := "off" # "off", "mock", "admob_test", "live", "web", "sandbox"
var mock_course_seed := -1
var demo_entitlements: Dictionary = {}
var ad_config: Dictionary = {}
var _double_claimed_round := ""
var _pending_trial: Dictionary = {}
var _pending_daily_day := -1
var _shop_flag := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	flow = KrovoviRewardFlow.new()
	add_child(flow)
	flow.settled.connect(_on_flow_settled)
	flow.state_changed.connect(func(): changed.emit())
	billing = KrovoviBillingProvider.new()
	add_child(billing)
	billing.purchase_completed.connect(_on_billing_purchase)
	billing.purchase_failed.connect(func(sku: String, reason: String): purchase_settled.emit(sku, false, reason))
	billing.restore_completed.connect(_on_billing_restore)
	billing.prices_updated.connect(func(): changed.emit())

	var qa_cfg := ConfigFile.new()
	if qa_cfg.load("res://krovovi-monetization-qa.cfg") == OK:
		var qa := str(qa_cfg.get_value("qa", "provider", "off"))
		if qa == "mock":
			enable_mock(str(qa_cfg.get_value("qa", "scenario", "reward")))
			var flags: Variant = qa_cfg.get_value("qa", "policy", {})
			flow.policy.apply_test_flags(flags if flags is Dictionary else {})
			flow.interstitials = flow.policy.cohort in ["B", "C"]
			mock_course_seed = int(qa_cfg.get_value("qa", "seed", -1))
		elif qa == "admob_test":
			_try_native_admob(true)
		return

	var live_cfg := ConfigFile.new()
	if live_cfg.load("res://krovovi-monetization.cfg") == OK:
		_load_commercial_config(live_cfg)
		return

	# On Web builds, attach seamlessly if window.KrovoviAds / KrovoviBilling is active.
	if OS.has_feature("web"):
		_try_web_commerce()
	elif OS.has_feature("android") or OS.has_feature("ios"):
		billing.initialize("auto")


func _load_commercial_config(cfg: ConfigFile) -> void:
	var enabled := bool(cfg.get_value("commerce", "enabled", false))
	_shop_flag = bool(cfg.get_value("commerce", "shop_enabled", true))
	var billing_mode := str(cfg.get_value("commerce", "billing", "auto"))
	billing.initialize(billing_mode)
	if not enabled:
		return
	var policy_flags := {
		"cohort": str(cfg.get_value("commerce", "cohort", "B")),
		"free_rounds": int(cfg.get_value("commerce", "free_rounds", 5)),
		"min_session_ms": int(cfg.get_value("commerce", "min_session_ms", 300000)),
		"cooldown_ms": int(cfg.get_value("commerce", "cooldown_ms", 150000)),
		"max_interstitials": int(cfg.get_value("commerce", "max_interstitials", 2)),
		"min_after_reward_ms": int(cfg.get_value("commerce", "min_after_reward_ms", 180000)),
		"max_ads": int(cfg.get_value("commerce", "max_ads", 5)),
		"rewarded": bool(cfg.get_value("commerce", "rewarded", true)),
	}
	flow.policy.apply_test_flags(policy_flags)
	flow.interstitials = bool(cfg.get_value("commerce", "interstitials", true)) and flow.policy.cohort in ["B", "C"]
	ad_config = {
		"android_rewarded": str(cfg.get_value("admob", "android_rewarded", "")),
		"android_interstitial": str(cfg.get_value("admob", "android_interstitial", "")),
		"ios_rewarded": str(cfg.get_value("admob", "ios_rewarded", "")),
		"ios_interstitial": str(cfg.get_value("admob", "ios_interstitial", "")),
		"child_directed": bool(cfg.get_value("admob", "child_directed", false)),
	}
	var provider_kind := str(cfg.get_value("commerce", "provider", "auto"))
	if provider_kind == "sandbox":
		enable_sandbox()
	elif provider_kind == "web" or (provider_kind == "auto" and OS.has_feature("web")):
		_try_web_commerce()
	elif provider_kind == "admob" or (provider_kind == "auto" and (OS.has_feature("android") or OS.has_feature("ios"))):
		_try_native_admob(false)


func _try_web_commerce() -> void:
	billing.initialize("auto")
	var web_ads := KrovoviWebAdProvider.new()
	flow.set_provider(web_ads)
	if web_ads.permits_requests:
		mode = "web"
		flow.policy.apply_test_flags({"cohort": "B", "max_ads": 5})
		flow.interstitials = true
		flow.allowed = true
		changed.emit()


func enable_mock(scenario: String = "reward") -> void:
	mode = "mock"
	var mock := KrovoviMockAdProvider.new()
	mock.scenario = scenario
	flow.set_provider(mock)
	flow.allowed = true


## Commercial sandbox mode: real persistent ProgressionStore wallet & entitlements,
## local simulated ads & billing for full end-to-end playtesting.
func enable_sandbox(scenario: String = "reward") -> void:
	mode = "sandbox"
	var mock := KrovoviMockAdProvider.new()
	mock.scenario = scenario
	flow.set_provider(mock)
	flow.policy.apply_test_flags({"cohort": "B", "max_ads": 5})
	flow.interstitials = true
	flow.allowed = true
	billing.initialize("sandbox")
	changed.emit()


func _try_native_admob(debug_only: bool) -> void:
	const DRIVER := "res://addons/krovovi_admob_test/driver.gd"
	if debug_only and not OS.is_debug_build():
		return
	if not (OS.has_feature("android") or OS.has_feature("ios")) or not ResourceLoader.exists(DRIVER):
		return
	var script: Script = load(DRIVER)
	if script == null or not script.can_instantiate():
		return
	var driver := script.new() as KrovoviAdProvider
	if driver == null:
		return
	if not debug_only and driver.has_method("configure_units"):
		driver.call("configure_units", ad_config)
	mode = "admob_test" if debug_only else "live"
	flow.set_provider(driver)
	flow.allowed = true


func is_live_commerce() -> bool:
	return mode in ["live", "web", "sandbox"]


func shop_enabled() -> bool:
	return _shop_flag


func ads_removed() -> bool:
	return Collection.is_ad_free() or offers.owns("remove_interstitial")


func open_privacy_options() -> bool:
	if is_instance_valid(flow.provider) and flow.provider.has_method("open_privacy_options"):
		return bool(flow.provider.call("open_privacy_options"))
	return false


func can_revive() -> bool:
	return mode != "off" and flow.impressions < flow.policy.max_ads and flow.policy.rewarded and flow.can_offer("revive")


func revive(context: String) -> bool:
	if not can_revive() or not flow.request(context, "revive"):
		return false
	accepted += 1
	flow._count("revive", "accepted")
	return true


func can_offer_reward(slot: String) -> bool:
	if mode == "off" or not flow.policy.rewarded:
		return false
	if slot == "free_coins" and not can_claim_free_coins():
		return false
	if slot == "double" and is_live_commerce():
		if round_key.is_empty() or _double_claimed_round == round_key or base_coins <= 0:
			return false
	return flow.can_offer(slot)


func request_reward(context: String, slot: String) -> bool:
	if not can_offer_reward(slot):
		return false
	var started := flow.request(context, slot)
	if started:
		accepted += 1
		flow._count(slot, "accepted")
	return started


func request_trial(group: String, item: String) -> bool:
	if not can_offer_reward("trial"):
		return false
	_pending_trial = {"group": group, "item": item}
	return request_reward("trial:%s:%s" % [group, item], "trial")


func request_daily_double(day_id: int) -> bool:
	if not can_offer_reward("daily_double"):
		return false
	_pending_daily_day = day_id
	return request_reward("daily_double:%d" % day_id, "daily_double")


func free_coins_remaining(now: int = -1) -> int:
	var ts := now if now >= 0 else int(Time.get_unix_time_from_system())
	var today := ChallengeRules.day(ts)
	var comm: Dictionary = Collection.ledger.state.get("commerce", {})
	var used := int(comm.get("daily_ad_count", 0)) if int(comm.get("daily_ad_day", -1)) == today else 0
	return maxi(0, KrovoviStoreCatalog.FREE_COINS_DAILY_LIMIT - used)


func can_claim_free_coins(now: int = -1) -> bool:
	return free_coins_remaining(now) > 0


func _grant_free_coins(now: int = -1) -> int:
	var ts := now if now >= 0 else int(Time.get_unix_time_from_system())
	var today := ChallengeRules.day(ts)
	if free_coins_remaining(ts) <= 0:
		return 0
	var next := Collection.ledger.state.duplicate(true)
	var comm: Dictionary = ProgressionStore._sanitize_commerce(next.get("commerce"))
	if int(comm.daily_ad_day) != today:
		comm.daily_ad_day = today
		comm.daily_ad_count = 0
	comm.daily_ad_count = int(comm.daily_ad_count) + 1
	next["commerce"] = comm
	next.coins = mini(ProgressionStore.LIMIT, int(next.coins) + KrovoviStoreCatalog.FREE_COINS_REWARD)
	if Collection.ledger.commit(next):
		Collection.changed.emit()
		return KrovoviStoreCatalog.FREE_COINS_REWARD
	return 0


func cancel() -> void:
	if flow.busy:
		flow.cancel()


func purchase_sku(sku: String) -> bool:
	var def := KrovoviStoreCatalog.get_sku(sku)
	if def.is_empty():
		return false
	if not bool(def.consumable) and KrovoviStoreCatalog.is_owned(sku, Collection.ledger):
		purchase_settled.emit(sku, false, "already_owned")
		return false
	return billing.purchase(sku)


func restore_purchases() -> void:
	billing.restore()


func _on_billing_purchase(sku: String, receipt_id: String, _provider: String) -> void:
	var def := KrovoviStoreCatalog.get_sku(sku)
	if def.is_empty():
		purchase_settled.emit(sku, false, "invalid")
		return
	var ok := Collection.apply_purchase(
		receipt_id,
		sku,
		"verified",
		int(def.get("coins", 0)),
		def.get("items", []),
		def.get("entitlements", [])
	)
	if ok:
		Audio.play_unlock()
		Audio.haptic("perfect")
		changed.emit()
	purchase_settled.emit(sku, ok, "ok" if ok else "duplicate")


func _on_billing_restore(skus: Array) -> void:
	changed.emit()
	restore_settled.emit(skus.size())


func _on_flow_settled(ctx: String, slot: String, earned: bool, why: String) -> void:
	if earned and is_live_commerce():
		match slot:
			"double":
				if ctx == round_key and _double_claimed_round != round_key and base_coins > 0:
					if Collection.grant_coins(base_coins, "double:" + round_key) > 0:
						_double_claimed_round = round_key
						Audio.play_coin_gain()
			"free_coins":
				if _grant_free_coins() > 0:
					Audio.play_coin_gain()
			"daily_double":
				var res := DailyRewards.claim_double(Collection.ledger, int(Time.get_unix_time_from_system()))
				if bool(res.ok):
					Collection.changed.emit()
					Audio.play_coin_gain()
			"trial":
				if not _pending_trial.is_empty():
					Collection.set_trial(str(_pending_trial.group), str(_pending_trial.item))
					Audio.play_unlock()
					_pending_trial.clear()
	rewarded.emit(ctx, slot, earned, why)


func simulate_purchase(product: String) -> bool:
	# Session-only local test. Never invokes an SDK, store, or authoritative wallet.
	if mode != "mock" or product not in ["remove_interstitial", "cosmetic_pack", "city_pack", "theme_pack"]:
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
	_double_claimed_round = ""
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
	if slot != "revive" and mode != "mock" and not is_live_commerce():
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
	if mode == "off" or round_key.is_empty() or ads_removed():
		return false
	if mode != "mock" and not is_live_commerce():
		return false
	return flow.request(round_key, "interstitial", "", Time.get_ticks_msec() - _boot_ms, finished_rounds, true)
