class_name TestExit
## Quits a test scene without the "resources still in use" / "ObjectDB
## instances leaked" noise: music playbacks are owned by the audio server's
## mixing thread and are only released a moment after they are stopped.
## Tests run with --fixed-fps, so the wait is wall-clock time, not game time.
static func quit(node: Node, code: int = 0) -> void:
	var tree := node.get_tree()
	Audio.silence()
	await tree.process_frame
	OS.delay_msec(200)
	await tree.process_frame
	tree.quit(code)
