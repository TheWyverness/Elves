extends "res://scripts/fighter.gd"
## The player: turns keyboard and mouse into what the fighter wants to do.

const AimPreview := preload("res://scripts/aim_preview.gd")
const Ability := preload("res://scripts/abilities/ability.gd")

const ABILITY_KEYS: Array[String] = ["ability_1", "ability_2", "ability_3"]

var camera_rig: Node3D
var abilities: Array[Ability] = []  # for Q, E and R
var can_cycle := false  # training only: keys 1, 2 and 3 change abilities

var _attack_locked := true  # ignores clicks made on menus
var _aiming_slot := -1      # which spell is being held, or -1
var _preview: AimPreview


func _ready() -> void:
	armour_colour = Color(0.15, 0.35, 0.85)  # blue is the player
	super()
	caster.slots = abilities.duplicate()
	_preview = AimPreview.new()
	add_child(_preview)
	out_of_stamina.connect(func() -> void: _say("No stamina", Combat.YELLOW))


func is_casting() -> bool:
	return _aiming_slot >= 0


func stun(duration: float, announce := true) -> void:
	_aiming_slot = -1
	super(duration, announce)


func _physics_process(delta: float) -> void:
	_preview.visible = false
	if not controls_enabled or fight_over:
		_aiming_slot = -1
	super(delta)


func _think(_delta: float) -> void:
	var yaw: float = camera_rig.yaw
	facing_yaw = yaw
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	move_direction = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	aim_point = camera_rig.aim_point(get_rid(), global_position, Weapons.BOW_RANGE)

	var mouse_free := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	wants_jump = Input.is_action_just_pressed("jump")
	jump_held = Input.is_action_pressed("jump")
	wants_dash = Input.is_action_just_pressed("dash") and not mouse_free
	wants_block = Input.is_action_pressed("block")
	if Input.is_action_just_pressed("swap"):
		weapons.swap()
	_use_abilities()

	if mouse_free:
		_attack_locked = true
	elif not Input.is_action_pressed("attack"):
		_attack_locked = false
	wants_attack = Input.is_action_pressed("attack") and not _attack_locked and _aiming_slot < 0


func _use_abilities() -> void:
	if can_cycle:
		for slot in ABILITY_KEYS.size():
			if Input.is_action_just_pressed("cycle_%d" % (slot + 1)):
				_aiming_slot = -1
				caster.cycle(slot)

	# The shield cancels a held spell.
	if wants_block:
		_aiming_slot = -1
		return

	for slot in ABILITY_KEYS.size():
		if not Input.is_action_just_pressed(ABILITY_KEYS[slot]):
			continue
		var ability := caster.slots[slot]
		if not caster.is_ready(ability):
			continue
		weapons.cancel()
		if ability.is_aimed():
			_aiming_slot = slot
		else:
			_aiming_slot = -1
			caster.cast(self, ability, aim_point)

	if _aiming_slot < 0:
		return
	var held := caster.slots[_aiming_slot]
	if Input.is_action_pressed(ABILITY_KEYS[_aiming_slot]):
		_preview.show_path(self, held, aim_point)
	else:
		_aiming_slot = -1
		caster.cast(self, held, aim_point)
