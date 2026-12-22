extends TestCase
## Unit tests for commercial IAP catalog, persistent entitlements, Daily Rewards,
## expanded scarves/trails, and Journey/Classic coin rewards.

const TEST_PATH := "user://unit_commerce_ledger"
const BASE_TS := 1766361600 # 2025-12-22 00:00:00 UTC


func setup() -> void:
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(TEST_PATH + slot)


func teardown() -> void:
	setup()


func _ledger() -> ProgressionStore:
	var s := ProgressionStore.new()
	s.path = TEST_PATH
	s.read()
	return s


func test_daily_rewards_seven_day_ladder_and_double() -> void:
	var s := _ledger()
	var total_coins := 0
	for day_offset in 7:
		var now := BASE_TS + day_offset * ChallengeRules.DAY_SECONDS
		var st := DailyRewards.status(s, now)
		check(bool(st.can_claim), "day %d claimable" % (day_offset + 1))
		check_eq(int(st.day_index), day_offset + 1)
		var res := DailyRewards.claim(s, now)
		check(bool(res.ok), "day %d claim succeeds" % (day_offset + 1))
		total_coins += int(res.coins)
		# Second claim same day is rejected.
		check(not bool(DailyRewards.claim(s, now).ok), "day %d double claim blocked" % (day_offset + 1))
		if day_offset == 0:
			var dbl := DailyRewards.claim_double(s, now)
			check(bool(dbl.ok) and int(dbl.coins) == 15, "day 1 double reward grants +15")
			total_coins += 15
			check(not bool(DailyRewards.claim_double(s, now).ok), "day 1 cannot double twice")
		if day_offset == 6:
			check_eq(str(res.bonus_item), "gold", "day 7 awards Ottoman Gold scarf")
			check(s.has_item("scarf", "gold"), "gold scarf owned after day 7")
	# Acquiring a second scarf also awards the warm_threads achievement (+3 coins).
	check(s.state.achievements.has("warm_threads"), "day 7 scarf awards warm_threads achievement")
	check_eq(int(s.state.coins), total_coins + 3)
	# Persists across reload.
	var reloaded := _ledger()
	check_eq(int(reloaded.state.coins), total_coins + 3)
	check(reloaded.has_item("scarf", "gold"), "gold scarf persists across reload")


func test_starter_pack_and_refund_tombstone_persistence() -> void:
	var s := _ledger()
	var def := KrovoviStoreCatalog.get_sku("starter_pack")
	check(s.apply_purchase("rcpt_starter_001", "starter_pack", "verified", int(def.coins), def.items, def.entitlements), "starter pack applies")
	# 400 starter coins + 3 coins from warm_threads achievement (second scarf unlocked).
	check(s.state.achievements.has("warm_threads"), "starter pack scarf awards warm_threads achievement")
	check_eq(int(s.state.coins), 403)
	check(s.has_entitlement("remove_interstitial"), "starter pack removes interstitials")
	check(s.has_item("scarf", "crimson"), "starter pack grants ruby scarf")
	check(s.has_item("trail", "ember"), "starter pack grants ember trail")
	check(KrovoviStoreCatalog.is_owned("starter_pack", s), "starter pack marked owned")
	check(KrovoviStoreCatalog.is_owned("remove_interstitial", s), "remove_interstitial covered by starter pack")
	# Duplicate receipt is ignored.
	check(not s.apply_purchase("rcpt_starter_001", "starter_pack", "verified", int(def.coins), def.items, def.entitlements), "duplicate receipt rejected")
	check_eq(int(s.state.coins), 403)
	# Survives reload.
	s = _ledger()
	check(s.has_entitlement("remove_interstitial"), "remove_interstitial persists across reload")
	check(s.has_item("trail", "ember"), "ember trail persists across reload")
	# Refund revokes entitlement and acts as tombstone.
	check(s.apply_purchase("rcpt_starter_001", "starter_pack", "refunded", 0, [], def.entitlements), "refund records tombstone")
	check(not s.has_entitlement("remove_interstitial"), "entitlement revoked on refund")
	check(not s.apply_purchase("rcpt_starter_001", "starter_pack", "verified", int(def.coins), def.items, def.entitlements), "late verify cannot revive refunded receipt")


func test_grand_tour_pass_unlocks_journey_chapters_and_trails_purchase() -> void:
	var s := _ledger()
	var ist := JourneyCatalog.chapter("istanbul")
	var par := JourneyCatalog.chapter("paris")
	check(not JourneyBook.is_chapter_open(s.state.journey, ist, false), "istanbul locked by default")
	check(JourneyBook.is_chapter_open(s.state.journey, ist, true), "istanbul open with Grand Tour Pass")
	check(JourneyBook.is_chapter_open(s.state.journey, par, true), "paris open with Grand Tour Pass")
	check(JourneyBook.is_unlocked(s.state.journey, ist.level_at(1), true), "istanbul level 1 unlocked with pass")
	# Buy a jump trail with coins.
	check_eq(s.grant_coins(60, "test_grant_1"), 60)
	check_eq(s.grant_coins(60, "test_grant_1"), 0, "idempotent tx key prevents double grant")
	check(s.choose("trail", "ember", true), "purchase and equip ember trail")
	check_eq(s.chosen("trail"), "ember")
	check_eq(int(s.state.coins), 20)
	s = _ledger()
	check_eq(s.chosen("trail"), "ember", "selected trail survives reload")


func test_journey_and_classic_completions_award_real_coins() -> void:
	var s := _ledger()
	var run1 := s.reserve_run()
	var j_res := s.finish(run1, {"mode": "journey", "roofs": 8, "perfects": 3, "streak": 2, "combos": 0, "score": 11, "ended": "complete", "city": "sarajevo"}, BASE_TS)
	check(int(j_res.base) >= 7, "journey completion awards base coins (%d)" % int(j_res.base))
	check(int(j_res.total) >= 7, "journey coins credited")
	var run2 := s.reserve_run()
	var c_res := s.finish(run2, {"mode": "main", "roofs": 12, "perfects": 4, "streak": 2, "combos": 0, "score": 16, "ended": "complete", "city": "sarajevo"}, BASE_TS)
	check(int(c_res.base) >= 12, "classic completion awards base coins (%d)" % int(c_res.base))
	check(c_res.new_achievements is Array, "finish reports newly unlocked achievements")


func test_all_store_skus_have_localized_names_and_descriptions() -> void:
	for lang in ["en", "bs"]:
		Loc.set_language(lang, false)
		for sku: String in KrovoviStoreCatalog.SKU_ORDER:
			var name_key := "shop.sku.%s.name" % sku
			var desc_key := "shop.sku.%s.desc" % sku
			check(Loc.t(name_key) != name_key, "%s has %s" % [lang, name_key])
			check(Loc.t(desc_key) != desc_key, "%s has %s" % [lang, desc_key])
	Loc.set_language("en", false)
