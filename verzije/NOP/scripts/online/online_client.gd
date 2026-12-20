extends Node
## Explicit opt-in. Config contains only a publishable key and an endpoint.
## Guest/session bearer and retry inputs are held in RAM, not exported in backups.
var endpoint := ""
var publishable := ""
var access := ""
var flags := {}
var last_verified := {}
var retry_submission := {}
var cloud_revision := -1
var remote_copy := {}
signal verified(result: Dictionary)
signal sync_status(message: String)


func _ready() -> void:
	var cfg := ConfigFile.new()
	var file := "user://krovovi-online.cfg" if FileAccess.file_exists("user://krovovi-online.cfg") else "res://krovovi-online.cfg"
	if cfg.load(file) == OK:
		configure(str(cfg.get_value("online", "url", "")), str(cfg.get_value("online", "key", "")))


func configure(url: String, key: String) -> void:
	var allowed := url.begins_with("https://") or url.begins_with("http://127.0.0.1:") or url.begins_with("http://localhost:")
	# Avoid accidentally shipping a privileged key. Legacy JWT anon key role is
	# decoded for this guard only; actual auth is verified by Supabase.
	var safe_key := key.begins_with("sb_publishable_")
	if not safe_key and key.split(".").size() == 3:
		var segment := key.split(".")[1].replace("-", "+").replace("_", "/")
		segment += "=".repeat((4 - segment.length() % 4) % 4)
		var payload: Variant = JSON.parse_string(Marshalls.base64_to_utf8(segment))
		safe_key = payload is Dictionary and payload.get("role") == "anon"
	if allowed and safe_key:
		endpoint = url.trim_suffix("/")
		publishable = key


func enabled() -> bool:
	return not endpoint.is_empty()


func signed_in() -> bool:
	return not access.is_empty()


func uid_request_id() -> String:
	var b := Crypto.new().generate_random_bytes(16)
	b[6] = (b[6] & 15) | 64
	b[8] = (b[8] & 63) | 128
	var s := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [s.substr(0,8),s.substr(8,4),s.substr(12,4),s.substr(16,4),s.substr(20)]


func connect_as_guest() -> Dictionary:
	if signed_in():
		return {"ok": true}
	var result := await _post("/auth/v1/signup", {}, false)
	return _accept_session(result)


func sign_in(email: String, password: String) -> Dictionary:
	if email.length() > 254 or password.length() > 256:
		return {"error": "authentication"}
	if signed_in():
		return {"error": "already_signed_in"}
	var result := await _post("/auth/v1/token?grant_type=password", {"email": email, "password": password}, false)
	return _accept_session(result)


func _accept_session(result: Dictionary) -> Dictionary:
	if result.has("access_token") and not str(result.get("access_token","")).is_empty():
		access = str(result.access_token)
		cloud_revision = -1
		remote_copy.clear()
		retry_submission.clear()
		return {"ok": true}
	return {"error": str(result.get("error","authentication"))}


func sign_out() -> void:
	# Local session removal; server lifetime is short. Backup progress stays offline.
	access = ""
	flags = {}
	cloud_revision = -1
	remote_copy = {}
	retry_submission = {}
	last_verified = {}


func endpoint_action(action: String, data: Dictionary = {}) -> Dictionary:
	if not signed_in():
		return {"error":"authentication"}
	var response := await _post("/functions/v1/krovovi/" + action, data, true)
	if action == "config" and response.get("flags") is Dictionary:
		flags = response.flags
	return response


func submit_replay(ticket: Dictionary, input_events: Array) -> void:
	if not signed_in() or ticket.is_empty():
		return
	retry_submission = {"ticket": ticket.id, "ruleset": ticket.ruleset, "inputs": input_events.duplicate(true)}
	await retry()


func retry() -> void:
	if retry_submission.is_empty():
		return
	var body := retry_submission.duplicate(true)
	var answer := await endpoint_action("submit", body)
	# Stale response does not overwrite a newer local pending replay.
	if retry_submission.get("ticket") != body.ticket:
		return
	if answer.has("points"):
		last_verified = answer
		retry_submission.clear()
		verified.emit(answer)
		sync_status.emit("online.verified")
	elif answer.get("error") in ["offline","temporarily_unavailable","rate_limited","authentication"]:
		sync_status.emit("online.pending")
	else:
		retry_submission.clear()
		sync_status.emit("online.rejected")


func fetch_backup() -> Dictionary:
	var result := await endpoint_action("backup")
	if result.has("revision") and not result.has("error"):
		cloud_revision = int(result.revision)
		remote_copy = result.get("payload", {})
	return result


func upload_backup() -> Dictionary:
	if cloud_revision < 0:
		var prior := await fetch_backup()
		if prior.has("error"):
			return prior
		if cloud_revision != 0:
			return {"error":"review_cloud"}
	var result := await endpoint_action("backup", {"revision":cloud_revision,"payload":CloudProgress.snapshot()})
	if result.has("revision") and not result.has("error"):
		cloud_revision = int(result.revision)
	elif result.get("error") == "revision_conflict":
		cloud_revision = -1
		remote_copy = {}
	return result


func _post(path: String, body: Dictionary, authenticated: bool) -> Dictionary:
	if not enabled():
		return {"error":"offline"}
	var pending := HTTPRequest.new()
	pending.timeout = 12
	pending.body_size_limit = 100000
	add_child(pending)
	var headers := PackedStringArray(["Content-Type: application/json", "apikey: " + publishable])
	if authenticated:
		headers.append("Authorization: Bearer " + access)
	var err := pending.request(endpoint + path, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		pending.queue_free()
		return {"error":"offline"}
	var result: Array = await pending.request_completed
	pending.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"error":"offline"}
	var status := int(result[1])
	var response: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	if not response is Dictionary:
		return {"error":"temporarily_unavailable"}
	if status == 429:
		return {"error":"rate_limited"}
	if status == 401:
		return {"error":"authentication"}
	if status >= 400 and not response.has("error"):
		return {"error":"request_rejected"}
	return response
