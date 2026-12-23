class_name PauseMenu
extends ModalOverlay
## Compact, atmospheric pause overlay: preserves the frozen twilight city around
## the card and presents clear hierarchy (Resume, Restart, Settings, Main menu).

var _title: Label
var _subtitle: Label
var _resume_btn: SoftButton
var _restart_btn: SoftButton
var _settings_btn: SoftButton
var _menu_btn: SoftButton


func _init() -> void:
	_accent = UiTokens.ACCENT_SUNSET
	_max_width = 436.0
	_pad_x = 32.0
	_pad_top = 40.0
	_pad_bottom = 26.0


func _build_content() -> void:
	add_spacer(4)
	_title = add_title("Paused", 52, UiTokens.INK_IVORY)
	_subtitle = add_subtitle("Take a breath. The city waits.", 21, UiTokens.INK_SECONDARY)
	add_spacer(10)
	_resume_btn = add_button("Resume", SoftButton.Kind.PRIMARY, "resume", 78.0, 29, "ui_confirm")
	_resume_btn.lead_icon = "play"
	_restart_btn = add_button("Restart", SoftButton.Kind.SECONDARY, "restart", 68.0, 25)
	_restart_btn.lead_icon = "refresh"
	_settings_btn = add_button("Settings", SoftButton.Kind.SUBTLE, "settings", 62.0, 23)
	_settings_btn.lead_icon = "settings"
	add_spacer(4)
	add_separator(0.12)
	_menu_btn = add_button("Main menu", SoftButton.Kind.GHOST, "menu", 56.0, 23)
	add_spacer(2)


func refresh_texts() -> void:
	_title.text = Loc.t("pause.title")
	_subtitle.text = Loc.t("pause.subtitle")
	_resume_btn.text = Loc.t("pause.resume")
	_resume_btn.tooltip_text = Loc.t("a11y.resume")
	_restart_btn.text = Loc.t("pause.restart")
	_restart_btn.tooltip_text = Loc.t("a11y.restart")
	_settings_btn.text = Loc.t("pause.settings")
	_settings_btn.tooltip_text = Loc.t("a11y.settings")
	_menu_btn.text = Loc.t("pause.menu")
	_menu_btn.tooltip_text = Loc.t("a11y.menu")
	_layout_card.call_deferred()


func focus_default() -> void:
	if _resume_btn != null and is_inside_tree():
		pass
