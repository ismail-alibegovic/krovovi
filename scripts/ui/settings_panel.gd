class_name SettingsPanel
extends VBoxContainer
## Compact rows that toggle music, sound effects, haptics and language. Shared
## by the main menu (music, effects, language) and the pause menu (which also
## offers haptics where the platform supports vibration).

var keys: Array[String] = []

var _rows: Dictionary = {}
var _label_font: Font


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	_label_font = Typo.ui_medium()
	_build_rows()
	Save.setting_changed.connect(_on_setting_changed)
	Loc.language_changed.connect(_on_language_changed)
	refresh()


func setup(p_keys: Array[String]) -> void:
	keys = p_keys
	if is_inside_tree():
		_build_rows()
		refresh()


func _build_rows() -> void:
	for c in get_children():
		c.queue_free()
	_rows.clear()
	for key in keys:
		if key == "haptics_on" and not Audio.haptics_supported():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.custom_minimum_size = Vector2(0, 54)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl.add_theme_font_override("font", _label_font)
		lbl.add_theme_font_size_override("font_size", 25)
		lbl.add_theme_color_override("font_color", Pal.with_alpha(Pal.CREAM, 0.9))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)
		var btn := SoftButton.new()
		btn.kind = SoftButton.Kind.OFF
		btn.font_size = 20
		btn.custom_minimum_size = Vector2(146, 46)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(_on_toggle.bind(key))
		row.add_child(btn)
		add_child(row)
		_rows[key] = {"label": lbl, "button": btn}


func _label_key(key: String) -> String:
	match key:
		"music_on":
			return "menu.music"
		"sfx_on":
			return "menu.effects"
		"haptics_on":
			return "pause.haptics"
		"reduced_motion":
			return "settings.reduced_motion"
		"v2_charge_guide":
			return "v2.settings.charge_guide"
		"language":
			return "menu.language"
	return key


func refresh() -> void:
	for key in _rows.keys():
		var row: Dictionary = _rows[key]
		var lbl: Label = row["label"]
		var btn: SoftButton = row["button"]
		lbl.text = Loc.t(_label_key(key))
		if key == "language":
			btn.text = Loc.t("lang." + Loc.language)
			btn.kind = SoftButton.Kind.SECONDARY
			btn.tooltip_text = Loc.t("a11y.language")
		else:
			var on := bool(Save.get_value(key))
			btn.text = Loc.t("common.on") if on else Loc.t("common.off")
			btn.kind = SoftButton.Kind.ON if on else SoftButton.Kind.OFF
			match key:
				"music_on":
					btn.tooltip_text = Loc.t("a11y.music")
				"sfx_on":
					btn.tooltip_text = Loc.t("a11y.effects")
				"haptics_on":
					btn.tooltip_text = Loc.t("a11y.haptics")
				"reduced_motion":
					btn.tooltip_text = Loc.t("a11y.reduced_motion")
				"v2_charge_guide":
					btn.tooltip_text = Loc.t("v2.a11y.charge_guide")


func _on_toggle(key: String) -> void:
	if key == "language":
		Loc.toggle_language()
		return
	Save.set_value(key, not bool(Save.get_value(key)))
	refresh()


func _on_setting_changed(_key: String, _value: Variant) -> void:
	refresh()


func _on_language_changed(_lang: String) -> void:
	refresh()
