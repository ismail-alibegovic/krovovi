class_name PauseMenu
extends ModalOverlay
## Pause card: resume, restart, main menu and the four settings.

var _title: Label
var _subtitle: Label
var _resume_btn: SoftButton
var _restart_btn: SoftButton
var _menu_btn: SoftButton
var _settings: SettingsPanel


func _init() -> void:
	_accent = Pal.AMBER
	_max_width = 520.0


func _build_content() -> void:
	add_spacer(10)
	_title = add_title("Paused", 62)
	_subtitle = add_subtitle("Take a breath. The city waits.", 24)
	add_spacer(8)
	_resume_btn = add_button("Resume", SoftButton.Kind.PRIMARY, "resume", 84.0, 31, "ui_confirm")
	_restart_btn = add_button("Restart", SoftButton.Kind.SECONDARY, "restart", 78.0, 28)
	_menu_btn = add_button("Main menu", SoftButton.Kind.GHOST, "menu", 68.0, 27)
	_resume_btn.icon_name = "play"
	_restart_btn.icon_name = "restart"
	_menu_btn.icon_name = "home"
	add_spacer(4)
	add_separator()
	var box := add_inset(Color(0.05, 0.07, 0.13, 0.42))
	_settings = SettingsPanel.new()
	_settings.setup(["music_on", "sfx_on", "haptics_on", "language"])
	box.add_child(_settings)
	add_spacer(6)


func refresh_texts() -> void:
	_title.text = Loc.t("pause.title")
	_subtitle.text = Loc.t("pause.subtitle")
	_resume_btn.text = Loc.t("pause.resume")
	_resume_btn.tooltip_text = Loc.t("a11y.resume")
	_restart_btn.text = Loc.t("pause.restart")
	_restart_btn.tooltip_text = Loc.t("a11y.restart")
	_menu_btn.text = Loc.t("pause.menu")
	_menu_btn.tooltip_text = Loc.t("a11y.menu")
	_layout_card.call_deferred()


func focus_default() -> void:
	if _resume_btn != null and is_inside_tree():
		pass
