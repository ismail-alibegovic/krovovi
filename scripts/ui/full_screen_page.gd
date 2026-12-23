class_name FullScreenPage
extends Control
## Base for the dedicated full-screen Journey pages (map, travel journal,
## postcard). Unlike ModalOverlay there is no floating card: the page owns
## the whole screen, eases in with a short rise and fade, and keeps its
## content inside the device safe area that Main hands it.

signal closed

## Device safe-area margins in design pixels (set by Main._layout).
var safe_top := 52.0
var safe_bottom := 36.0
var _appear := 0.0
var _appear_target := 0.0
var _is_open := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()
	resized.connect(_layout)


## Override: create child controls.
func _build() -> void:
	pass


## Override: position children for the current size and safe area.
func _layout() -> void:
	pass


## Override: refresh localized text and state before showing.
func refresh_texts() -> void:
	pass


func open() -> void:
	refresh_texts()
	_is_open = true
	_appear_target = 1.0
	visible = true
	_layout()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_appear_target = 0.0
	_release_focus()
	closed.emit()


func close_immediately() -> void:
	_release_focus()
	var was_open := _is_open
	_is_open = false
	_appear = 0.0
	_appear_target = 0.0
	visible = false
	if was_open:
		closed.emit()


func is_open() -> bool:
	return _is_open


## 0..1 eased appearance, for subclasses that stagger their content.
func appear() -> float:
	return 1.0 - pow(1.0 - _appear, 3.0)


func _release_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		f.release_focus()


func _process(delta: float) -> void:
	if not visible:
		return
	var instant := UiTokens.reduced_motion()
	_appear = _appear_target if instant else move_toward(_appear, _appear_target, delta * 4.8)
	if _appear_target <= 0.0 and _appear <= 0.001:
		visible = false
		return
	modulate.a = clampf(_appear * 1.35, 0.0, 1.0)
	_animate(delta)


## Override for per-frame animation while visible.
func _animate(_delta: float) -> void:
	pass

