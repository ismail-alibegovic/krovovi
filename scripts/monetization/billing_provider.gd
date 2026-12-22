class_name KrovoviBillingProvider
extends Node
## Multi-platform IAP billing adapter:
##  - Android: GodotGooglePlayBilling v2+ singleton
##  - iOS: InAppStore / StoreKit singleton
##  - Web: window.KrovoviBilling JavaScript bridge (Stripe / LemonSqueezy / Poki / CrazyGames)
##  - Sandbox: local QA simulation when explicitly configured

signal purchase_completed(sku: String, receipt_id: String, provider: String)
signal purchase_failed(sku: String, reason: String)
signal restore_completed(skus: Array)
signal prices_updated

var backend := "none" # "play", "appstore", "web", "sandbox", "none"
var localized_prices: Dictionary = {}
var _play: Object = null
var _ios: Object = null
var _js_buy_cb: Variant = null
var _js_restore_cb: Variant = null
var _js_prices_cb: Variant = null
var _pending_sku := ""


func initialize(preferred: String = "auto") -> void:
	if preferred == "sandbox":
		backend = "sandbox"
		return
	if OS.has_feature("android") and Engine.has_singleton("GodotGooglePlayBilling"):
		_init_google_play()
		return
	if OS.has_feature("ios") and Engine.has_singleton("InAppStore"):
		_init_ios_store()
		return
	if OS.has_feature("web") and _init_web_billing():
		return
	if preferred == "sandbox_fallback":
		backend = "sandbox"
	else:
		backend = "none"


func is_available() -> bool:
	return backend != "none"


func display_price(sku: String) -> String:
	if localized_prices.has(sku):
		return str(localized_prices[sku])
	return str(KrovoviStoreCatalog.get_sku(sku).get("price_usd", ""))


func purchase(sku: String) -> bool:
	var def := KrovoviStoreCatalog.get_sku(sku)
	if def.is_empty() or backend == "none":
		purchase_failed.emit(sku, "unavailable")
		return false
	_pending_sku = sku
	var store_id := str(def.store_id)
	match backend:
		"play":
			if _play != null and _play.has_method("purchase"):
				_play.call("purchase", store_id)
				return true
		"appstore":
			if _ios != null and _ios.has_method("purchase"):
				_ios.call("purchase", {"product_id": store_id})
				return true
		"web":
			var bridge: Variant = _js_interface("KrovoviBilling")
			if bridge != null:
				bridge.purchase(sku, store_id, _js_buy_cb)
				return true
		"sandbox":
			var receipt := "sandbox_%s_%d" % [sku, Time.get_ticks_usec()]
			call_deferred("_emit_sandbox_ok", sku, receipt)
			return true
	purchase_failed.emit(sku, "unavailable")
	return false


func restore() -> bool:
	match backend:
		"play":
			if _play != null and _play.has_method("queryPurchases"):
				_play.call("queryPurchases", "inapp")
				return true
		"appstore":
			if _ios != null and _ios.has_method("restore_purchases"):
				_ios.call("restore_purchases")
				return true
		"web":
			var bridge: Variant = _js_interface("KrovoviBilling")
			if bridge != null:
				bridge.restore(_js_restore_cb)
				return true
		"sandbox":
			var owned: Array = []
			for sku: String in KrovoviStoreCatalog.SKU_ORDER:
				if KrovoviStoreCatalog.is_owned(sku, Collection.ledger):
					owned.append(sku)
			restore_completed.emit(owned)
			return true
	restore_completed.emit([])
	return false


func _emit_sandbox_ok(sku: String, receipt: String) -> void:
	_pending_sku = ""
	purchase_completed.emit(sku, receipt, "sandbox")


# ---------------------------------------------------------------------------
# Google Play Billing (Android)
# ---------------------------------------------------------------------------
func _init_google_play() -> void:
	_play = Engine.get_singleton("GodotGooglePlayBilling")
	if _play == null:
		return
	backend = "play"
	if _play.has_signal("connected"):
		_play.connect("connected", _on_play_connected)
	if _play.has_signal("sku_details_query_completed"):
		_play.connect("sku_details_query_completed", _on_play_prices)
	if _play.has_signal("purchases_updated"):
		_play.connect("purchases_updated", _on_play_purchases)
	if _play.has_signal("query_purchases_response"):
		_play.connect("query_purchases_response", _on_play_restore)
	if _play.has_signal("purchase_error"):
		_play.connect("purchase_error", func(_code, _msg): purchase_failed.emit(_pending_sku, "store_error"))
	if _play.has_method("startConnection"):
		_play.call("startConnection")


func _on_play_connected() -> void:
	var ids := PackedStringArray()
	for sku: String in KrovoviStoreCatalog.SKU_ORDER:
		ids.append(str(KrovoviStoreCatalog.SKUS[sku].store_id))
	if _play.has_method("querySkuDetails"):
		_play.call("querySkuDetails", ids, "inapp")


func _on_play_prices(details: Array) -> void:
	for item: Variant in details:
		if item is Dictionary:
			var sku := KrovoviStoreCatalog.sku_for_store_id(str(item.get("sku", item.get("productId", ""))))
			var price := str(item.get("price", ""))
			if not sku.is_empty() and not price.is_empty():
				localized_prices[sku] = price
	prices_updated.emit()


func _on_play_purchases(purchases: Array) -> void:
	for p: Variant in purchases:
		if not p is Dictionary:
			continue
		if int(p.get("purchase_state", 0)) != 1:
			continue
		var store_id := str(p.get("sku", p.get("skus", [""])[0] if p.get("skus") is Array and not p.get("skus").is_empty() else ""))
		var sku := KrovoviStoreCatalog.sku_for_store_id(store_id)
		var token := str(p.get("purchase_token", ""))
		if sku.is_empty() or token.is_empty():
			continue
		var def := KrovoviStoreCatalog.get_sku(sku)
		if bool(def.get("consumable", false)) and _play.has_method("consumePurchase"):
			_play.call("consumePurchase", token)
		elif not bool(p.get("is_acknowledged", false)) and _play.has_method("acknowledgePurchase"):
			_play.call("acknowledgePurchase", token)
		purchase_completed.emit(sku, token, "google")


func _on_play_restore(result: Dictionary) -> void:
	var restored: Array = []
	var rows: Variant = result.get("purchases", [])
	if rows is Array:
		for p: Variant in rows:
			if p is Dictionary and int(p.get("purchase_state", 0)) == 1:
				var store_id := str(p.get("sku", ""))
				var sku := KrovoviStoreCatalog.sku_for_store_id(store_id)
				var token := str(p.get("purchase_token", ""))
				if not sku.is_empty() and not token.is_empty():
					purchase_completed.emit(sku, token, "google")
					restored.append(sku)
	restore_completed.emit(restored)


# ---------------------------------------------------------------------------
# Apple StoreKit / InAppStore (iOS)
# ---------------------------------------------------------------------------
func _init_ios_store() -> void:
	_ios = Engine.get_singleton("InAppStore")
	if _ios == null:
		return
	backend = "appstore"
	var ids: Array = []
	for sku: String in KrovoviStoreCatalog.SKU_ORDER:
		ids.append(str(KrovoviStoreCatalog.SKUS[sku].store_id))
	if _ios.has_method("request_product_info"):
		_ios.call("request_product_info", {"product_ids": ids})
	set_process(true)


func _process(_delta: float) -> void:
	if backend != "appstore" or _ios == null or not _ios.has_method("get_pending_event_count"):
		return
	while int(_ios.call("get_pending_event_count")) > 0:
		var ev: Variant = _ios.call("pop_pending_event")
		if not ev is Dictionary:
			continue
		var kind := str(ev.get("type", ""))
		if kind == "product_info" and str(ev.get("result", "")) == "ok":
			var ids: Array = ev.get("ids", [])
			var prices: Array = ev.get("localized_prices", [])
			for i in mini(ids.size(), prices.size()):
				var sku := KrovoviStoreCatalog.sku_for_store_id(str(ids[i]))
				if not sku.is_empty():
					localized_prices[sku] = str(prices[i])
			prices_updated.emit()
		elif kind == "purchase":
			var sku := KrovoviStoreCatalog.sku_for_store_id(str(ev.get("product_id", _pending_sku)))
			if str(ev.get("result", "")) == "ok":
				var receipt := str(ev.get("transaction_id", "apple_%d" % Time.get_ticks_usec()))
				if _ios.has_method("finish_transaction"):
					_ios.call("finish_transaction", str(ev.get("product_id", "")))
				purchase_completed.emit(sku, receipt, "apple")
			else:
				purchase_failed.emit(sku, str(ev.get("result", "cancelled")))
		elif kind == "restore":
			var restored: Array = []
			if str(ev.get("result", "")) == "ok":
				var sku := KrovoviStoreCatalog.sku_for_store_id(str(ev.get("product_id", "")))
				if not sku.is_empty():
					purchase_completed.emit(sku, "apple_restore_" + sku, "apple")
					restored.append(sku)
			restore_completed.emit(restored)


# ---------------------------------------------------------------------------
# Web Checkout Bridge (window.KrovoviBilling)
# ---------------------------------------------------------------------------
## Returns a browser global interface or null when it is not defined.
## JavaScriptBridge.get_interface() logs an engine error for unknown names,
## so probe with eval first; builds without the optional bridge stay quiet.
static func _js_interface(global_name: String) -> Variant:
	if not OS.has_feature("web"):
		return null
	var quoted := JSON.stringify(global_name)
	var expr := "typeof window[%s] !== 'undefined' && window[%s] !== null" % [quoted, quoted]
	var present: Variant = JavaScriptBridge.eval(expr, true)
	if not bool(present):
		return null
	return JavaScriptBridge.get_interface(global_name)


func _init_web_billing() -> bool:
	var bridge: Variant = _js_interface("KrovoviBilling")
	if bridge == null:
		return false
	backend = "web"
	_js_buy_cb = JavaScriptBridge.create_callback(_on_web_buy)
	_js_restore_cb = JavaScriptBridge.create_callback(_on_web_restore)
	_js_prices_cb = JavaScriptBridge.create_callback(_on_web_prices)
	if bridge.getPrices != null:
		bridge.getPrices(_js_prices_cb)
	return true


func _on_web_buy(args: Array) -> void:
	if args.is_empty():
		purchase_failed.emit(_pending_sku, "cancelled")
		return
	var payload: Variant = JSON.parse_string(str(args[0]))
	if payload is Dictionary and bool(payload.get("ok", false)):
		var sku := str(payload.get("sku", _pending_sku))
		var receipt := str(payload.get("receipt", "web_%s_%d" % [sku, Time.get_ticks_usec()]))
		purchase_completed.emit(sku, receipt, "web")
	else:
		var reason := str(payload.get("reason", "cancelled")) if payload is Dictionary else "cancelled"
		purchase_failed.emit(_pending_sku, reason)


func _on_web_restore(args: Array) -> void:
	var restored: Array = []
	if not args.is_empty():
		var parsed: Variant = JSON.parse_string(str(args[0]))
		if parsed is Array:
			for entry: Variant in parsed:
				if entry is Dictionary:
					var sku := str(entry.get("sku", ""))
					var receipt := str(entry.get("receipt", "web_restore_" + sku))
					if KrovoviStoreCatalog.SKUS.has(sku):
						purchase_completed.emit(sku, receipt, "web")
						restored.append(sku)
	restore_completed.emit(restored)


func _on_web_prices(args: Array) -> void:
	if args.is_empty():
		return
	var parsed: Variant = JSON.parse_string(str(args[0]))
	if parsed is Dictionary:
		for sku: Variant in parsed:
			if KrovoviStoreCatalog.SKUS.has(str(sku)):
				localized_prices[str(sku)] = str(parsed[sku])
		prices_updated.emit()
