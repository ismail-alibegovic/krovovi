class_name ProgressionStore
extends RefCounted
## One offline writer. A versioned state is committed to alternating slots.
## The prior valid slot survives an interrupted/corrupt write.
const DEFAULT_PATH := "user://collection-v1"
const LIMIT := 1000000000
const DEFAULTS := {
	"version": 1, "revision": 0, "coins": 0, "last_run": 0, "settled_run": 0,
	"owned": {"city": ["sarajevo"], "cat": ["black"], "scarf": ["dusk"]},
	"selected": {"city": "sarajevo", "cat": "black", "scarf": "dusk"},
}
var path := DEFAULT_PATH
var state := DEFAULTS.duplicate(true)
var available := true


func read() -> void:
	var a := _read_slot(0)
	var b := _read_slot(1)
	var any_file := FileAccess.file_exists(path + ".0") or FileAccess.file_exists(path + ".1")
	available = not any_file or not a.is_empty() or not b.is_empty()
	state = DEFAULTS.duplicate(true)
	if not a.is_empty():
		state = a
	if not b.is_empty() and int(b.revision) > int(state.revision):
		state = b


func _read_slot(slot: int) -> Dictionary:
	var file := FileAccess.open(path + "." + str(slot), FileAccess.READ)
	if file == null or file.get_length() > 32768:
		return {}
	var envelope: Variant = JSON.parse_string(file.get_as_text())
	if not envelope is Dictionary or not envelope.get("payload") is String:
		return {}
	var payload: String = envelope.payload
	if payload.sha256_text() != envelope.get("checksum"):
		return {}
	var candidate: Variant = JSON.parse_string(payload)
	if not candidate is Dictionary or candidate.get("version") != 1:
		return {}
	for k in ["revision", "coins", "last_run", "settled_run"]:
		var v: Variant = candidate.get(k)
		if not (v is int or v is float) or v < 0 or v > LIMIT or v != floorf(v):
			return {}
	if int(candidate.settled_run) > int(candidate.last_run) or candidate.coins > LIMIT:
		return {}
	if not candidate.get("owned") is Dictionary or not candidate.get("selected") is Dictionary:
		return {}
	for group: String in DEFAULTS.owned:
		var owned: Variant = candidate.owned.get(group)
		if not owned is Array or not owned.has(DEFAULTS.selected[group]) or not owned.has(candidate.selected.get(group)):
			return {}
	return candidate


func commit(next: Dictionary) -> bool:
	if not available or int(state.revision) >= LIMIT:
		return false
	next["revision"] = int(state.revision) + 1
	var slot := int(next.revision) % 2
	var file := FileAccess.open(path + "." + str(slot), FileAccess.WRITE)
	if file == null:
		return false
	var payload := JSON.stringify(next)
	file.store_string(JSON.stringify({"payload": payload, "checksum": payload.sha256_text()}))
	file.flush()
	file.close()
	var verified := _read_slot(slot)
	if verified.is_empty() or int(verified.revision) != int(next.revision):
		return false
	state = verified
	return true


func reserve_run() -> int:
	var next := state.duplicate(true)
	if int(next.last_run) == LIMIT:
		return 0
	next.last_run = int(next.last_run) + 1
	return int(next.last_run) if commit(next) else 0


func settle(run: int, earned: int) -> int:
	if run <= 0 or run != int(state.last_run) or run <= int(state.settled_run):
		return 0
	var next := state.duplicate(true)
	next.settled_run = run
	var grant := clampi(earned, 0, LIMIT - int(next.coins))
	next.coins = int(next.coins) + grant
	return grant if commit(next) else 0


func has_item(group: String, item: String) -> bool:
	return state.owned.get(group, []).has(item)


func chosen(group: String) -> String:
	return str(state.selected.get(group, ""))


func choose(group: String, item: String, purchase: bool = false) -> bool:
	var price := CollectionCatalog.price(group, item)
	if price < 0:
		return false
	if chosen(group) == item:
		return true
	var next := state.duplicate(true)
	if not has_item(group, item):
		if not purchase or int(next.coins) < price:
			return false
		next.coins = int(next.coins) - price
		next.owned[group].append(item)
	next.selected[group] = item
	return commit(next)


static func reward(roofs: int, triples: int) -> int:
	if roofs < 3:
		return 0
	return mini(roofs, 5000) + mini(maxi(triples, 0), mini(roofs, 5000) / 3) * 2 + (3 if roofs >= 5 else 0)
