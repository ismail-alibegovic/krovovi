class_name MonetizationScreen
extends ModalOverlay
## Preview only. Share no ad identifiers and never open a store.
signal selected(slot: String)
var _title: Label
var _wallet: Label
var _selection: Label
var _reward_heading: Label
var _product_heading: Label
var _status: Label
var _buttons: Dictionary = {}
var _product := ""
var _pending := false

func _init() -> void:
	_max_width = 620.0
	_pad_top = 52.0
	_pad_bottom = 28.0


func _build_content() -> void:
	add_caption(Loc.t("ads.lab.badge"), 17)
	_title = add_title(Loc.t("ads.lab.title"), 42, Pal.CREAM)
	add_subtitle(Loc.t("ads.lab.explain"), 21)
	_wallet = add_caption("")
	_reward_heading = add_caption(Loc.t("ads.lab.rewards_heading"), 17, Pal.CREAM)
	for slot: String in ["double", "challenge", "cosmetic"]:
		_buttons[slot] = add_button("", SoftButton.Kind.SECONDARY, slot, 57.0, 23)
	_product_heading = add_caption(Loc.t("ads.lab.products_heading"), 17, Pal.CREAM)
	for slot: String in ["remove_interstitial", "cosmetic_pack", "city_pack", "theme_pack"]:
		_buttons[slot] = add_button("", SoftButton.Kind.SECONDARY, slot, 57.0, 23)
	_selection = add_subtitle("", 24, Pal.CREAM)
	_buttons["confirm"] = add_button("", SoftButton.Kind.PRIMARY, "confirm", 66.0, 24)
	_buttons["restore"] = add_button("", SoftButton.Kind.GHOST, "restore", 54.0, 22)
	_status = add_subtitle("", 19, Pal.AMBER)
	_buttons["back"] = add_button("", SoftButton.Kind.SECONDARY, "back", 56.0, 23)
	action.connect(_choose)

func present() -> void:
	_product = ""
	_pending = false
	_status.text = ""
	refresh()
	open()

func refresh() -> void:
	var wallet := Monetization.offers
	var show_list := _product.is_empty()
	var show_reward := false
	_wallet.text = Loc.t("ads.lab.wallet", [wallet.coins]) + ("  ·  " + Loc.t("ads.lab.scarf") if wallet.wardrobe else "")
	for slot: String in ["double", "challenge", "cosmetic"]:
		var button: SoftButton = _buttons[slot]
		button.visible = _product.is_empty() and slot in Monetization.round_offers and not wallet.earned.has(Monetization.round_key + ":" + slot) and not (slot == "cosmetic" and wallet.wardrobe)
		show_reward = show_reward or button.visible
		button.disabled = _pending or not Monetization.offer_allowed(slot)
		button.text = Loc.t("ads.lab." + slot, [Monetization.base_coins] if slot == "double" else [])
	for id: String in KrovoviTestEntitlements.PRODUCTS:
		var product_button: SoftButton = _buttons[id]
		product_button.visible = _product.is_empty()
		product_button.disabled = _pending or wallet.owns(id)
		product_button.text = Loc.t("ads.lab." + id) + "  ·  " + (Loc.t("ads.lab.owned") if wallet.owns(id) else KrovoviTestEntitlements.PRODUCTS[id])
	_reward_heading.visible = show_reward
	_product_heading.visible = show_list
	_selection.visible = not show_list
	_selection.text = "" if show_list else Loc.t("ads.lab." + _product) + "  ·  " + KrovoviTestEntitlements.PRODUCTS[_product]
	_buttons["confirm"].visible = not show_list
	_buttons["confirm"].disabled = _pending
	_buttons["confirm"].text = Loc.t("ads.lab.confirm")
	_buttons["restore"].visible = _product.is_empty()
	_buttons["restore"].disabled = _pending
	_buttons["restore"].text = Loc.t("ads.lab.restore")
	_buttons["back"].text = Loc.t("ads.lab.back")
	_status.visible = not _status.text.is_empty()
	_queue_layout()

func feedback(key: String, pending: bool = false) -> void:
	_status.text = Loc.t(key)
	_pending = pending
	refresh()

func _choose(slot: String) -> void:
	if slot == "back":
		Monetization.cancel()
		if not _product.is_empty():
			_product = ""
			_status.text = ""
			refresh()
		else:
			close_immediately()
	elif _pending:
		return
	elif slot == "restore":
		_status.text = Loc.t("ads.lab.restored", [Monetization.offers.restore().size()])
		refresh()
	elif KrovoviTestEntitlements.PRODUCTS.has(slot):
		_product = slot
		feedback("ads.lab.confirm_hint")
	elif slot == "confirm" and not _product.is_empty():
		var ok := Monetization.simulate_purchase(_product)
		_product = ""
		feedback("ads.lab.purchased" if ok else "ads.unavailable")
	else:
		selected.emit(slot)
