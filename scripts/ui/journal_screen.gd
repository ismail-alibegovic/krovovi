class_name JournalScreen
extends ModalOverlay
## Travel journal: one page per visited city with a stamp for every level,
## the star tally and the city's collectible postcards. The foundation for
## Istanbul and Paris pages; their chapters are listed as still ahead.

signal open_postcard(id: String)

var city := "sarajevo"
var _title: Label
var _city: Label
var _stamps: StampRow
var _levels: Label
var _stars: Label
var _cards_caption: Label
var _art: PostcardArt
var _sealed_note: Label
var _open_btn: SoftButton
var _ahead: Label
var _close_btn: SoftButton
var _postcard_id := "sarajevo_letter"


func _init() -> void:
	_max_width = 600.0
	_pad_x = 32.0
	_pad_top = 40.0
	_pad_bottom = 26.0


func _build_content() -> void:
	_title = add_title("", 46, Pal.CREAM)
	var page := add_inset(Color(0.05, 0.07, 0.13, 0.42))
	_city = Typo.label("", Typo.heading_soft(), 34, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	page.add_child(_city)
	_stamps = StampRow.new()
	_stamps.custom_minimum_size = Vector2(0, 92)
	page.add_child(_stamps)
	var tally := HBoxContainer.new()
	page.add_child(tally)
	_levels = Typo.label("", Typo.ui_medium(), 20, Pal.with_alpha(Pal.CREAM, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	_levels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tally.add_child(_levels)
	_stars = Typo.label("", Typo.ui_medium(), 20, Pal.AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	tally.add_child(_stars)
	add_spacer(4)
	_cards_caption = add_caption("", 18, Pal.with_alpha(Pal.CREAM, 0.58))
	_art = PostcardArt.new()
	_art.custom_minimum_size = Vector2(0, 210)
	content.add_child(_art)
	_sealed_note = add_subtitle("", 20, Pal.CREAM)
	_open_btn = add_button("", SoftButton.Kind.PRIMARY, "open", 66.0, 25, "ui_confirm")
	_ahead = add_subtitle("", 19, Pal.LAVENDER)
	_close_btn = add_button("", SoftButton.Kind.GHOST, "close", 58.0, 24)
	action.connect(_handle)


func _layout_card() -> void:
	if is_instance_valid(_art):
		_art.custom_minimum_size.y = 150.0 if size.y < 1060.0 else 210.0
	super._layout_card()


func show_journal() -> void:
	get_viewport().gui_release_focus()
	open()


func _handle(id: String) -> void:
	match id:
		"open":
			if JourneyBook.has_postcard(Collection.journey(), _postcard_id):
				open_postcard.emit(_postcard_id)
		"close":
			close()


func refresh_texts() -> void:
	if _title == null:
		return
	var journey := Collection.journey()
	var ch := JourneyCatalog.chapter(city)
	_title.text = Loc.t("journal.title")
	_city.text = Loc.t(ch.title_key) if ch != null else city.capitalize()
	var stamps: Array[int] = []
	var cleared := 0
	if ch != null:
		for level in ch.levels:
			var level_id := String(level.id)
			stamps.append(JourneyBook.stars(journey, level_id) if JourneyBook.is_cleared(journey, level_id) else -1)
			if JourneyBook.is_cleared(journey, level_id):
				cleared += 1
	_stamps.stamps = stamps
	_stamps.queue_redraw()
	_levels.text = Loc.t("journal.levels", [cleared, ch.level_count() if ch != null else 0])
	_stars.text = Loc.t("journal.stars", [JourneyBook.chapter_stars(journey, ch), ch.max_stars() if ch != null else 0])
	_cards_caption.text = Loc.t("journal.postcards")
	var owned := JourneyBook.has_postcard(journey, _postcard_id)
	_art.sealed = not owned
	_art.refresh_costume()
	_sealed_note.text = Loc.t("journal.sealed")
	_sealed_note.visible = not owned
	_open_btn.text = Loc.t("journal.open")
	_open_btn.visible = owned
	_ahead.text = Loc.t("journey.city_soon_note")
	_close_btn.text = Loc.t("journal.close")
	_queue_layout()


## A row of round passport stamps, one per level: number and stars when the
## level is cleared, a faint dashed ring when it is still ahead.
class StampRow:
	extends Control
	## Stars per level, or -1 when not cleared yet.
	var stamps: Array[int] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var n := stamps.size()
		if n == 0:
			return
		var r := minf(size.y * 0.36, size.x / float(n) * 0.36)
		if r < 8.0:
			return # not laid out yet
		var font: Font = Typo.heading()
		for i in n:
			var c := Vector2(size.x * (float(i) + 0.5) / float(n), size.y * 0.44)
			var tilt := (float(i % 3) - 1.0) * 0.12
			if stamps[i] < 0:
				for k in 18:
					var a := TAU * float(k) / 18.0
					draw_arc(c, r, a, a + TAU / 36.0, 3, Pal.with_alpha(Pal.CREAM, 0.2), 1.5, true)
				var t := str(i + 1)
				var fs := int(r * 0.8)
				draw_string(font, c + Vector2(-font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, fs * 0.34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.with_alpha(Pal.CREAM, 0.22))
				continue
			draw_set_transform(c, tilt, Vector2.ONE)
			draw_circle(Vector2.ZERO, r, Pal.with_alpha(Pal.TERRACOTTA, 0.22))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Pal.with_alpha(Pal.TERRACOTTA, 0.95), 2.5, true)
			draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 40, Pal.with_alpha(Pal.TERRACOTTA, 0.6), 1.2, true)
			var txt := str(i + 1)
			var fs2 := int(r * 0.78)
			draw_string(font, Vector2(-font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x * 0.5, fs2 * 0.2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Pal.CREAM)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var sr := clampf(r * 0.2, 4.5, 7.0)
			for k in 3:
				UiDraw.star(self, c + Vector2((k - 1) * sr * 2.3, r * 0.52), sr, Pal.AMBER if k < stamps[i] else Pal.with_alpha(Pal.CREAM, 0.2))
