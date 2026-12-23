class_name PostcardScreen
extends FullScreenPage
## Presents one collectible postcard on its own page. On the first reveal
## the sealed envelope opens and the card rises into view with a soft chime;
## from the journal it simply appears. Tap the card (or "Turn over") to read
## the handwritten letter on the back.

var postcard_id := "sarajevo_letter"
var _view: PostcardView
var _caption: Label
var _title: Label
var _hint: Label
var _turn: SoftButton
var _keep: SoftButton
var _reveal := 1.0
var _first := false
var _t := 0.0


func _build() -> void:
	_caption = Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 3.0), 17, Pal.AMBER)
	add_child(_caption)
	_title = Typo.label("", Typo.heading_soft(), 40, Pal.CREAM)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_title)
	_view = PostcardView.new()
	_view.name = "Postcard"
	add_child(_view)
	_hint = Typo.label("", Typo.hand(500.0), 26, Pal.with_alpha(Pal.CREAM, 0.72))
	add_child(_hint)
	_turn = SoftButton.new()
	_turn.name = "TurnOver"
	_turn.kind = SoftButton.Kind.SECONDARY
	_turn.font_size = 24
	_turn.pressed.connect(turn_over)
	add_child(_turn)
	_keep = SoftButton.new()
	_keep.name = "Keep"
	_keep.font_size = 26
	_keep.sound = "ui_confirm"
	_keep.pressed.connect(close)
	add_child(_keep)
	_view.flipped.connect(func(_b: bool) -> void:
		Audio.play_sfx("ui_click", 0.04, -4.0)
		refresh_texts())


func _layout() -> void:
	if _view == null or size.x < 10.0:
		return
	var w := size.x
	var cw := minf(w - 56.0, 680.0)
	var ch := cw / 1.5
	var free := size.y - safe_top - safe_bottom
	var top := safe_top + maxf(20.0, (free - (ch + 380.0)) * 0.4)
	_caption.position = Vector2(0, top)
	_caption.size = Vector2(w, 24)
	_title.position = Vector2(30, top + 28.0)
	_title.size = Vector2(w - 60.0, 52)
	var rise := (1.0 - ease(_reveal, 0.35)) * 220.0
	_view.size = Vector2(cw, ch)
	_view.position = Vector2((w - cw) * 0.5, top + 104.0 + rise)
	_view.rotation = deg_to_rad(-1.6) * _reveal
	_hint.position = Vector2(0, top + 104.0 + ch + 22.0)
	_hint.size = Vector2(w, 34)
	var bw := minf(w - 80.0, 520.0)
	_turn.position = Vector2((w - bw) * 0.5, _hint.position.y + 52.0)
	_turn.size = Vector2(bw, 66)
	_keep.position = Vector2((w - bw) * 0.5, _turn.position.y + 78.0)
	_keep.size = Vector2(bw, 78)


func show_postcard(id: String, first_time: bool = false) -> void:
	postcard_id = id
	_first = first_time
	_view.set_postcard(JourneyCatalog.postcard(id))
	_view.set_face(false)
	_view.sealed = first_time
	_reveal = 0.0 if first_time else 1.0
	get_viewport().gui_release_focus()
	open()


## Turns the card over; during the envelope reveal it first finishes the
## reveal so a tap is never ignored.
func turn_over() -> void:
	if _reveal < 1.0:
		_reveal = 1.0
		_view.sealed = false
		_layout()
	_view.flip()


func refresh_texts() -> void:
	var def := JourneyCatalog.postcard(postcard_id)
	if def == null or _title == null:
		return
	_view.refresh()
	_caption.text = Loc.t("postcard.caption", [Loc.t("journey.chapter." + def.city)]).to_upper()
	_title.text = Loc.t(def.title_key)
	_hint.text = Loc.t("postcard.hint_back" if _view.show_back else "postcard.hint_front")
	_turn.text = Loc.t("postcard.turn_front" if _view.show_back else "postcard.turn_back")
	_keep.text = Loc.t("postcard.keep" if _first else "journal.close")


func _animate(delta: float) -> void:
	var reduced := UiTokens.reduced_motion()
	if not reduced:
		_t += delta
	if _reveal < 1.0:
		var was := _reveal
		_reveal = 1.0 if reduced else minf(1.0, _reveal + delta / 1.1)
		if was < 0.3 and _reveal >= 0.3:
			_view.sealed = false
			Audio.play_sfx("new_best", 0.0, -8.0)
			Audio.haptic("perfect")
		_layout()
	if not reduced or _reveal < 1.0:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var tap := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		tap = true
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
		pos = (event as InputEventScreenTouch).position
	if tap and _view.get_rect().has_point(pos):
		turn_over()
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTokens.BG_MIDNIGHT)
	if _view != null:
		var c := _view.position + _view.size * 0.5
		UiTokens.draw_radial_fan(self, c, size.x * 0.72, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.14), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.0), 1e9, 36)
		if not UiTokens.reduced_motion():
			for i in 6:
				var x := size.x * fposmod(float(i) * 0.31 + 0.12, 1.0)
				var y := c.y + (float(i % 3) - 1.0) * _view.size.y * 0.85 + sin(_t * 1.3 + float(i)) * 6.0
				var tw := 0.45 + 0.55 * absf(sin(_t * 1.7 + float(i) * 1.3))
				UiDraw.sparkle(self, Vector2(x, y), 6.0 * tw, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.55 * tw * appear()))
