extends "res://scripts/abilities/ability.gd"
## A missile that seeks the nearest enemy hero, or with none in the battle, the
## nearest enemy minion. It turns only so fast, so a dash or cover beats it.

const Combat := preload("res://scripts/combat.gd")
const Missile := preload("res://scripts/abilities/missile_shot.gd")

@export var damage := 16.0
@export var speed := 16.0
@export var turn_rate := 3.0  # radians a second
@export var max_range := 45.0  # of flight


func is_useful(_caster: Node3D, distance: float) -> bool:
	return distance > 3.0 and distance < 30.0


func use(caster: Node3D, aim_point: Vector3) -> void:
	var from := Combat.muzzle(caster)
	var shot := Missile.new()
	shot.quarry = seek(caster)
	var ahead := from.direction_to(shot.quarry.global_position + Vector3.UP
			if shot.quarry else aim_point)
	shot.direction = (ahead + Vector3.UP * 0.35).normalized() if shot.quarry else ahead
	shot.shooter = caster
	shot.momentum = caster.has_momentum()
	shot.damage = damage * caster.ability_power
	shot.speed = speed
	shot.turn_rate = turn_rate
	shot.max_range = max_range
	shot.radius = 0.25
	shot.push = knockback
	shot.is_spell = true
	shot.look = "missile"
	shot.colour = colour
	shot.position = from
	caster.get_parent().add_child(shot)


## The nearest enemy hero in reach; failing that, the nearest other enemy. Those
## who have not noticed the player yet are left alone.
func seek(caster: Node3D) -> Node3D:
	var best: Node3D = null
	var best_hero := false
	var best_distance := max_range
	for target: Node3D in caster.get_tree().get_nodes_in_group("hittable"):
		if target.team == caster.team or target.get("unaware") == true \
				or Combat.hidden(target, caster.team):
			continue
		var minion: Variant = target.get("is_minion")  # scarecrows have none
		var hero: bool = minion != null and not minion
		var distance := caster.global_position.distance_to(target.global_position)
		if distance > max_range or (best_hero and not hero):
			continue
		if distance < best_distance or (hero and not best_hero):
			best = target
			best_hero = hero
			best_distance = distance
	return best
