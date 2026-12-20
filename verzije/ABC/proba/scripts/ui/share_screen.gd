class_name ShareScreen
extends ModalOverlay

var _result := {}
var _preview: TextureRect
var _format: SoftButton
var _save: SoftButton
var _copy: SoftButton
var _back: SoftButton
var _hint: Label
var _square := false
var _viewport: SubViewport
var _image: Image
var _revision := 0


func _init() -> void:
	_max_width = 518
	_pad_top = 32
	_pad_bottom = 22


func _build_content() -> void:
	_preview = TextureRect.new()
	_preview.custom_minimum_size.y = 570
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_preview)
	_hint = add_subtitle("", 18)
	_format = add_button("", SoftButton.Kind.SECONDARY, "format", 55, 22)
	_save = add_button("", SoftButton.Kind.PRIMARY, "save", 65, 24)
	_copy = add_button("", SoftButton.Kind.SECONDARY, "copy", 55, 22)
	_back = add_button("", SoftButton.Kind.SECONDARY, "back", 55, 22)
	action.connect(_action)


func show_card(result: Dictionary) -> void:
	get_viewport().gui_release_focus()
	_result = result.duplicate(true)
	_square = false
	_hint.text = Loc.t("share.local")
	open()
	_render()


func refresh_texts() -> void:
	_format.text = Loc.t("share.switch_story" if _square else "share.switch_square")
	_copy.text = Loc.t("share.code")
	_copy.visible = _result.has("seed")
	_save.text = Loc.t("share.export")
	_back.text = Loc.t("collection.back")


func _action(id: String) -> void:
	match id:
		"format":
			_square = not _square
			refresh_texts()
			_render()
		"save":
			var tag := "Krovovi-" + ("Square" if _square else "Story")
			var invite := ChallengeRules.friend_code(int(_result.seed)) if _result.has("seed") else "KROVOVI"
			_hint.text = Loc.t(ShareBridge.save_or_share(_image, tag, invite))
		"copy":
			var code := ChallengeRules.friend_code(int(_result.get("seed", 0)))
			DisplayServer.clipboard_set(code)
			_hint.text = Loc.t("share.copied", [code])
		"back":
			close_immediately()
			_clear_render()


func _clear_render() -> void:
	_revision += 1
	_preview.texture = null
	if is_instance_valid(_viewport):
		_viewport.queue_free()
	_viewport = null
	_image = null


func _render() -> void:
	_clear_render()
	_save.disabled = true
	if DisplayServer.get_name() == "headless":
		return
	var revision := _revision
	_viewport = SubViewport.new()
	var dimensions := Vector2i(1080, 1080 if _square else 1920)
	_viewport.size = dimensions
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	var poster := SharePoster.new()
	_viewport.add_child(poster)
	poster.build(_result, dimensions)
	await RenderingServer.frame_post_draw
	if revision != _revision or not is_instance_valid(_viewport):
		return
	_image = _viewport.get_texture().get_image()
	if _image == null or _image.is_empty():
		return
	_preview.texture = ImageTexture.create_from_image(_image)
	_save.disabled = false
