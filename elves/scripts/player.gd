extends "res://scripts/fighter.gd"
## A fighter steered by a person: this computer's keyboard and mouse, or a
## friend's over the network. Either way the wishes arrive as an Intent.

const AimPreview := preload("res://scripts/aim_preview.gd")
const Ability := preload("res://scripts/abilities/ability.gd")
const Intent := preload("res://scripts/intent.gd")

const ABILITY_KEYS: Array[String] = ["ability_1", "ability_2", "ability_3"]

var local := true  # false for a friend's fighter on the host
var intent := Intent.new()
var camera_rig: Node3D  # local only
var menu_open := false  # online, the game carries on behind the menu
var abilities: Array[Ability] = []  # for Q, E and R
var can_cycle := false  # training only: keys 1, 2 and 3 change abilities

var _attack_locked := true  # ignores clicks made on menus
var _aiming_slot := -1      # which ability is being held, or -1
var _preview: AimPreview
var _seen_jumps := 0
var _seen_dashes := 0
var _seen_swaps := 0
var _seen_heals := 0
var _seen_abilities: Array[int] = [0, 0, 0]
var _heard_blade := true    # the weapon last announced by sound


func _ready() -> void:
	super()
	caster.slots = abilities.duplicate()
	_preview = AimPreview.new()
	add_child(_preview)
	out_of_stamina.connect(_on_out_of_stamina)
	_heard_blade = weapons.using_blade


func _on_out_of_stamina() -> void:
	if puppet:
		return  # the host already sent the words
	_say("No stamina", Combat.YELLOW)
	Replicator.record(["no_stamina", index])


func is_casting() -> bool:
	return _aiming_slot >= 0


func stun(duration: float, announce := true) -> void:
	_aiming_slot = -1
	super(duration, announce)


func _physics_process(delta: float) -> void:
	_preview.visible = false
	if puppet:
		_move_puppet(delta)
		_announce_swap()
		# A guest's own fighter: the host decides, but the preview is drawn here.
		if local and _aiming_slot >= 0 and intent.ability_held[_aiming_slot]:
			_preview.set_ability(caster.slots[_aiming_slot].display_name)
			caster.slots[_aiming_slot].show_preview(_preview, self, intent.yaw, intent.aim)
		return
	if local:
		read_local_input()
	if not controls_enabled or fight_over:
		_aiming_slot = -1
	super(delta)
	_announce_swap()
	# Presses made while stunned or waiting are forgotten, not saved up.
	_seen_jumps = intent.jumps
	_seen_dashes = intent.dashes
	_seen_swaps = intent.swaps
	_seen_heals = intent.heals
	_seen_abilities.assign(intent.ability_presses)


## Sounds when this computer's player changes weapon. It watches the weapon
## rather than the key, so a guest hears it once the host has made the swap, and
## a press that does nothing makes no sound.
func _announce_swap() -> void:
	if not local or weapons.using_blade == _heard_blade:
		return
	_heard_blade = weapons.using_blade
	Sound.play_local("draw_blade" if _heard_blade else "draw_bow")


## Turns this computer's keyboard and mouse into the intent.
func read_local_input() -> void:
	var mouse_free := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	if mouse_free:
		_attack_locked = true
	elif not Input.is_action_pressed("attack"):
		_attack_locked = false

	intent.yaw = camera_rig.yaw
	# The crosshair must not catch on, and so find, an enemy in stealth.
	var unseen: Array[RID] = [get_rid()]
	for other: Node in get_tree().get_nodes_in_group("hittable"):
		if other is CollisionObject3D and Combat.hidden(other, team):
			unseen.append(other.get_rid())
	intent.aim = camera_rig.aim_point(unseen, global_position, Weapons.BOW_RANGE)
	if menu_open:
		intent.move = Vector2.ZERO
		intent.jump_held = false
		intent.block = false
		intent.dash_held = false
		intent.attack = false
		intent.ability_held.fill(false)
		return
	intent.move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	intent.jump_held = Input.is_action_pressed("jump")
	intent.block = Input.is_action_pressed("block")
	intent.attack = Input.is_action_pressed("attack") and not _attack_locked
	if Input.is_action_just_pressed("jump"):
		intent.jumps += 1
	intent.dash_held = Input.is_action_pressed("dash") and not mouse_free
	if Input.is_action_just_pressed("dash") and not mouse_free:
		intent.dashes += 1
	if Input.is_action_just_pressed("swap"):
		intent.swaps += 1
	if Input.is_action_just_pressed("heal"):
		intent.heals += 1
	for slot in ABILITY_KEYS.size():
		intent.ability_held[slot] = Input.is_action_pressed(ABILITY_KEYS[slot])
		if Input.is_action_just_pressed(ABILITY_KEYS[slot]):
			intent.ability_presses[slot] += 1


func _think(_delta: float) -> void:
	facing_yaw = intent.yaw
	move_direction = Vector3(intent.move.x, 0.0, intent.move.y).rotated(Vector3.UP, intent.yaw)
	aim_point = intent.aim
	wants_jump = intent.jumps != _seen_jumps
	jump_held = intent.jump_held
	wants_dash = intent.dashes != _seen_dashes
	wants_block = intent.block
	if intent.swaps != _seen_swaps:
		weapons.swap()
	if intent.heals != _seen_heals:
		use_healing_charge()
	_use_abilities()
	wants_attack = intent.attack and _aiming_slot < 0


func _holds_stealth(_delta: float) -> bool:
	return intent.dash_held


func _use_abilities() -> void:
	if can_cycle:
		for slot in ABILITY_KEYS.size():
			if Input.is_action_just_pressed("cycle_%d" % (slot + 1)):
				_aiming_slot = -1
				caster.cycle(slot)

	# The shield cancels a held ability.
	if wants_block:
		_aiming_slot = -1
		return

	for slot in ABILITY_KEYS.size():
		if intent.ability_presses[slot] == _seen_abilities[slot]:
			continue
		var ability := caster.slots[slot]
		if not caster.is_ready(ability):
			continue
		weapons.cancel()
		if ability.is_held():
			_aiming_slot = slot
		else:
			_aiming_slot = -1
			caster.cast(self, ability, aim_point)

	if _aiming_slot < 0:
		return
	var held := caster.slots[_aiming_slot]
	if intent.ability_held[_aiming_slot]:
		if local:
			_preview.set_ability(held.display_name)
			held.show_preview(_preview, self, facing_yaw, aim_point)
	else:
		_aiming_slot = -1
		if held.can_use(self, aim_point):
			caster.cast(self, held, aim_point)
		else:
			_say("No fallen minions there", Combat.YELLOW)


func net_state() -> Array:
	var state := super()
	state.append(_aiming_slot)
	return state


func apply_state(state: Array) -> void:
	super(state)
	_aiming_slot = state.back()


## A guest turns at once to where she looks, without waiting for the host.
func _puppet_yaw(from_host: float) -> float:
	return intent.yaw if local and not fight_over and not is_stunned() else from_host
