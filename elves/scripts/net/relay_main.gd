extends SceneTree
## Runs the relay on its own, with no window:
##   godot --headless --path elves --script res://scripts/net/relay_main.gd -- 9080

const Relay := preload("res://scripts/net/relay.gd")


func _initialize() -> void:
	Engine.max_fps = 200  # otherwise a headless loop uses a whole core
	var arguments := OS.get_cmdline_user_args()
	var port := int(arguments[0]) if arguments.size() > 0 else 9080
	var relay := Relay.new()
	root.add_child(relay)
	var error := relay.start(port)
	if error != OK:
		printerr("Could not listen on port %d: %s" % [port, error_string(error)])
		quit(1)
		return
	print("Relay listening on port %d" % port)
