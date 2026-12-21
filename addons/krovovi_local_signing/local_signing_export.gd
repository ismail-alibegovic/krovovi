@tool
extends EditorExportPlugin
## Applies this machine's Apple development team to iOS exports.
##
## export_presets.cfg keeps the owner's distribution team. When the gitignored
## tools/local-signing.cfg sets KROVOVI_TEAM_ID, every iOS export (editor or
## headless) writes that team into the generated Xcode project instead, so the
## Xcode Run button signs with an account that exists on this Mac. Without the
## file, exports are unchanged. export_presets.cfg excludes this addon from
## every pack, so it never ships.

const LOCAL_CFG := "res://tools/local-signing.cfg"


func _get_name() -> String:
	return "KrovoviLocalSigning"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform.get_os_name() == "iOS"


func _get_export_options_overrides(platform: EditorExportPlatform) -> Dictionary:
	if platform.get_os_name() != "iOS":
		return {}
	var team := _local_team_id()
	if team.is_empty():
		return {}
	return {"application/app_store_team_id": team}


## Reads KROVOVI_TEAM_ID="..." from the shell-style local config.
static func _local_team_id() -> String:
	var file := FileAccess.open(LOCAL_CFG, FileAccess.READ)
	if file == null:
		return ""
	var pattern := RegEx.create_from_string("^\\s*KROVOVI_TEAM_ID\\s*=\\s*\"?([A-Z0-9]{10})\"?\\s*$")
	while not file.eof_reached():
		var found := pattern.search(file.get_line())
		if found:
			return found.get_string(1)
	return ""
