@tool
extends EditorPlugin
## Registers the local-signing export plugin. Editor-only; does nothing at runtime.

var _export_plugin: EditorExportPlugin


func _enter_tree() -> void:
	_export_plugin = preload("res://addons/krovovi_local_signing/local_signing_export.gd").new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	remove_export_plugin(_export_plugin)
	_export_plugin = null
