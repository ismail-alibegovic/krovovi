class_name ShareBridge
extends RefCounted
## Local export dispatch. Sharing is triggered exclusively by the player's tap.


static func save_or_share(image: Image, basename: String, invitation: String) -> String:
	if image == null or image.is_empty():
		return "share.not_ready"
	var file := basename + ".png"
	if OS.has_feature("web"):
		var data := Marshalls.raw_to_base64(image.save_png_to_buffer())
		var code := """(() => {
			const bytes = Uint8Array.from(atob('%s'), c => c.charCodeAt(0));
			const file = new File([bytes], '%s', {type: 'image/png'});
			if (navigator.share && navigator.canShare && navigator.canShare({files:[file]})) {
				navigator.share({files:[file], title:'KROVOVI'}).catch(() => {});
			} else {
				const href = URL.createObjectURL(file);
				const a = document.createElement('a');
				a.href = href; a.download = file.name; a.click();
				setTimeout(() => URL.revokeObjectURL(href), 30000);
			}
		})()""" % [data, file]
		JavaScriptBridge.eval(code, true)
		return "share.requested"
	var directory := "user://share"
	if OS.has_feature("ios"):
		var documents := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		if documents.is_empty():
			return "share.save_error"
		directory = documents.path_join("KROVOVI Cards")
	DirAccess.make_dir_recursive_absolute(directory)
	var target := directory.path_join(file)
	if image.save_png(target) != OK:
		return "share.save_error"
	var absolute := ProjectSettings.globalize_path(target)
	if OS.has_feature("android"):
		if _share_android(absolute, invitation):
			return "share.requested"
		DisplayServer.clipboard_set(invitation)
		return "share.android_fallback"
	if OS.has_feature("ios"):
		if Engine.has_singleton("KrovoviShare") and Engine.get_singleton("KrovoviShare").has_method("share_png"):
			Engine.get_singleton("KrovoviShare").call("share_png", absolute, invitation)
			return "share.requested"
		return "share.ios_files"
	OS.shell_show_in_file_manager(absolute)
	return "share.saved"


static func _share_android(path: String, invitation: String) -> bool:
	if not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return false
	var runtime: Object = Engine.get_singleton("AndroidRuntime")
	var wrapper: Object = Engine.get_singleton("JavaClassWrapper")
	var launch := func() -> void:
		var activity: Variant = runtime.getActivity()
		if activity == null:
			return
		var intent_type: Variant = wrapper.wrap("android.content.Intent")
		var file_type: Variant = wrapper.wrap("java.io.File")
		var provider: Variant = wrapper.wrap("androidx.core.content.FileProvider")
		if intent_type == null:
			return
		var intent: Variant = intent_type.new(intent_type.ACTION_SEND)
		var uri: Variant = null
		if provider != null and file_type != null:
			var authority := str(activity.getPackageName()) + ".fileprovider"
			uri = provider.getUriForFile(activity, authority, file_type.new(path))
			if wrapper.has_method("get_exception") and wrapper.get_exception() != null:
				uri = null
		if uri != null:
			intent.setType("image/png")
			intent.putExtra(intent_type.EXTRA_STREAM, uri)
			intent.addFlags(intent_type.FLAG_GRANT_READ_URI_PERMISSION)
		else:
			intent.setType("text/plain")
		intent.putExtra(intent_type.EXTRA_TEXT, invitation)
		activity.startActivity(intent_type.createChooser(intent, "KROVOVI"))
	var activity: Variant = runtime.getActivity()
	if activity == null:
		return false
	activity.runOnUiThread(runtime.createRunnableFromGodotCallable(launch))
	return true
