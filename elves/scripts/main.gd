extends Node3D
## Entry point: sets global rules and creates the arena, player and camera.

const Arena := preload("res://scripts/arena.gd")
const Player := preload("res://scripts/player.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Hud := preload("res://scripts/hud.gd")

const GAME_SPEED := 0.8
const PLAYER_SPAWN := Vector3(0, 0, 14)


func _ready() -> void:
	Engine.time_scale = GAME_SPEED
	# Smooths movement between physics ticks, which matters below 1x speed.
	get_tree().physics_interpolation = true
	_setup_input()

	add_child(Arena.new())

	var player := Player.new()
	player.position = PLAYER_SPAWN
	add_child(player)

	var camera_rig := CameraRig.new()
	camera_rig.target = player
	add_child(camera_rig)
	player.camera_rig = camera_rig

	_add_crosshair()

	var hud := Hud.new()
	hud.player = player
	add_child(hud)


## Registers the controls in code, so there is nothing to set up in the editor.
func _setup_input() -> void:
	var keys := {
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"jump": KEY_SPACE,
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		# Physical keys keep WASD in place on non-QWERTY keyboards.
		event.physical_keycode = keys[action]
		InputMap.action_add_event(action, event)

	if not InputMap.has_action("dash"):
		InputMap.add_action("dash")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("dash", click)


func _add_crosshair() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(centre)

	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(4, 4)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(dot)
