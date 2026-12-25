extends CharacterBody3D
## What every duellist has: a body, health, stamina, weapons, a shield and stuns.

const CharacterModel := preload("res://scripts/character_model.gd")
const Weapons := preload("res://scripts/weapons.gd")
const Guard := preload("res://scripts/guard.gd")
const Combat := preload("res://scripts/combat.gd")
const Caster := preload("res://scripts/caster.gd")

const MAX_HEALTH := 100.0
const MAX_STAMINA := 100.0
const PARRY_STAMINA := 25.0
const PARRY_STUN := 1.1
const GUARD_BREAK_STUN := 1.0
const SLOW_MULTIPLIER := 0.5

var body_radius := 0.4
var body_height := 1.8
var armour_colour := Color.GRAY
var health := MAX_HEALTH
var stamina := MAX_STAMINA
var stun_left := 0.0
var slow_left := 0.0
var caster := Caster.new()
var facing_yaw := 0.0
var guard := Guard.new()
var weapons: Weapons

var _model: CharacterModel


func _ready() -> void:
	add_to_group("hittable")
	collision_layer = 2  # characters
	collision_mask = 1 | 2

	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = body_height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = body_height / 2.0
	add_child(collider)

	_model = CharacterModel.new()
	_model.armour_colour = armour_colour
	add_child(_model)

	weapons = Weapons.new()
	weapons.wielder = self
	weapons.model = _model
	add_child(weapons)


func is_stunned() -> bool:
	return stun_left > 0.0


func stun(duration: float, announce := true) -> void:
	stun_left = maxf(stun_left, duration)
	guard.lower()
	weapons.cancel()
	caster.cancel()
	if announce:
		_say("Stunned", Combat.YELLOW)


func slow(duration: float) -> void:
	slow_left = maxf(slow_left, duration)
	_say("Slowed", Combat.BLUE, 0.4)


func heal(amount: float) -> void:
	health = minf(health + amount, MAX_HEALTH)
	_say("Healed", Color(0.4, 1.0, 0.5))


## Fighters that can leave the ground replace this.
func is_airborne() -> bool:
	return false


## from_direction points from this fighter towards where the hit came from.
func take_hit(damage: float, attacker: Node3D, from_direction: Vector3,
		projectile: bool) -> Combat.Result:
	if guard.raised and _is_in_front(from_direction):
		if guard.can_parry():
			stamina = minf(stamina + PARRY_STAMINA, MAX_STAMINA)
			_say("Parry", Combat.WHITE)
			if projectile:
				_say("Reflected", Combat.WHITE, 0.4)
			elif attacker.has_method("stun"):
				attacker.stun(PARRY_STUN)
			return Combat.Result.PARRIED

		stamina = maxf(stamina - damage, 0.0)
		if stamina == 0.0:
			_say("Guard broken", Combat.YELLOW)
			stun(GUARD_BREAK_STUN, false)
		else:
			_say("Blocked", Combat.BLUE)
		return Combat.Result.BLOCKED

	health -= damage
	_say(str(roundi(damage)), Combat.ORANGE)
	if health <= 0.0:
		# There is no match flow until step 6, so just start again.
		_say("Defeated", Combat.YELLOW, 0.4)
		health = MAX_HEALTH
	return Combat.Result.HIT


## Call once per physics frame.
func _update_status(delta: float) -> void:
	stun_left = maxf(stun_left - delta, 0.0)
	slow_left = maxf(slow_left - delta, 0.0)


func _update_model() -> void:
	_model.rotation.y = facing_yaw
	_model.set_guard(guard.raised, guard.can_parry())
	_model.set_stunned(is_stunned())
	_model.set_casting(caster.winding_up.colour if caster.winding_up else Color.TRANSPARENT)


## The shield covers the front half.
func _is_in_front(from_direction: Vector3) -> bool:
	var facing := Vector3.FORWARD.rotated(Vector3.UP, facing_yaw)
	return facing.dot(Vector3(from_direction.x, 0.0, from_direction.z)) >= 0.0


func _say(text: String, colour: Color, lift := 0.0) -> void:
	Combat.popup(get_parent(), position + Vector3.UP * lift, text, colour)
