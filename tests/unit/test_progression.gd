extends TestCase

const TEST_PATH := "user://unit_m2_inventory"


func setup() -> void:
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(TEST_PATH + slot)


func teardown() -> void:
	setup()


func ledger() -> ProgressionStore:
	var result := ProgressionStore.new()
	result.path = TEST_PATH
	result.read()
	return result


func test_no_ads_first_unlock_and_idempotent_purchase() -> void:
	var s := ledger()
	check_eq(s.chosen("city"), "sarajevo")
	check_eq(s.chosen("cat"), "black")
	check_eq(s.state.coins, 0.0)
	check(not s.choose("cat", "orange", true), "no coins yet")
	for jumps in [4, 5, 5]:
		var attempt := s.reserve_run()
		var reward := ProgressionStore.reward(jumps, 0)
		check_eq(s.settle(attempt, reward), reward)
		check_eq(s.settle(attempt, reward), 0)
	check_eq(int(s.state.coins), 20)
	check(s.choose("cat", "orange", true), "first cat from three short runs")
	check(s.choose("cat", "orange", true), "same selection is a non-spending no-op")
	check(not s.choose("cat", "invalid", true), "invalid item")
	s = ledger()
	check_eq(int(s.state.coins), 2)
	check_eq(s.chosen("cat"), "orange")
	check(s.has_item("cat", "black") and s.has_item("cat", "orange"), "owned cats persist")
	check(s.choose("cat", "black"), "can switch back without paying")
	check(s.choose("cat", "orange"), "reselect owned item without paying")
	check_eq(int(s.state.coins), 2)


func test_interrupt_and_corrupt_active_slot_recovers_prior_snapshot() -> void:
	var s := ledger()
	var run := s.reserve_run()
	check_eq(s.settle(run, 26), 26)
	var old_rev := int(s.state.revision)
	check(s.choose("cat", "orange", true), "buy before simulating interrupted disk write")
	var active := int(s.state.revision) % 2
	var f := FileAccess.open(TEST_PATH + "." + str(active), FileAccess.WRITE)
	f.store_string("{")
	f.close()
	s = ledger()
	check(s.available, "can read the previous verified snapshot")
	check_eq(int(s.state.revision), old_rev)
	check_eq(int(s.state.coins), 26)
	check_eq(s.chosen("cat"), "black")
	check_eq(s.settle(run, 26), 0)
	check(s.choose("cat", "orange", true), "replay purchase after recovery yields one debit")
	check_eq(int(s.state.coins), 8)


func test_superseded_run_cannot_award_and_two_corrupt_slots_fail_closed() -> void:
	var s := ledger()
	var stale := s.reserve_run()
	var fresh := s.reserve_run()
	check_eq(s.settle(stale, 100), 0)
	check_eq(s.settle(fresh, 5), 5)
	check_eq(ProgressionStore.reward(2, 2), 0)
	for slot in [".0", ".1"]:
		var f := FileAccess.open(TEST_PATH + slot, FileAccess.WRITE)
		f.store_string("{}")
		f.close()
	s = ledger()
	check(not s.available, "do not overwrite both corrupt slots")
	check_eq(s.reserve_run(), 0)


func test_city_and_costumes_do_not_change_jump_geometry() -> void:
	var a := EndlessCourse.new(431)
	var t := load(Game.TUNING_PATH) as JumpTuning
	var roof := a.first()
	for city in CollectionCatalog.CITIES:
		var styled := CollectionCatalog.dress_roof(roof.def, city)
		check_eq(styled.landing_rect_local(), roof.def.landing_rect_local())
		check_eq(styled.top_rect_local(), roof.def.top_rect_local())
		check_eq(styled.facade_depth, roof.def.facade_depth)
		check(a.next(roof, t) != null, "route still generated")


func test_unlock_at_exact_and_insufficient_balance_persists() -> void:
	for pick: Array in [["cat", "tuxedo"], ["scarf", "beret"], ["city", "istanbul"]]:
		setup()
		var s := ledger()
		var group: String = pick[0]
		var item: String = pick[1]
		var price := CollectionCatalog.price(group, item)
		var poor := s.state.duplicate(true)
		poor.coins = price - 1
		check(s.commit(poor), "seed balance")
		check(not s.choose(group, item, true), item + " refused one coin short")
		check_eq(int(s.state.coins), price - 1)
		check(not s.has_item(group, item), item + " stays locked")
		var exact := s.state.duplicate(true)
		exact.coins = price
		check(s.commit(exact), "seed exact balance")
		# Selecting can also complete an achievement; that bonus is the only coin change.
		var expected := s.state.duplicate(true)
		expected.coins = 0
		expected.owned[group].append(item)
		expected.selected[group] = item
		var bonus := AchievementBook.award(expected)
		check(s.choose(group, item, true), item + " unlocks at the exact price")
		check_eq(int(s.state.coins), bonus)
		s = ledger()  # relaunch: read the saved slots again
		check(s.has_item(group, item) and s.chosen(group) == item, item + " owned and equipped after relaunch")
		check_eq(int(s.state.coins), bonus)
