extends Node
## Inferno while it burns. Only the game's host ever makes one.

const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")

const FLICKER := 0.2  # how often the cone is redrawn

var ability: Resource  # inferno_ability.gd
var caster: Node3D
var momentum := false  # judged when cast

var _burnt := 0
var _burn_wait := 0.0
var _flicker_wait := 0.0


func _physics_process(delta: float) -> void:
	if caster.down or caster.fight_over or caster.is_stunned() or caster.guard.raised:
		queue_free()
		return
	var arc := deg_to_rad(ability.arc_degrees)
	_flicker_wait -= delta
	if _flicker_wait <= 0.0:
		_flicker_wait += FLICKER
		var colour: Color = ability.colour.lightened(randf() * 0.35)
		Effects.fan(caster, ability.reach * randf_range(0.9, 1.0), arc, colour, true)
	_burn_wait -= delta
	if _burn_wait > 0.0:
		return
	_burn_wait += ability.interval
	_burnt += 1
	for target in Combat.targets_in_arc(caster, caster.facing_yaw, ability.reach, arc):
		var from: Vector3 = caster.global_position - target.global_position
		# Remote: parrying a flame blocks it but does not stun the caster.
		target.take_hit(ability.damage * caster.ability_power, caster, from, false, ability.knockback, false,
				momentum, Combat.Blow.BLAST, true)
	if _burnt >= ability.burns:
		queue_free()
