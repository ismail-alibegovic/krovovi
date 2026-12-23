extends Node
## Shared offline inventory, separated from the pre-M2 score save.
signal changed
var ledger := ProgressionStore.new()
## Session-only 1-run free cosmetic/city trials granted via Rewarded Ad.
var trial_overrides: Dictionary = {}


func _ready() -> void:
	ledger.read()
	ledger.import_legacy(
		int(Save.get_value("runs_played")) + int(Save.get_value("bonus_runs_played")) + int(Save.get_value("endless_runs_played")),
		int(Save.get_value("route_completions")), int(Save.get_value("bonus_route_completions")))


func selected(group: String) -> String:
	return ledger.chosen(group)


## Returns an active 1-run trial override if set, otherwise the owned selection.
func active_selection(group: String) -> String:
	if trial_overrides.has(group):
		var item := str(trial_overrides[group])
		if CollectionCatalog.price(group, item) >= 0:
			return item
	return selected(group)


func set_trial(group: String, item: String) -> bool:
	if CollectionCatalog.price(group, item) < 0:
		return false
	trial_overrides[group] = item
	changed.emit()
	return true


func consume_trials() -> void:
	if trial_overrides.is_empty():
		return
	trial_overrides.clear()
	changed.emit()


func balance() -> int:
	return int(ledger.state.coins)


func reserve_run() -> int:
	return ledger.reserve_run()


func settle(run: int, roofs: int, triples: int) -> int:
	var earned := ledger.settle(run, ProgressionStore.reward(roofs, triples))
	if earned > 0:
		changed.emit()
	return earned


func grant_coins(amount: int, tx_key: String = "") -> int:
	var granted := ledger.grant_coins(amount, tx_key)
	if granted > 0:
		changed.emit()
	return granted


func spend_coins(amount: int) -> bool:
	if not ledger.spend_coins(amount):
		return false
	changed.emit()
	return true


func grant_item(group: String, item: String, auto_equip: bool = false) -> bool:
	if not ledger.grant_item(group, item, auto_equip):
		return false
	changed.emit()
	return true


func apply_purchase(receipt_id: String, sku: String, status: String, coins_bonus: int = 0, unlock_items: Array = [], entitlements: Array = []) -> bool:
	if not ledger.apply_purchase(receipt_id, sku, status, coins_bonus, unlock_items, entitlements):
		return false
	changed.emit()
	return true


func has_entitlement(entitlement: String) -> bool:
	return ledger.has_entitlement(entitlement)


func has_all_chapters_pass() -> bool:
	return has_entitlement("city_pack") or has_entitlement("founder_bundle")


func is_ad_free() -> bool:
	return has_entitlement("remove_interstitial") or has_entitlement("starter_pack") or has_entitlement("founder_bundle")


func choose(group: String, item: String, purchase: bool = false) -> bool:
	if not ledger.choose(group, item, purchase):
		return false
	changed.emit()
	return true


func finish(run: int, summary: Dictionary, now: int) -> Dictionary:
	var result := ledger.finish(run, summary, now)
	if int(result.get("total", 0)) > 0:
		changed.emit()
	return result


# ---------------------------------------------------------------------------
# Journey Mode (stored in the same ledger; see JourneyBook)
# ---------------------------------------------------------------------------
func journey() -> Dictionary:
	return ledger.state.get("journey", JourneyBook.empty())


## Records a finished Journey run and returns JourneyBook.record()'s summary
## plus "saved" (false when the ledger could not be written).
func record_journey(level: JourneyLevel, run: Dictionary) -> Dictionary:
	var next := ledger.state.duplicate(true)
	var result := JourneyBook.record(next, level, run)
	result["saved"] = ledger.commit(next)
	if not result.saved:
		# Keep the in-memory view honest: nothing was persisted.
		result.postcard = ""
	changed.emit()
	return result


# ---------------------------------------------------------------------------
# KROVOVI 2.0 experimental chapter (isolated section; see V2Book)
# ---------------------------------------------------------------------------
func v2() -> Dictionary:
	return ledger.state.get("krovovi2", V2Book.empty())


func v2_cat_name() -> String:
	return V2Book.cat_name(v2())


func set_v2_cat_name(new_name: String) -> bool:
	var next := ledger.state.duplicate(true)
	var section := V2Book.sanitize(next.get("krovovi2"))
	section["cat_name"] = V2Book.sanitize_cat_name(new_name)
	next["krovovi2"] = section
	var ok := ledger.commit(next)
	if ok:
		changed.emit()
	return ok


func record_v2(level: V2Level, run: Dictionary) -> Dictionary:
	var next := ledger.state.duplicate(true)
	var result := V2Book.record(next, level, run)
	result["saved"] = ledger.commit(next)
	if not result.saved:
		result.new_keepsake = ""
	changed.emit()
	return result


func escape() -> Dictionary:
	return EscapeBook.sanitize(ledger.state.get(EscapeBook.KEY))


func escape_mode() -> String:
	return EscapeBook.preferred_mode(escape())


func set_escape_mode(mode: String) -> bool:
	if mode not in [EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH, "endless"]:
		return false
	var next := ledger.state.duplicate(true)
	var eb := EscapeBook.sanitize(next.get(EscapeBook.KEY))
	if str(eb.get("preferred_mode", "")) == mode:
		return true
	eb["preferred_mode"] = mode
	next[EscapeBook.KEY] = eb
	var ok := ledger.commit(next)
	if ok:
		changed.emit()
	return ok


func record_escape(route_id: String, score: int, roofs: int, assisted: bool) -> Dictionary:
	var next := ledger.state.duplicate(true)
	var result := EscapeBook.record(next, route_id, score, roofs, assisted)
	result["saved"] = ledger.commit(next)
	changed.emit()
	return result
