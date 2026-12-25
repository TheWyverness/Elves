extends Node3D
## Entry point: sets global rules and creates the arena, player and camera.

const Arena := preload("res://scripts/arena.gd")
const Player := preload("res://scripts/player.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Hud := preload("res://scripts/hud.gd")
const Scarecrow := preload("res://scripts/scarecrow.gd")
const SparringPartner := preload("res://scripts/sparring_partner.gd")

const GAME_SPEED := 0.8
const PLAYER_SPAWN := Vector3(0, 0, 14)
const SPARRING_SPOT := Vector2(-3, -11)
# Near, middle and one on top of a hill (x, z).
const SCARECROW_SPOTS: Array[Vector2] = [Vector2(-2, 10), Vector2(0, 0), Vector2(11, 0)]


func _ready() -> void:
	Engine.time_scale = GAME_SPEED
	# Smooths movement between physics ticks, which matters below 1x speed.
	get_tree().physics_interpolation = true
	_setup_input()

	add_child(Arena.new())

	for spot in SCARECROW_SPOTS:
		var scarecrow := Scarecrow.new()
		scarecrow.position = Vector3(spot.x, Arena.height_at(spot.x, spot.y), spot.y)
		add_child(scarecrow)

	var player := Player.new()
	player.position = PLAYER_SPAWN
	add_child(player)

	var camera_rig := CameraRig.new()
	camera_rig.target = player
	add_child(camera_rig)
	player.camera_rig = camera_rig

	var partner := SparringPartner.new()
	partner.position = Vector3(SPARRING_SPOT.x,
			Arena.height_at(SPARRING_SPOT.x, SPARRING_SPOT.y), SPARRING_SPOT.y)
	partner.target = player
	add_child(partner)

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
		"swap": KEY_F,
		"block": KEY_SHIFT,
		"ability_1": KEY_Q,
		"ability_2": KEY_E,
		"ability_3": KEY_R,
		"cycle_1": KEY_1,
		"cycle_2": KEY_2,
		"cycle_3": KEY_3,
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		# Physical keys keep WASD in place on non-QWERTY keyboards.
		event.physical_keycode = keys[action]
		InputMap.action_add_event(action, event)

	var buttons := {"attack": MOUSE_BUTTON_LEFT, "dash": MOUSE_BUTTON_RIGHT}
	for action: String in buttons:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var click := InputEventMouseButton.new()
		click.button_index = buttons[action]
		InputMap.action_add_event(action, click)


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
