class_name JournalScreen
extends FullScreenPage
## The travel journal: a hand-kept notebook page per city. Inked passport
## stamps for every level reached (pencil rings for stops still ahead), the
## star tally, a handwritten memory for each completed level, and the city's
## postcard taped to the page (a sealed envelope until it is earned). Each
## city in the Journey has its own page.

signal open_postcard(id: String)

const DESK := Color("10172b")

var city := "sarajevo"
var _back_btn: SoftButton
var _bar_title: Label
var _scroll: ScrollContainer
var _page: Control
var _title: Label
var _city: Label
var _levels: Label
var _stars: Label
var _memories_caption: Label
var _memories: Array[Label] = []
var _art: PostcardView
var _sealed_note: Label
var _open_btn: SoftButton
var _ahead: Label
var _postcard_id := "sarajevo_letter"
## Per level: stars when cleared, -1 when not reached yet.
var _stamps: Array[int] = []
var _stamp_titles: Array[String] = []
var _stamp_top := 220.0
var _page_h := 1200.0


func _build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "PageScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	_page = Control.new()
	_page.name = "Page"
	_page.mouse_filter = Control.MOUSE_FILTER_PASS
	_page.draw.connect(_draw_page)
	_scroll.add_child(_page)
	_title = Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 3.0), 16, JourneyArt.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT)
	_page.add_child(_title)
	_city = Typo.label("", Typo.hand(700.0), 64, JourneyArt.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_page.add_child(_city)
	_levels = Typo.label("", Typo.ui_medium(), 18, JourneyArt.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT)
	_page.add_child(_levels)
	_stars = Typo.label("", Typo.ui_semibold(), 18, JourneyArt.INK_RED, HORIZONTAL_ALIGNMENT_RIGHT)
	_page.add_child(_stars)
	_memories_caption = Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 3.0), 15, JourneyArt.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT)
	_page.add_child(_memories_caption)
	_art = PostcardView.new()
	_art.name = "Postcard"
	_page.add_child(_art)
	_sealed_note = Typo.label("", Typo.hand(500.0), 26, JourneyArt.INK_BLUE)
	_sealed_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(_sealed_note)
	_open_btn = SoftButton.new()
	_open_btn.name = "OpenPostcard"
	_open_btn.font_size = 23
	_open_btn.sound = "ui_confirm"
	_open_btn.pressed.connect(_open)
	_page.add_child(_open_btn)
	_ahead = Typo.label("", Typo.hand(500.0), 26, JourneyArt.PENCIL)
	_ahead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(_ahead)
	_back_btn = SoftButton.new()
	_back_btn.name = "Back"
	_back_btn.kind = SoftButton.Kind.ICON
	_back_btn.icon_name = "back"
	_back_btn.custom_minimum_size = Vector2(58, 58)
	_back_btn.pressed.connect(close)
	add_child(_back_btn)
	_bar_title = Typo.label("", Typo.with_spacing(Typo.ui_semibold(), 2.4), 16, Pal.with_alpha(UiTokens.INK_IVORY, 0.86), HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_bar_title)


func show_journal(city_id: String = "sarajevo") -> void:
	city = city_id if JourneyCatalog.has_chapter(city_id) else "sarajevo"
	_postcard_id = city + "_letter"
	get_viewport().gui_release_focus()
	open()
	_scroll.scroll_vertical = 0


func _open() -> void:
	if JourneyBook.has_postcard(Collection.journey(), _postcard_id):
		open_postcard.emit(_postcard_id)


func _layout() -> void:
	if _scroll == null or size.x < 10.0:
		return
	var w := size.x
	var top := maxf(20.0, safe_top - 6.0)
	var book_w := minf(w - 36.0, 680.0)
	var book_left := (w - book_w) * 0.5
	_back_btn.custom_minimum_size = Vector2(58, 58)
	_back_btn.size = Vector2(58, 58)
	_back_btn.position = Vector2(book_left, top)
	_bar_title.position = Vector2(book_left + 72.0, top + 18.0)
	_bar_title.size = Vector2(maxf(120.0, book_w - 80.0), 24.0)
	_scroll.position = Vector2(book_left, top + 68.0)
	_scroll.size = Vector2(book_w, size.y - top - 68.0 - maxf(safe_bottom, 16.0))
	_layout_page(book_w)


## Absolute layout of the notebook page; its height grows with the content.
func _layout_page(pw: float) -> void:
	var lx := 70.0 # left margin past the stitched spine
	var cw := pw - lx - 34.0
	var y := 34.0
	_title.position = Vector2(lx, y)
	_title.size = Vector2(cw, 22)
	y += 20.0
	_city.position = Vector2(lx - 4.0, y)
	_city.size = Vector2(cw, 76)
	y += 84.0
	_levels.position = Vector2(lx, y)
	_levels.size = Vector2(cw * 0.6, 26)
	_stars.position = Vector2(lx + cw * 0.5, y)
	_stars.size = Vector2(cw * 0.5, 26)
	y += 44.0
	_stamp_top = y
	var rows := ceili(float(maxi(_stamps.size(), 1)) / 3.0)
	y += float(rows) * 150.0 + 6.0
	_memories_caption.position = Vector2(lx, y)
	_memories_caption.size = Vector2(cw, 22)
	y += 30.0
	for l in _memories:
		l.position = Vector2(lx, y)
		l.size = Vector2(cw, 0)
		l.size = Vector2(cw, l.get_minimum_size().y)
		y += l.size.y + 6.0
	y += 34.0
	var card_w := minf(cw - 20.0, 470.0)
	_art.size = Vector2(card_w, card_w / 1.5)
	_art.position = Vector2(lx + (cw - card_w) * 0.5, y)
	_art.rotation = deg_to_rad(1.8)
	y += _art.size.y + 26.0
	_sealed_note.position = Vector2(lx, y)
	_sealed_note.size = Vector2(cw, 0)
	_sealed_note.size = Vector2(cw, _sealed_note.get_minimum_size().y)
	_open_btn.position = Vector2(lx + (cw - 360.0) * 0.5, y)
	_open_btn.size = Vector2(360.0, 68.0)
	y += (_open_btn.size.y if _open_btn.visible else _sealed_note.size.y) + 22.0
	_ahead.position = Vector2(lx, y)
	_ahead.size = Vector2(cw, 0)
	_ahead.size = Vector2(cw, _ahead.get_minimum_size().y)
	if _ahead.visible:
		y += _ahead.size.y + 40.0
	_page_h = maxf(y, _scroll.size.y)
	_page.custom_minimum_size = Vector2(pw, _page_h)
	_page.size = Vector2(pw, _page_h)
	_page.queue_redraw()
	queue_redraw()


func refresh_texts() -> void:
	if _title == null:
		return
	var journey := Collection.journey()
	var ch := JourneyCatalog.chapter(city)
	_title.text = Loc.t("journal.title").to_upper()
	_city.text = Loc.t(ch.title_key) if ch != null else city.capitalize()
	_stamps.clear()
	_stamp_titles.clear()
	var cleared := 0
	for l in _memories:
		l.queue_free()
	_memories.clear()
	if ch != null:
		for level in ch.levels:
			var level_id := String(level.id)
			var done := JourneyBook.is_cleared(journey, level_id)
			_stamps.append(JourneyBook.stars(journey, level_id) if done else -1)
			_stamp_titles.append(level.title())
			if done:
				cleared += 1
			var memory := Typo.label("", Typo.hand(500.0), 27, JourneyArt.INK if done else JourneyArt.PENCIL, HORIZONTAL_ALIGNMENT_LEFT)
			memory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			memory.text = "%d.  %s" % [level.number, Loc.t("journal.memory.%s" % level_id) if done else Loc.t("journal.memory_locked")]
			_page.add_child(memory)
			_memories.append(memory)
	_levels.text = Loc.t("journal.levels", [cleared, ch.level_count() if ch != null else 0])
	_stars.text = Loc.t("journal.stars", [JourneyBook.chapter_stars(journey, ch), ch.max_stars() if ch != null else 0])
	_memories_caption.text = Loc.t("journal.memories").to_upper()
	var owned := JourneyBook.has_postcard(journey, _postcard_id)
	_art.set_postcard(JourneyCatalog.postcard(_postcard_id))
	_art.set_face(false)
	_art.sealed = not owned
	var finale: JourneyLevel = (ch.levels.back() as JourneyLevel) if ch != null and not ch.levels.is_empty() else null
	_sealed_note.text = Loc.t("journal.sealed", [finale.title() if finale != null else ""])
	_sealed_note.visible = not owned
	_open_btn.text = Loc.t("journal.open")
	_open_btn.visible = owned
	_ahead.text = Loc.t("journey.city_soon_note")
	_ahead.visible = ch != null and ch.level_count() < JourneyChapter.SLOTS
	_back_btn.tooltip_text = Loc.t("journey.back")
	if _bar_title != null:
		_bar_title.text = "%s · %s" % [Loc.t("journal.title").to_upper(), (Loc.t(ch.title_key) if ch != null else city.capitalize()).to_upper()]
	_layout()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DESK)


func _draw_page() -> void:
	var pw := _page.size.x
	var r := Rect2(Vector2(6, 4), Vector2(pw - 12.0, _page_h - 8.0))
	JourneyArt.paper(_page, r, true)
	# Stitched spine.
	var sx := r.position.x + 34.0
	_page.draw_line(Vector2(sx, r.position.y + 10.0), Vector2(sx, r.end.y - 10.0), Pal.with_alpha(JourneyArt.PAPER_EDGE, 0.9), 2.0)
	var y := r.position.y + 24.0
	while y < r.end.y - 20.0:
		_page.draw_line(Vector2(sx - 7.0, y), Vector2(sx + 7.0, y + 8.0), Pal.with_alpha(JourneyArt.INK_RED, 0.55), 2.0, true)
		y += 40.0
	# Ribbon bookmark.
	var bx := r.end.x - 70.0
	_page.draw_colored_polygon(PackedVector2Array([Vector2(bx, r.position.y), Vector2(bx + 26.0, r.position.y), Vector2(bx + 26.0, r.position.y + 120.0), Vector2(bx + 13.0, r.position.y + 108.0), Vector2(bx, r.position.y + 120.0)]), JourneyArt.INK_RED)
	# Pencil swash under the city name.
	var ux := _city.position.x + 4.0
	var uy := _city.position.y + 72.0
	var pts := PackedVector2Array()
	for k in 25:
		var t := float(k) / 24.0
		pts.append(Vector2(ux + t * 250.0, uy + sin(t * PI * 1.2) * 4.0 - t * 3.0))
	_page.draw_polyline(pts, Pal.with_alpha(JourneyArt.INK_RED, 0.7), 2.4, true)
	_draw_stamps(r)
	# Washi tape on two postcard corners.
	var a := _art.position
	var s := _art.size
	JourneyArt.tape(_page, a + Vector2(10.0, 6.0), 86.0, -0.7)
	JourneyArt.tape(_page, a + Vector2(s.x - 6.0, s.y + 20.0), 86.0, -0.6)


func _draw_stamps(page: Rect2) -> void:
	var n := _stamps.size()
	if n == 0:
		return
	var lx := 70.0
	var cw := page.size.x - lx - 34.0
	for i in n:
		var row := i / 3
		var col := i % 3
		var in_row := mini(3, n - row * 3)
		var cx := lx + cw * (float(col) + 0.5) / float(in_row)
		var c := Vector2(cx + float((i * 37) % 17) - 8.0, _stamp_top + 68.0 + float(row) * 150.0 + float((i * 23) % 13) - 6.0)
		var r := 58.0
		var angle := (float((i * 53) % 9) - 4.0) * 0.045
		if _stamps[i] < 0:
			JourneyArt.pencil_ring(_page, c, r - 6.0)
			var f := Typo.hand(500.0)
			var t := str(i + 1)
			var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			_page.draw_string(f, c + Vector2(-tw * 0.5, 13.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Pal.with_alpha(JourneyArt.PENCIL, 0.8))
			continue
		var ink := JourneyArt.INK_RED if i % 2 == 0 else JourneyArt.INK_BLUE
		JourneyArt.round_stamp(_page, c, r, Pal.with_alpha(ink, 0.88), _stamp_titles[i].to_upper(), str(i + 1), angle)
		for k in 3:
			var sp := c + Vector2((float(k) - 1.0) * 16.0, r * 0.62).rotated(angle)
			if k < _stamps[i]:
				UiDraw.star(_page, sp, 6.5, Pal.with_alpha(ink, 0.9))
			else:
				_page.draw_arc(sp, 4.0, 0.0, TAU, 12, Pal.with_alpha(ink, 0.45), 1.2, true)
