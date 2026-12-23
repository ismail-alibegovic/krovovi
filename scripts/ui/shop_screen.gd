class_name ShopScreen
extends ModalOverlay
## Commercial storefront: Starter Pack, Remove Ads, Premium Bundles, Coin Packs,
## Free Rewarded Coins (Lucky Lantern), Restore Purchases & Privacy Settings.

var _heading: Label
var _balance: Label
var _status: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _free_btn: SoftButton
var _sku_buttons: Dictionary = {}
var _sku_descs: Dictionary = {}
var _sku_titles: Dictionary = {}
var _restore_btn: SoftButton
var _privacy_btn: SoftButton
var _back_btn: SoftButton
var _busy := false


func _init() -> void:
	_accent = Pal.AMBER
	_max_width = 640.0
	_pad_x = 30.0
	_pad_top = 42.0
	_pad_bottom = 26.0


func _build_content() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	content.add_child(header)
	_heading = Typo.label("", Typo.heading(), 38, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_heading)
	_balance = Typo.label("", Typo.ui_semibold(), 20, Pal.AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	header.add_child(_balance)

	_status = add_caption("", 18, Pal.AMBER)
	_status.hide()

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = 520.0
	content.add_child(_scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	_scroll.add_child(_list)

	# Lucky Lantern — Free Rewarded Coins card.
	var free_card := _make_card(Color(0.14, 0.19, 0.32, 0.85))
	var free_title := Typo.label("", Typo.heading_soft(), 24, Pal.AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	free_title.name = "FreeTitle"
	free_card.add_child(free_title)
	var free_desc := Typo.label("", Typo.ui_regular(), 18, Pal.with_alpha(Pal.CREAM, 0.84), HORIZONTAL_ALIGNMENT_LEFT)
	free_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	free_desc.name = "FreeDesc"
	free_card.add_child(free_desc)
	_free_btn = SoftButton.new()
	_free_btn.kind = SoftButton.Kind.PRIMARY
	_free_btn.font_size = 22
	_free_btn.custom_minimum_size = Vector2(0, 56)
	_free_btn.pressed.connect(_on_free_coins)
	free_card.add_child(_free_btn)
	_sku_titles["free_coins"] = free_title
	_sku_descs["free_coins"] = free_desc

	# Commercial IAP SKU cards.
	for sku: String in KrovoviStoreCatalog.SKU_ORDER:
		var def := KrovoviStoreCatalog.get_sku(sku)
		var featured := bool(def.get("featured", false))
		var tint := Color(0.24, 0.17, 0.22, 0.88) if featured else Color(0.06, 0.09, 0.16, 0.62)
		var card_box := _make_card(tint)
		card_box.name = "Card_" + sku
		var title_lbl := Typo.label("", Typo.heading_soft(), 24, Pal.AMBER if featured else Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card_box.add_child(title_lbl)
		var desc_lbl := Typo.label("", Typo.ui_regular(), 18, Pal.with_alpha(Pal.CREAM, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card_box.add_child(desc_lbl)
		var btn := SoftButton.new()
		btn.kind = SoftButton.Kind.PRIMARY if featured else SoftButton.Kind.SECONDARY
		btn.font_size = 22
		btn.custom_minimum_size = Vector2(0, 56)
		btn.pressed.connect(_on_buy.bind(sku))
		card_box.add_child(btn)
		_sku_titles[sku] = title_lbl
		_sku_descs[sku] = desc_lbl
		_sku_buttons[sku] = btn

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	content.add_child(footer)
	_restore_btn = SoftButton.new()
	_restore_btn.kind = SoftButton.Kind.GHOST
	_restore_btn.font_size = 20
	_restore_btn.custom_minimum_size = Vector2(0, 52)
	_restore_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restore_btn.pressed.connect(_on_restore)
	footer.add_child(_restore_btn)
	_privacy_btn = SoftButton.new()
	_privacy_btn.kind = SoftButton.Kind.GHOST
	_privacy_btn.font_size = 20
	_privacy_btn.custom_minimum_size = Vector2(0, 52)
	_privacy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_privacy_btn.pressed.connect(_on_privacy)
	footer.add_child(_privacy_btn)

	_back_btn = add_button("", SoftButton.Kind.SECONDARY, "close", 60.0, 24)
	action.connect(func(id: String) -> void:
		if id == "close":
			close()
	)
	Monetization.purchase_settled.connect(_on_purchase_settled)
	Monetization.restore_settled.connect(_on_restore_settled)
	Monetization.rewarded.connect(_on_rewarded)
	Monetization.changed.connect(refresh_texts)
	Collection.changed.connect(refresh_texts)


func _make_card(tint: Color) -> VBoxContainer:
	var holder := SoftInset.new()
	holder.tint = tint
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(holder)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 18
	box.offset_right = -18
	box.offset_top = 14
	box.offset_bottom = -14
	holder.add_child(box)
	box.minimum_size_changed.connect(func() -> void:
		holder.custom_minimum_size.y = box.get_combined_minimum_size().y + 28.0)
	holder.custom_minimum_size.y = 120.0
	holder.tree_entered.connect(func() -> void:
		holder.custom_minimum_size.y = box.get_combined_minimum_size().y + 28.0)
	box.set_meta("holder", holder)
	return box


func _layout_card() -> void:
	if is_instance_valid(_scroll):
		_scroll.custom_minimum_size.y = clampf(size.y - 310.0, 260.0, 600.0)
	super._layout_card()


func show_shop() -> void:
	get_viewport().gui_release_focus()
	_busy = false
	_status.text = ""
	_status.hide()
	open()


func _on_free_coins() -> void:
	if _busy:
		return
	if not Monetization.can_offer_reward("free_coins"):
		_set_status(Loc.t("shop.free_unavailable"))
		return
	_busy = true
	_set_status(Loc.t("shop.ad_opening"))
	if not Monetization.request_reward("free_coins:%d" % Time.get_ticks_msec(), "free_coins"):
		_busy = false
		_set_status(Loc.t("shop.free_unavailable"))
	refresh_texts()


func _on_buy(sku: String) -> void:
	if _busy:
		return
	if not Monetization.billing.is_available():
		_set_status(Loc.t("shop.store_not_ready"))
		return
	_busy = true
	_set_status(Loc.t("shop.processing"))
	refresh_texts()
	if not Monetization.purchase_sku(sku):
		_busy = false
		refresh_texts()


func _on_restore() -> void:
	if _busy:
		return
	_busy = true
	_set_status(Loc.t("shop.restoring"))
	refresh_texts()
	Monetization.restore_purchases()


func _on_privacy() -> void:
	if Monetization.open_privacy_options():
		_set_status(Loc.t("shop.privacy_opened"))
	else:
		_set_status(Loc.t("shop.privacy_note"))


func _on_purchase_settled(sku: String, ok: bool, reason: String) -> void:
	if not is_open():
		return
	_busy = false
	if ok:
		_set_status(Loc.t("shop.purchased", [Loc.t("shop.sku." + sku + ".name")]))
	elif reason == "already_owned":
		_set_status(Loc.t("shop.owned"))
	else:
		_set_status(Loc.t("shop.cancelled"))
	refresh_texts()


func _on_restore_settled(count: int) -> void:
	if not is_open():
		return
	_busy = false
	_set_status(Loc.t("shop.restored", [count]))
	refresh_texts()


func _on_rewarded(_ctx: String, placement: String, earned: bool, _reason: String) -> void:
	if not is_open() or placement != "free_coins":
		return
	_busy = false
	if earned:
		_set_status(Loc.t("shop.free_granted", [KrovoviStoreCatalog.FREE_COINS_REWARD]))
	else:
		_set_status(Loc.t("shop.free_unavailable"))
	refresh_texts()


func _set_status(msg: String) -> void:
	_status.text = msg
	_status.visible = not msg.is_empty()
	_queue_layout()


func refresh_texts() -> void:
	if _heading == null:
		return
	_heading.text = Loc.t("shop.title")
	_balance.text = Loc.t("collection.wallet", [Collection.balance()])
	var rem := Monetization.free_coins_remaining()
	var free_holder: Control = _sku_titles["free_coins"].get_parent().get_meta("holder") as Control
	var show_free := Monetization.mode != "off"
	if free_holder != null:
		free_holder.visible = show_free
	_sku_titles["free_coins"].text = Loc.t("shop.free_title", [KrovoviStoreCatalog.FREE_COINS_REWARD])
	_sku_descs["free_coins"].text = Loc.t("shop.free_desc", [rem, KrovoviStoreCatalog.FREE_COINS_DAILY_LIMIT])
	_free_btn.disabled = _busy or not Monetization.can_offer_reward("free_coins")
	_free_btn.text = Loc.t("shop.free_btn", [KrovoviStoreCatalog.FREE_COINS_REWARD]) if rem > 0 else Loc.t("shop.free_limit")

	for sku: String in KrovoviStoreCatalog.SKU_ORDER:
		var def := KrovoviStoreCatalog.get_sku(sku)
		var owned := KrovoviStoreCatalog.is_owned(sku, Collection.ledger)
		var badge_key := str(def.get("badge_key", ""))
		var title := Loc.t("shop.sku." + sku + ".name")
		if not badge_key.is_empty():
			title += "  ·  " + Loc.t(badge_key)
		_sku_titles[sku].text = title
		_sku_descs[sku].text = Loc.t("shop.sku." + sku + ".desc")
		var btn: SoftButton = _sku_buttons[sku]
		btn.disabled = _busy or owned
		var price := Monetization.billing.display_price(sku)
		btn.text = Loc.t("shop.owned") if owned else Loc.t("shop.buy_btn", [price])
		if owned:
			btn.kind = SoftButton.Kind.SUBTLE
			btn.lead_icon = "check"
		elif bool(def.get("featured", false)):
			btn.kind = SoftButton.Kind.PRIMARY
			btn.lead_icon = ""
		else:
			btn.kind = SoftButton.Kind.SECONDARY
			btn.lead_icon = ""

	_restore_btn.text = Loc.t("shop.restore")
	_restore_btn.disabled = _busy
	_privacy_btn.text = Loc.t("shop.privacy")
	_back_btn.text = Loc.t("collection.back")
	_queue_layout()
