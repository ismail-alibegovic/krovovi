class_name EscapeBook
extends RefCounted
## Isolated progression & personal best ledger for Rooftop Escape (Flow & Rush).
## Lives under ProgressionStore ledger["escape"], completely separated from
## legacy Endless records (Save), Ranked leaderboards, JourneyBook, and V2Book.
## Assisted (voluntary continue) scores are stored independently from regular
## records so competitive integrity is preserved.

const KEY := "escape"


static func empty() -> Dictionary:
	return {
		"flow_best": 0,
		"flow_best_roofs": 0,
		"flow_assisted_best": 0,
		"rush_best": 0,
		"rush_best_roofs": 0,
		"rush_assisted_best": 0,
		"runs": 0,
		"preferred_mode": EscapeRules.ROUTE_FLOW,
	}


static func sanitize(raw: Variant) -> Dictionary:
	var out := empty()
	if not (raw is Dictionary):
		return out
	var d := raw as Dictionary
	for k in ["flow_best", "flow_best_roofs", "flow_assisted_best", "rush_best", "rush_best_roofs", "rush_assisted_best", "runs"]:
		out[k] = maxi(0, int(d.get(k, 0)))
	var pref := str(d.get("preferred_mode", EscapeRules.ROUTE_FLOW))
	if pref in [EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH, "endless"]:
		out["preferred_mode"] = pref
	return out


static func best_score(book: Dictionary, route_id: String, assisted: bool = false) -> int:
	if route_id == EscapeRules.ROUTE_RUSH:
		return int(book.get("rush_assisted_best" if assisted else "rush_best", 0))
	return int(book.get("flow_assisted_best" if assisted else "flow_best", 0))


static func best_roofs(book: Dictionary, route_id: String) -> int:
	if route_id == EscapeRules.ROUTE_RUSH:
		return int(book.get("rush_best_roofs", 0))
	return int(book.get("flow_best_roofs", 0))


static func preferred_mode(book: Dictionary) -> String:
	var pref := str(book.get("preferred_mode", EscapeRules.ROUTE_FLOW))
	return pref if pref in [EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH, "endless"] else EscapeRules.ROUTE_FLOW


static func record(ledger_state: Dictionary, route_id: String, score: int, roofs: int, assisted: bool) -> Dictionary:
	var book := sanitize(ledger_state.get(KEY))
	var is_rush := route_id == EscapeRules.ROUTE_RUSH
	var score_key := ("rush_assisted_best" if assisted else "rush_best") if is_rush else ("flow_assisted_best" if assisted else "flow_best")
	var roofs_key := "rush_best_roofs" if is_rush else "flow_best_roofs"
	var prev_best := int(book.get(score_key, 0))
	var new_record := score > prev_best and score > 0
	if new_record:
		book[score_key] = score
	if not assisted and roofs > int(book.get(roofs_key, 0)):
		book[roofs_key] = roofs
	book["runs"] = int(book.get("runs", 0)) + 1
	ledger_state[KEY] = book
	return {
		"previous_best": prev_best,
		"best": int(book[score_key]),
		"new_record": new_record,
		"best_roofs": int(book[roofs_key]),
		"assisted": assisted,
	}
