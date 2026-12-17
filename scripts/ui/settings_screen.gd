class_name SettingsScreen
extends ModalOverlay
## Full-screen settings page: sound, haptics, language and the scene
## atmosphere. Opened from the gear on the home screen.

var _sound_caption: Label
var _look_caption: Label
var _atmo_chips: Dictionary = {}
var _footer: Label


func _init() -> void:
	_fullscreen = true
	_max_width = 620.0
	_pad_x = 28.0


func _build_content() -> void:
	content.add_theme_constant_override("separation", 10)
	add_header()
	_sound_caption = add_section()
	var panel := SettingsPanel.new()
	panel.setup(["music_on", "sfx_on", "haptics_on", "language"])
	content.add_child(panel)
	add_spacer(10)
	_look_caption = add_section()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	for id: String in CityStyle.ATMOSPHERES:
		var chip := SoftButton.new()
		chip.paper = true
		chip.kind = SoftButton.Kind.CHIP
		chip.font_size = 21
		chip.custom_minimum_size = Vector2(0, 54)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.pressed.connect(func() -> void:
			Save.set_value(Atmosphere.KEY, id)
			refresh_texts())
		row.add_child(chip)
		_atmo_chips[id] = chip
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(filler)
	_footer = add_subtitle("", 19, UiDraw.PAPER_MUTED)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action.connect(func(id: String) -> void:
		if id == "close":
			close())
	Loc.language_changed.connect(func(_l: String) -> void:
		if is_open():
			refresh_texts())


func show_settings() -> void:
	get_viewport().gui_release_focus()
	open()


func refresh_texts() -> void:
	if _footer == null:
		return
	set_header(Loc.t("settings.title"))
	_sound_caption.text = Loc.t("settings.sound").to_upper()
	_look_caption.text = Loc.t("settings.atmosphere").to_upper()
	var current := Atmosphere.current()
	for id: String in _atmo_chips:
		var chip: SoftButton = _atmo_chips[id]
		chip.text = Loc.t("atmosphere." + id)
		chip.kind = SoftButton.Kind.CHIP_ON if id == current else SoftButton.Kind.CHIP
	_footer.text = Loc.t("settings.footer")
	_queue_layout()
