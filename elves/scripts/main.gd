extends Node
## Entry point: global settings, the fortress lobby and starting or leaving a match.

const Lobby := preload("res://scripts/lobby.gd")
const Profile := preload("res://scripts/profile.gd")
const Match := preload("res://scripts/match.gd")
const Sound := preload("res://scripts/sound.gd")
const Caster := preload("res://scripts/caster.gd")

const GAME_SPEED := 0.8

var profile := Profile.new()

var _lobby: Lobby
var _match: Match


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # so that M works while paused
	Engine.time_scale = GAME_SPEED
	get_tree().physics_interpolation = true
	get_viewport().physics_object_picking = true  # clicking buildings
	profile.load_saved()
	_setup_input()
	add_child(Sound.new())
	show_lobby()


func show_lobby() -> void:
	if _match:
		_match.queue_free()
		_match = null
	get_tree().paused = false
	Engine.time_scale = GAME_SPEED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_lobby = Lobby.new()
	_lobby.profile = profile
	_lobby.chosen.connect(start)
	add_child(_lobby)


func start(training: bool) -> void:
	remove_child(_lobby)  # at once, so its camera and sky do not linger
	_lobby.queue_free()
	_match = Match.new()
	_match.process_mode = Node.PROCESS_MODE_PAUSABLE
	_match.training = training
	for index in profile.loadout:
		_match.player_abilities.append(Caster.ALL[index])
	_match.left.connect(show_lobby)
	_match.won.connect(_reward)
	add_child(_match)


func _reward() -> void:
	profile.gold += Profile.DUEL_REWARD
	profile.save()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))


## Registers the controls in code, so there is nothing to set up in the editor.
func _setup_input() -> void:
	var keys := {
		"move_forward": KEY_W, "move_back": KEY_S,
		"move_left": KEY_A, "move_right": KEY_D,
		"jump": KEY_SPACE, "block": KEY_SHIFT, "swap": KEY_F,
		"ability_1": KEY_Q, "ability_2": KEY_E, "ability_3": KEY_R,
		"cycle_1": KEY_1, "cycle_2": KEY_2, "cycle_3": KEY_3,
		"mute": KEY_M, "pause": KEY_ESCAPE,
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
