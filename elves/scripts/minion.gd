extends "res://scripts/ai_fighter.gd"
## A small enemy, melee or ranged, of a tier from Common to Legendary. Higher
## tiers are stronger; Rare and up can dash and have abilities. No minion blocks
## or flies. When beaten her body falls and stays where it lands.

const Ragdoll := preload("res://scripts/ragdoll.gd")
const Loot := preload("res://scripts/fortress/loot.gd")

const SCALE := 0.65
const HEALTH := 22.0
const DAMAGE := 0.45    # of a hero's basic attack
const COOLDOWN := 2.5   # times a hero's
const SPEED := 4.5
## Elsavier's form: melee only, harder to kill and hits harder, but slower.
const INCUBUS := {"health": 36.0, "damage": 0.6, "cooldown": 2.9, "speed": 3.7}

## Indexed like Loot.RARITIES, which also gives each tier its name, colour and
## chance. "health", "damage", "cooldown" and "speed" multiply the numbers above.
## "ability_power" multiplies what a hero's ability would do. "dodge" is the
## chance of dashing out of a shot's way.
const TIERS: Array[Dictionary] = [
	{"health": 1.0, "damage": 1.0, "cooldown": 1.0, "speed": 1.0,
			"abilities": 0, "ability_power": 0.0, "dash_cooldown": 0.0, "dodge": 0.0},
	{"health": 1.35, "damage": 1.15, "cooldown": 0.93, "speed": 1.05,
			"abilities": 0, "ability_power": 0.0, "dash_cooldown": 0.0, "dodge": 0.0},
	{"health": 1.8, "damage": 1.35, "cooldown": 0.85, "speed": 1.1,
			"abilities": 1, "ability_power": 0.5, "dash_cooldown": 4.0, "dodge": 0.25},
	{"health": 2.5, "damage": 1.6, "cooldown": 0.77, "speed": 1.15,
			"abilities": 2, "ability_power": 0.65, "dash_cooldown": 3.0, "dodge": 0.4},
	{"health": 3.5, "damage": 2.0, "cooldown": 0.68, "speed": 1.25,
			"abilities": 3, "ability_power": 0.8, "dash_cooldown": 2.2, "dodge": 0.55},
]
const GAP_CLOSE := Vector2(4.0, 9.0)  # a melee minion dashes in from this far
const RETREAT := 4.0                  # a ranged one dashes away from this near
const CLOSE_RANGE := 2.0

var ranged := false
var tier := 0  # set before adding to the scene


func _ready() -> void:
	is_minion = true
	body_radius *= SCALE
	body_height *= SCALE
	stats = stats.duplicate()
	var incubus: bool = stats.hero == "elsavier"
	var rank: Dictionary = TIERS[tier]
	stats.max_health = (INCUBUS.health if incubus else HEALTH) * rank.health
	stats.attack_damage = (INCUBUS.damage if incubus else DAMAGE) * rank.damage
	stats.attack_cooldown = (INCUBUS.cooldown if incubus else COOLDOWN) * rank.cooldown
	stats.move_speed = (INCUBUS.speed if incubus else SPEED) * rank.speed
	stats.dash_cooldown = rank.dash_cooldown
	ability_power = rank.ability_power
	armour_colour = Loot.RARITIES[tier].colour  # tier, not team
	solid_armour = true
	stats.healing_charges = 0.0  # only heroes can heal
	super()
	caster.slots.clear()  # the computer hero's three, replaced by her tier's
	var pool := Caster.ALL.duplicate()
	pool.shuffle()
	for i: int in rank.abilities:
		caster.slots.append(pool[i])
	_ability_wait = randf_range(1.5, 4.0)
	_model.scale = Vector3.ONE * SCALE
	if ranged:
		weapons.swap()
	_shot_wait = randf_range(0.5, 2.0)


## Thrown down by whatever beat her, instead of kneeling.
func _collapse() -> void:
	var ragdoll := Ragdoll.new()
	get_parent().add_child(ragdoll)
	ragdoll.take(_model, last_blow, velocity)
	set_physics_process(false)  # nothing left to steer


func _think(delta: float) -> void:
	if unaware:
		_idle(delta)
		return
	_pick_target()
	if target == null:
		return
	var offset := target.global_position - global_position
	var distance := Vector2(offset.x, offset.z).length()
	var forward := Vector3(offset.x, 0.0, offset.z).normalized()
	var sees := _can_see()
	# Swings and unaimed spells commit her to a direction, as with heroes.
	var committed := weapons.is_swinging() or (
			caster.winding_up != null and not caster.winding_up.is_aimed())
	if not committed:
		facing_yaw = atan2(-offset.x, -offset.z)
	var reach := 14.0 if ranged else CLOSE_RANGE
	var backing_off := ranged and distance < 6.0
	if _wants_closer(distance):
		reach = CLOSE_RANGE
		backing_off = false
	if distance > reach or not sees:
		move_direction = _steer(forward)
	elif backing_off:
		move_direction = _steer(-forward)
	# Keep the pack from stacking on one spot.
	for other: Node3D in get_tree().get_nodes_in_group("hittable"):
		if other != self and other.team == team:
			var apart := global_position - other.global_position
			apart.y = 0.0
			if apart.length() < 1.2:
				move_direction = (move_direction + apart.normalized() * 0.6).limit_length(1.0)
	if TIERS[tier].dash_cooldown > 0.0:
		_consider_dash(distance, forward, sees)

	aim_point = _predict(Weapons.ARROW_SPEED)
	if caster.winding_up:
		if caster.winding_up.is_aimed():
			aim_point = _predict(caster.winding_up.speed)
		return
	if not caster.slots.is_empty():
		_ability_wait -= delta
		if _ability_wait <= 0.0 and sees and not weapons.is_swinging():
			_start_ability(distance)
			if caster.winding_up:
				return

	_shot_wait -= delta
	if not ranged:
		wants_attack = distance < 2.4 and absf(offset.y) < Weapons.BLADE_MAX_HEIGHT_GAP
	elif sees and _shot_wait <= 0.0:
		# Drawn in close by an ability, she still has only her bow.
		wants_attack = true
		_shot_wait = randf_range(1.8, 3.0) * TIERS[tier].cooldown


## Whether an ability is ready that is no use from here but would be up close.
func _wants_closer(distance: float) -> bool:
	return caster.slots.any(func(a) -> bool:
		return caster.is_ready(a) and not a.is_useful(self, distance) \
				and a.is_useful(self, CLOSE_RANGE))


## Dodges shots, closes in (melee) or gets away (ranged).
func _consider_dash(distance: float, forward: Vector3, sees: bool) -> void:
	if dash_cooldown_left > 0.0 or stamina < DASH_COST:
		return
	for shot: Node3D in get_tree().get_nodes_in_group("projectiles"):
		var id := shot.get_instance_id()
		if shot.shooter.team == team or _seen.has(id):
			continue
		var to_me := global_position + Vector3.UP - shot.global_position
		var along: float = to_me.dot(shot.direction)
		if along < 0.0 or along / shot.speed > 0.4 \
				or (to_me - shot.direction * along).length() > 1.0:
			continue
		_seen[id] = true  # one chance at each shot
		if randf() < TIERS[tier].dodge:
			var side: Vector3 = shot.direction.cross(Vector3.UP).normalized()
			move_direction = _steer(side * (1.0 if randf() < 0.5 else -1.0))
			wants_dash = true
			return
	if is_casting() or weapons.is_swinging() or not sees:
		return
	if not ranged and distance > GAP_CLOSE.x and distance < GAP_CLOSE.y:
		move_direction = _steer(forward)
		wants_dash = true
	elif ranged and distance < RETREAT and not _wants_closer(distance):
		move_direction = _steer(-forward)
		wants_dash = true
