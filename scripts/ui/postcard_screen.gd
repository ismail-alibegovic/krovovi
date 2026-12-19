class_name PostcardScreen
extends ModalOverlay
## Shows one collectible postcard: the painted picture, its greeting and the
## letter on the back. Used for the reveal after the chapter milestone and
## when reading a postcard from the travel journal.

var postcard_id := "sarajevo_letter"
var _art: PostcardArt
var _title: Label
var _letter: Label
var _from: Label
var _keep: SoftButton
var _t := 0.0


func _init() -> void:
	_accent = Pal.AMBER
	_max_width = 600.0
	_pad_x = 30.0
	_pad_top = 32.0
	_pad_bottom = 26.0


func _build_content() -> void:
	_art = PostcardArt.new()
	_art.custom_minimum_size = Vector2(0, 300)
	content.add_child(_art)
	add_spacer(6)
	_title = add_title("", 40, Pal.CREAM)
	_title.add_theme_font_override("font", Typo.heading_soft())
	_letter = add_subtitle("", 22, Pal.CREAM)
	_from = add_caption("", 19, Pal.with_alpha(Pal.AMBER, 0.9))
	add_spacer(6)
	_keep = add_button("", SoftButton.Kind.PRIMARY, "close", 70.0, 26, "ui_confirm")
	action.connect(func(id: String) -> void:
		if id == "close":
			close())


func _layout_card() -> void:
	if is_instance_valid(_art):
		_art.custom_minimum_size.y = 220.0 if size.y < 1060.0 else 300.0
	super._layout_card()


func show_postcard(id: String, first_time: bool = false) -> void:
	postcard_id = id
	_art.postcard_id = id
	_art.refresh_costume()
	_keep.text = Loc.t("postcard.keep" if first_time else "journal.close")
	get_viewport().gui_release_focus()
	open()


func refresh_texts() -> void:
	var card: Dictionary = JourneyCatalog.POSTCARDS.get(postcard_id, {})
	if card.is_empty() or _title == null:
		return
	_title.text = Loc.t(card.title)
	_letter.text = Loc.t(card.letter)
	_from.text = Loc.t(card.from)
	_queue_layout()


func _process(delta: float) -> void:
	super._process(delta)
	if is_open():
		_t += delta


func _draw() -> void:
	super._draw()
	if not is_open() or card == null:
		return
	var r := card.get_global_rect()
	for i in 7:
		var x := r.position.x + r.size.x * fposmod(float(i) * 0.29 + 0.07, 1.0)
		var y := r.position.y - 14.0 + sin(_t * 1.4 + float(i)) * 6.0 + (r.size.y + 28.0) * float(i % 2)
		var tw := 0.45 + 0.55 * absf(sin(_t * 1.9 + float(i) * 1.3))
		UiDraw.sparkle(self, Vector2(x, y), 7.0 * tw * _appear, Pal.with_alpha(Pal.AMBER, 0.7 * tw * _appear))
