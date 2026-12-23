extends Node
## Read-only defaults for Audio and UiTokens. No player data or disk access.
@warning_ignore("unused_signal")
signal setting_changed(key: String, value: Variant)

func get_value(key: String) -> bool:
	return key in ["sfx_on", "music_on"]
