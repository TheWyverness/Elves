extends Node
## Ember aura while it lasts. Only the game's host ever makes one. Unlike
## Inferno, neither a stun nor the shield puts it out.

const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")

const FLICKER := 0.25  # how often it is redrawn

var ability: Resource  # ember_aura_ability.gd
var caster: Node3D
var momentum := false  # judged when cast

var _burnt := 0
var _burn_wait := 0.3
var _flicker_wait := 0.0


func _physics_process(delta: float) -> void:
	if caster.down or caster.fight_over:
		queue_free()
		return
	_flicker_wait -= delta
	if _flicker_wait <= 0.0:
		_flicker_wait += FLICKER
		Effects.motes(caster, caster.position, ability.radius, ability.colour)
	_burn_wait -= delta
	if _burn_wait > 0.0:
		return
	_burn_wait += ability.interval
	_burnt += 1
	for target in Combat.targets_in_arc(caster, 0.0, ability.radius, TAU):
		var from: Vector3 = caster.global_position - target.global_position
		target.take_hit(ability.damage * caster.ability_power, caster, from, false, ability.knockback,
				false, momentum, Combat.Blow.BLAST, true)
	if _burnt >= ability.burns:
		queue_free()
