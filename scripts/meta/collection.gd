extends Node
## Shared offline inventory, separated from the pre-M2 score save.
signal changed
var ledger := ProgressionStore.new()


func _ready() -> void:
	ledger.read()
	ledger.import_legacy(
		int(Save.get_value("runs_played")) + int(Save.get_value("bonus_runs_played")) + int(Save.get_value("endless_runs_played")),
		int(Save.get_value("route_completions")), int(Save.get_value("bonus_route_completions")))



func selected(group: String) -> String:
	return ledger.chosen(group)


func balance() -> int:
	return int(ledger.state.coins)


func reserve_run() -> int:
	return ledger.reserve_run()


func settle(run: int, roofs: int, triples: int) -> int:
	var earned := ledger.settle(run, ProgressionStore.reward(roofs, triples))
	if earned > 0:
		changed.emit()
	return earned


func choose(group: String, item: String, purchase: bool = false) -> bool:
	if not ledger.choose(group, item, purchase):
		return false
	changed.emit()
	return true

func finish(run: int, summary: Dictionary, now: int) -> Dictionary:
	var result := ledger.finish(run, summary, now)
	return result
