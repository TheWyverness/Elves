extends Node3D
## One duel or training session: who is in it, how it starts and ends, and the
## feedback (sparks, shake, freeze, sound) when hits land.

signal left
signal won  # the player won a duel

const Arena := preload("res://scripts/arena.gd")
const Player := preload("res://scripts/player.gd")
const AiFighter := preload("res://scripts/ai_fighter.gd")
const Scarecrow := preload("res://scripts/scarecrow.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Hud := preload("res://scripts/hud.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const Combat := preload("res://scripts/combat.gd")
const Feedback := preload("res://scripts/feedback.gd")
const Sound := preload("res://scripts/sound.gd")
const Ability := preload("res://scripts/abilities/ability.gd")

const GAME_SPEED := 0.8
const PLAYER_SPAWN := Vector3(0, 0, 14)
const OPPONENT_SPAWN := Vector3(0, 0, -14)
const INTRO_TIME := 1.2
# Near, middle and one on top of a hill (x, z).
const SCARECROW_SPOTS: Array[Vector2] = [Vector2(-2, 10), Vector2(0, 0), Vector2(11, 0)]

var training := false
var player_abilities: Array[Ability] = []
var player: Player
var opponent: AiFighter  # null in training
var over := false

var _camera_rig: CameraRig
var _hud: Hud
var _pause: PauseMenu
var _freeze_id := 0


func _ready() -> void:
	add_child(Arena.new())

	player = Player.new()
	player.position = PLAYER_SPAWN
	player.abilities = player_abilities
	player.can_cycle = training
	add_child(player)

	_camera_rig = CameraRig.new()
	_camera_rig.target = player
	add_child(_camera_rig)
	player.camera_rig = _camera_rig

	if training:
		for spot in SCARECROW_SPOTS:
			var scarecrow := Scarecrow.new()
			scarecrow.position = Vector3(spot.x, Arena.height_at(spot.x, spot.y), spot.y)
			scarecrow.struck.connect(_on_struck.bind(scarecrow))
			add_child(scarecrow)
	else:
		opponent = AiFighter.new()
		opponent.position = OPPONENT_SPAWN
		opponent.facing_yaw = PI
		opponent.target = player
		add_child(opponent)
		for fighter: Node3D in [player, opponent]:
			fighter.struck.connect(_on_struck.bind(fighter))
			fighter.died.connect(_finish.bind(fighter))

	_hud = Hud.new()
	_hud.player = player
	_hud.opponent = opponent
	add_child(_hud)

	_pause = PauseMenu.new()
	_pause.quit_requested.connect(func() -> void: left.emit())
	add_child(_pause)

	if not training:
		_intro()


func _exit_tree() -> void:
	Engine.time_scale = GAME_SPEED


func _intro() -> void:
	player.controls_enabled = false
	opponent.controls_enabled = false
	_hud.announce("Engage!", INTRO_TIME + 0.5)
	Sound.play("horn")
	await _wait(INTRO_TIME)
	player.controls_enabled = true
	opponent.controls_enabled = true


## A timer that stops with the pause menu and dies with the match.
func _wait(seconds: float) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.start(seconds)
	await timer.timeout
	timer.queue_free()


func _on_struck(result: Combat.Result, target: Node3D) -> void:
	var colour := Combat.ORANGE
	var sound := "hit"
	if result == Combat.Result.BLOCKED:
		colour = Combat.BLUE
		sound = "block"
	elif result == Combat.Result.PARRIED:
		colour = Combat.WHITE
		sound = "parry"
	Feedback.sparks(self, target.global_position + Vector3.UP * 1.2, colour)
	Sound.play(sound)
	_camera_rig.shake(1.0 if target == player else 0.5)
	_freeze(0.1 if result == Combat.Result.PARRIED else 0.05)


## Slows the game almost to a stop for a few real milliseconds.
func _freeze(seconds: float) -> void:
	_freeze_id += 1
	var id := _freeze_id
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	if is_inside_tree() and id == _freeze_id:
		Engine.time_scale = GAME_SPEED


func _finish(loser: Node3D) -> void:
	if over:
		return
	over = true
	var winner: Node3D = opponent if loser == player else player
	if winner == player:
		won.emit()
	for fighter: Node3D in [player, opponent]:
		fighter.end_fight()
	loser.kneel()
	winner.bow_to(loser)
	loser.face(winner.global_position)
	_pause.allowed = false
	_hud.show_fight = false
	_hud.announce("Victory" if winner == player else "Defeat", 0.0)
	Sound.play("victory" if winner == player else "defeat")

	await _wait(0.6)
	_camera_rig.watch(winner, loser)
	await _wait(1.4)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud.add_continue(func() -> void: left.emit())
