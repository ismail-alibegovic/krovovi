class_name InputController
extends Node
## Collects the single game input from touch, mouse and the Space key and turns
## it into press / release / cancel signals.
##
## Only one pointer is tracked at a time. A second finger is ignored, a lifted
## or cancelled touch is always reported for the tracked pointer, and duplicate
## mouse events synthesised after a touch are dropped. It listens through
## _unhandled_input so UI controls (pause button, menus) consume their own
## presses first and can never start a charge.

signal pressed
signal released
signal cancelled
signal dragged(offset: Vector2)
var _anchor := Vector2.ZERO

var _kind: String = ""      # "", "touch", "mouse" or "key"
var _pointer_id: int = -1
var _last_touch_ms: int = -100000
var _enabled: bool = true
var events_handled: int = 0


func _ready() -> void:
	set_process_unhandled_input(true)


func set_enabled(v: bool) -> void:
	_enabled = v
	if not v:
		force_release()


func is_held() -> bool:
	return _kind != ""


func held_kind() -> String:
	return _kind


## Forgets the current pointer without emitting a release.
func force_release() -> void:
	_kind = ""
	_pointer_id = -1


func _unhandled_input(event: InputEvent) -> void:
	if not _enabled:
		return
	if event is InputEventScreenDrag and _kind == "touch" and event.index == _pointer_id:
		dragged.emit(event.position-_anchor)
	elif event is InputEventMouseMotion and _kind == "mouse":
		dragged.emit(event.position-_anchor)
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_last_touch_ms = Time.get_ticks_msec()
		if touch.pressed:
			if _kind == "":
				_kind = "touch"
				_anchor = touch.position
				_pointer_id = touch.index
				events_handled += 1
				_emit_press()
		elif _kind == "touch" and touch.index == _pointer_id:
			if not touch.canceled: dragged.emit(touch.position-_anchor)
			_kind = ""
			_pointer_id = -1
			if touch.canceled:
				events_handled += 1
				_emit_cancel()
			else:
				events_handled += 1
				_emit_release()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		# Browsers may synthesise a mouse event right after a touch; ignore it.
		if Time.get_ticks_msec() - _last_touch_ms < 650:
			return
		if mb.pressed:
			if _kind == "":
				_kind = "mouse"
				_anchor = mb.position
				_pointer_id = 0
				events_handled += 1
				_emit_press()
		elif _kind == "mouse":
			dragged.emit(mb.position-_anchor)
			_kind = ""
			_pointer_id = -1
			events_handled += 1
			_emit_release()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.echo:
			return
		if key.keycode == KEY_SPACE or key.physical_keycode == KEY_SPACE:
			if key.pressed:
				if _kind == "":
					_kind = "key"
					_pointer_id = 0
					events_handled += 1
					_emit_press()
			elif _kind == "key":
				_kind = ""
				_pointer_id = -1
				events_handled += 1
				_emit_release()


func _emit_press() -> void:
	pressed.emit()


func _emit_release() -> void:
	released.emit()


func _emit_cancel() -> void:
	cancelled.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if _kind != "":
			_kind = ""
			_pointer_id = -1
			_emit_cancel()
