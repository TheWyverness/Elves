extends "res://scripts/ai_fighter.gd"
## A small fighter of a tier from Common to Legendary. A succubus's basic attack
## is always the prism, an incubus's always the blade and an Elven Huntress's
## always the bow. A huntress otherwise has a succubus's numbers. Higher tiers are stronger;
## Rare and up can dash and have abilities of any kind. No minion blocks or
## flies. When beaten the body falls and stays where it lands.

const Ragdoll := preload("res://scripts/ragdoll.gd")
const Loot := preload("res://scripts/fortress/loot.gd")

const SCALE := 0.80  # of a hero of the same form
const HEALTH := 22.0
const DAMAGE := 0.45    # of a hero's basic attack
const COOLDOWN := 2.5   # times a hero's
const SPEED := 4.5
## Elsavier's form: harder to kill and hits harder, but slower.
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
const GAP_CLOSE := Vector2(4.0, 9.0)  # an incubus dashes in from this far
const RETREAT := 4.0                  # a succubus dashes away from this near
const CLOSE_RANGE := 2.0
# Aim, tighter than a computer hero's (see ai_fighter.gd).
const MINION_AIM_ERROR := 0.35  # metres of random miss
const MINION_LEAD := 0.85       # how much it allows for the target's movement
const AIM_HEIGHT := 0.55        # of the target's height: the middle of the body

var incubus := false  # from the hero whose form this is
var tier := 0  # set before adding to the scene
var leader: Node3D  # the player, for her own minions; set before adding to the scene
var record := {}   # this minion's entry in its coven, for her own minions
var boost := {}    # "health" and "damage" multipliers on deeper exploration levels
var ragdoll: Ragdoll  # her body, while she is down
var _ring: MeshInstance3D  # marks the player's own minions

const FOLLOW_DISTANCE := 4.0  # how near her own minions stay with no foe about


func _ready() -> void:
	is_minion = true
	body_radius *= SCALE
	body_height *= SCALE
	stats = stats.duplicate()
	incubus = stats.hero == "elsavier"
	if stats.hero == "wyverness":  # a succubus
		stats.ranged = "prism"
	var rank: Dictionary = TIERS[tier]
	stats.max_health = (INCUBUS.health if incubus else HEALTH) * rank.health
	stats.attack_damage = (INCUBUS.damage if incubus else DAMAGE) * rank.damage
	stats.attack_cooldown = (INCUBUS.cooldown if incubus else COOLDOWN) * rank.cooldown
	stats.move_speed = (INCUBUS.speed if incubus else SPEED) * rank.speed
	if leader:  # her own keep pace with her, ranks and gear included
		stats.move_speed = leader.stats.move_speed
	stats.dash_cooldown = rank.dash_cooldown
	ability_power = rank.ability_power * boost.get("damage", 1.0)
	stats.max_health *= boost.get("health", 1.0)
	stats.attack_damage *= boost.get("damage", 1.0)
	armour_colour = Loot.RARITIES[tier].colour  # tier, not team
	solid_armour = true
	stats.healing_charges = 0.0  # only heroes can heal
	super()
	caster.slots.clear()  # the computer hero's three, replaced by her tier's
	var pool := Caster.ai_pool()
	pool.shuffle()
	for i: int in rank.abilities:
		caster.slots.append(pool[i])
	_ability_wait = randf_range(1.5, 4.0)
	_model.scale = Vector3.ONE * SCALE
	if leader:
		_add_ally_ring()
	if not incubus:
		weapons.swap()  # to the prism or bow
	_shot_wait = randf_range(0.5, 2.0)


## Thrown down by whatever beat her, instead of kneeling.
func _collapse() -> void:
	ragdoll = Ragdoll.new()
	get_parent().add_child(ragdoll)
	ragdoll.take(_model, last_blow, velocity)
	set_physics_process(false)  # nothing left to steer
	add_to_group("fallen_minions")
	if _ring:
		_ring.visible = false


## Where her body lies.
func body_position() -> Vector3:
	return ragdoll.centre() if ragdoll else global_position


## Raises her where her body lies, at full health. The ragdoll took the old
## model apart, so she gets a new one.
func revive() -> void:
	if not down:
		return
	var at := body_position()
	var query := PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.5, at + Vector3.DOWN * 6.0, 1)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)
	at.y = floor_hit.position.y if not floor_hit.is_empty() else Arena.height_at(at.x, at.z)

	remove_from_group("fallen_minions")
	ragdoll.queue_free()
	ragdoll = null
	_model.queue_free()
	_build_model()
	_model.scale = Vector3.ONE * SCALE
	weapons.model = _model
	_model.show_weapon(weapons.using_blade)
	if _ring:
		_ring.visible = true
	target = null
	position = at
	_stay_inside_arena()
	restore()


## A ring at her feet, as her armour shows her tier and not her side.
func _add_ally_ring() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.39
	torus.outer_radius = 0.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.25, 0.55, 1.0)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.material_override = material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.05
	add_child(_ring)


## With no foe to fight, her own minions keep near the player.
func _follow() -> void:
	if not leader:
		return
	var to := leader.global_position - global_position
	to.y = 0.0
	if to.length() > FOLLOW_DISTANCE:
		facing_yaw = atan2(-to.x, -to.z)
		move_direction = _steer(to.normalized())


func _think(delta: float) -> void:
	if unaware:
		_idle(delta)
		return
	_pick_target()
	if target == null:
		if leader:
			_follow()
		else:
			_search()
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
	var reach := CLOSE_RANGE if incubus else 14.0
	var backing_off := not incubus and distance < 6.0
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
		elif caster.winding_up.locks_aim:
			aim_point = _locked_aim
		return
	if not caster.slots.is_empty():
		_ability_wait -= delta
		if _ability_wait <= 0.0 and sees and not weapons.is_swinging():
			_start_ability(distance)
			if caster.winding_up:
				return

	_shot_wait -= delta
	if incubus:
		wants_attack = distance < 2.4 and absf(offset.y) < Weapons.BLADE_MAX_HEIGHT_GAP
	elif sees and _shot_wait <= 0.0:
		# Drawn in close by an ability, she still has only her prism.
		wants_attack = true
		# Never sooner than the prism is ready, or the try would be wasted.
		_shot_wait = maxf(randf_range(2.6, 4.0) * TIERS[tier].cooldown,
				Weapons.BOW_INTERVAL * stats.attack_cooldown + 0.1)


## Where to aim so a shot of this speed meets the target. Aims for the middle of
## the body, so small targets are not overshot.
func _predict(speed: float) -> Vector3:
	var middle := target.global_position + Vector3.UP * target.body_height * AIM_HEIGHT
	var travel := Combat.muzzle(self).distance_to(middle) / speed
	# A dash is far faster than running and soon over, so it is not led in full.
	var run := Vector3(target.velocity.x, 0.0, target.velocity.z) \
			.limit_length(target.stats.move_speed)
	var time := Time.get_ticks_msec() / 1000.0
	var error := Vector3(sin(time * 2.3), sin(time * 3.1) * 0.5, cos(time * 1.7))
	return middle + run * travel * MINION_LEAD + error * MINION_AIM_ERROR


## Whether an ability is ready that is no use from here but would be up close.
func _wants_closer(distance: float) -> bool:
	return caster.slots.any(func(a) -> bool:
		return caster.is_ready(a) and not a.is_useful(self, distance) \
				and a.is_useful(self, CLOSE_RANGE))


## Dodges shots, closes in (incubus) or gets away (succubus).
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
			_plan_stealth()
			return
	if is_casting() or weapons.is_swinging() or not sees:
		return
	if incubus and distance > GAP_CLOSE.x and distance < GAP_CLOSE.y:
		move_direction = _steer(forward)
		wants_dash = true
		_plan_stealth()
	elif not incubus and distance < RETREAT and not _wants_closer(distance):
		move_direction = _steer(-forward)
		wants_dash = true
		_plan_stealth()
