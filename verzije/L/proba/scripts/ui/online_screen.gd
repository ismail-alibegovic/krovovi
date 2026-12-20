class_name OnlineScreen
extends ModalOverlay

signal ranked_start(ticket: Dictionary)
const BOARDS := ["endless_all", "endless_week", "daily", "weekly", "endless_city"]
var _summary: Label
var _rows: Label
var _status: Label
var _access: SoftButton
var _board: SoftButton
var _next: SoftButton
var _play: SoftButton
var _day: SoftButton
var _week: SoftButton
var _cloud: SoftButton
var _upload: SoftButton
var _restore: SoftButton
var _email: LineEdit
var _password: LineEdit
var _sign_in: SoftButton
var _retry: SoftButton
var _copy: SoftButton
var _back: SoftButton
var _busy := false
var _which := 0
var _cursor: Variant = null
var _page := 0
var _config: Dictionary = {}


func _init() -> void:
	_max_width = 640.0
	_pad_x = 27.0
	_pad_top = 32.0
	_pad_bottom = 24.0


func _build_content() -> void:
	_summary = add_caption("")
	_status = add_subtitle("", 20)
	_access = add_button("", SoftButton.Kind.PRIMARY, "guest", 63, 25)
	var sign := HBoxContainer.new()
	sign.add_theme_constant_override("separation", 0)
	content.add_child(sign)
	_email = Typo.field(LineEdit.new(), 20, 58)
	_email.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_email.max_length = 254
	_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	sign.add_child(_email)
	_password = Typo.field(LineEdit.new(), 20, 58)
	_password.secret = true
	_password.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_password.max_length = 256
	_password.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	sign.add_child(_password)
	_sign_in = add_button("", SoftButton.Kind.SECONDARY, "signin", 58, 23)
	_board = add_button("", SoftButton.Kind.SECONDARY, "board", 56, 23)
	_rows = add_subtitle("", 23)
	_next = add_button("", SoftButton.Kind.SECONDARY, "next", 51, 21)
	var wins := HBoxContainer.new()
	content.add_child(wins)
	_play = _mini(wins, "Endless", "endless")
	_day = _mini(wins, "Daily", "daily")
	_week = _mini(wins, "Weekly", "weekly")
	_retry = add_button("", SoftButton.Kind.SECONDARY, "retry", 54, 22)
	_copy = add_button("", SoftButton.Kind.SECONDARY, "copy", 52, 22)
	var backups := HBoxContainer.new()
	content.add_child(backups)
	_cloud = _mini(backups, "", "cloud")
	_upload = _mini(backups, "", "upload")
	_restore = _mini(backups, "", "restore")
	_back = add_button("", SoftButton.Kind.SECONDARY, "back", 54, 22)
	action.connect(_action)
	Online.sync_status.connect(func(key: String): if is_open(): _message(key))
	Online.verified.connect(func(_row): if is_open(): refresh_texts())


func _mini(row: Container, label: String, id: String) -> SoftButton:
	var b := SoftButton.new()
	b.kind = SoftButton.Kind.PRIMARY
	b.font_size = 20
	b.custom_minimum_size = Vector2(0, 57)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text = label
	b.pressed.connect(func(): action.emit(id))
	row.add_child(b)
	return b


func show_online() -> void:
	get_viewport().gui_release_focus()
	_rows.text = ""
	_status.text = ""
	_password.clear()
	_email.clear()
	_cursor = null
	_page = 0
	open()
	if Online.signed_in():
		_load_config()


func refresh_texts() -> void:
	if not is_instance_valid(_summary):
		return
	var authed := Online.signed_in()
	var ranked := authed and bool(Online.flags.get("ranked", false))
	var cloud := authed and bool(Online.flags.get("cloud", false))
	_summary.text = Loc.t("online.heading").to_upper()
	_email.placeholder_text = Loc.t("online.email")
	_password.placeholder_text = Loc.t("online.password")
	_access.text = Loc.t("online.logout" if authed else "online.guest")
	_access.disabled = _busy
	_email.get_parent().visible = not authed
	_sign_in.visible = not authed
	_sign_in.text = Loc.t("online.login")
	_sign_in.disabled = _busy
	_board.visible = ranked
	_board.text = Loc.t("online.board." + BOARDS[_which]) + "  ›"
	_next.visible = ranked and _cursor != null
	_next.text = Loc.t("online.next")
	_rows.visible = ranked and not _rows.text.is_empty()
	_play.get_parent().visible = ranked
	_play.text = Loc.t("online.endless")
	_day.text = Loc.t("online.daily")
	_week.text = Loc.t("online.weekly")
	_play.disabled = _busy or not Online.retry_submission.is_empty()
	_day.disabled = _play.disabled
	_week.disabled = _play.disabled
	_retry.visible = authed and not Online.retry_submission.is_empty()
	_retry.text = Loc.t("online.retry")
	_copy.visible = authed and not Online.last_verified.is_empty()
	_copy.text = Loc.t("online.copy")
	_cloud.get_parent().visible = cloud
	_cloud.text = Loc.t("online.fetch")
	_upload.text = Loc.t("online.upload")
	_restore.text = Loc.t("online.restore")
	_restore.disabled = _busy or Online.remote_copy.is_empty()
	_back.text = Loc.t("collection.back")
	_queue_layout()


func _message(key: String) -> void:
	_status.text = Loc.t(key)
	refresh_texts()


func _load_config() -> void:
	_config = await Online.endpoint_action("config")
	if _config.has("error"):
		_message("online.offline")
	elif not bool(Online.flags.get("ranked",false)) and not bool(Online.flags.get("cloud",false)):
		_message("online.disabled")
	else:
		await _load_board(false)
	refresh_texts()


func _load_board(continuation: bool) -> void:
	var board: String = BOARDS[_which]
	var scope: String = "daily" if board == "daily" else "weekly"
	var period := int(_config.get(scope, {}).get("period", 0)) if board in ["daily","weekly","endless_week"] else 0
	var result := await Online.endpoint_action("board", {"board":board,"period":period,"city":"sarajevo" if board=="endless_city" else "all","limit":6,"cursor":_cursor if continuation else null})
	if result.has("error"):
		_message("online.offline")
		return
	var lines: PackedStringArray = []
	var rows: Array = result.get("items", [])
	if not continuation:
		_page = 0
	var rank: Variant = result.get("my_rank")
	lines.append(Loc.t("online.yours",[str(int(rank)) if rank != null else "—"]))
	for i in rows.size():
		var row: Dictionary = rows[i]
		lines.append("%02d  %s  ·  %d" % [_page * 6 + i + 1,str(row.alias),int(row.points)])
	_rows.text = "\n".join(lines)
	_cursor = result.get("next")
	refresh_texts()


func _action(id: String) -> void:
	if id == "back":
		close()
		return
	if _busy:
		return
	_busy = true
	_message("online.working")
	match id:
		"guest","signin":
			if Online.signed_in():
				Online.sign_out()
				_message("online.signed_out")
			else:
				var supplied := _password.text
				_password.clear()
				var result: Dictionary
				if id=="guest":
					result = await Online.connect_as_guest()
				else:
					result = await Online.sign_in(_email.text.strip_edges(),supplied)
				supplied = ""
				if result.has("error"):
					_message("online.offline" if result.error=="offline" else "online.no_session")
				else:
					_message("online.connected")
					await _load_config()
		"board","next":
			if id=="board":
				_which = (_which+1)%BOARDS.size()
			else:
				_page += 1
			_status.text = ""
			await _load_board(id=="next")
		"endless","daily","weekly":
			var ticket := await Online.endpoint_action("ticket",{"mode":id,"city":"sarajevo","request_id":Online.uid_request_id()})
			if ticket.has("id") and is_open():
				close_immediately()
				ranked_start.emit(ticket)
			else:
				_message("online.offline")
		"cloud":
			var info := await Online.fetch_backup()
			_message("online.offline" if info.has("error") else ("online.cloud_found" if not Online.remote_copy.is_empty() else "online.cloud_empty"))
		"upload":
			var result := await Online.upload_backup()
			_message("online.backed_up" if not result.has("error") else ("online.conflict" if result.error in ["review_cloud","revision_conflict"] else "online.offline"))
		"restore":
			_message("online.restored" if CloudProgress.restore(Online.remote_copy) else "online.rejected")
		"retry":
			await Online.retry()
		"copy":
			DisplayServer.clipboard_set(Loc.t("online.shared_text",[int(Online.last_verified.points),int(Online.last_verified.roofs)]))
			_message("online.copied")
	_busy = false
	refresh_texts()
