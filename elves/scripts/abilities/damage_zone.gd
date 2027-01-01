extends Node
## The part of Arrow rain and Blizzard that carries on after the cast. It is a child of the
## match, so it pauses and ends with it. Only the game's host ever makes one.

const Combat := preload("res://scripts/combat.gd")

const MAX_HEIGHT_GAP := 6.0  # arrows from above reach a flyer too

var ability: Resource  # arrow_rain_ability.gd or one that extends it
var caster: Node3D
var at := Vector3.ZERO
var momentum := false  # judged when cast
var ticks := 1
var wait := 0.0
var interval := 0.5


static func in_circle(target: Node3D, centre: Vector3, radius: float) -> bool:
	var offset := target.global_position - centre
	return Vector2(offset.x, offset.z).length() - target.body_radius <= radius \
			and absf(offset.y) <= MAX_HEIGHT_GAP


func _physics_process(delta: float) -> void:
	wait -= delta
	if wait > 0.0:
		return
	wait += interval
	ticks -= 1
	ability.volley_effects(caster, at)
	for target: Node3D in get_tree().get_nodes_in_group("hittable"):
		if target.team == caster.team or not in_circle(target, at, ability.radius):
			continue
		# The shield must face the archer.
		var from: Vector3 = caster.global_position - target.global_position
		var result: Combat.Result = target.take_hit(ability.damage * caster.ability_power, caster, from, false, ability.knockback, false,
				momentum, ability.blow(), true)
		if result == Combat.Result.HIT and ability.slow_time > 0.0:
			target.slow(ability.slow_time)
	if ticks <= 0:
		queue_free()
