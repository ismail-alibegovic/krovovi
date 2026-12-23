class_name SettingsScreen
extends ModalOverlay
## Dedicated settings overlay for audio, haptics, reduced motion, and language.
## Accessible from both the main menu and the compact pause menu.

var _title: Label
var _subtitle: Label
var _panel: SettingsPanel
var _close_btn: SoftButton


func _init() -> void:
	_accent = UiTokens.ACCENT_SUNSET
	_max_width = 520.0
	_pad_x = 34.0
	_pad_top = 42.0
	_pad_bottom = 28.0


func _build_content() -> void:
	add_spacer(6)
	_title = add_title("Settings", 48, UiTokens.INK_IVORY)
	_subtitle = add_subtitle("", 20, UiTokens.INK_SECONDARY)
	add_spacer(6)
	var box := add_inset(Color(0.05, 0.08, 0.14, 0.48))
	_panel = SettingsPanel.new()
	_panel.setup(["music_on", "sfx_on", "haptics_on", "reduced_motion", "v2_charge_guide", "language"])
	box.add_child(_panel)
	add_spacer(10)
	_close_btn = add_button("", SoftButton.Kind.SECONDARY, "close", 66.0, 25)
	action.connect(func(id: String) -> void:
		if id == "close":
			close()
	)
	Loc.language_changed.connect(func(_l: String) -> void:
		if _title != null:
			refresh_texts()
	)


func show_settings() -> void:
	get_viewport().gui_release_focus()
	open()


func refresh_texts() -> void:
	if _title == null:
		return
	_title.text = Loc.t("settings.title")
	_subtitle.text = Loc.t("settings.subtitle")
	_close_btn.text = Loc.t("collection.back")
	_close_btn.tooltip_text = Loc.t("collection.back")
	if _panel != null:
		_panel.refresh()
	_queue_layout()
