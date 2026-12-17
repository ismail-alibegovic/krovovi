extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0])) if args.size() == 1 else null
	var result := {"ok": false, "error": "request"}
	if raw is Dictionary and raw.get("ticket") is Dictionary and raw.get("inputs") is Array and RankedReplay.whole(raw.get("elapsed"), 0, RankedReplay.LIMIT_MS + 1000):
		result = RankedReplay.verify(raw.ticket, raw.inputs, int(raw.elapsed))
	print("K4_RESULT:" + JSON.stringify(result))
	quit(0)
