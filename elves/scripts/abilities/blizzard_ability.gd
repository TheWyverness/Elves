extends "res://scripts/abilities/arrow_rain_ability.gd"
## Ice spikes rain on a chosen spot several times over, slowing those they hit.

const Ice := preload("res://scripts/ability_effects.gd")


func volley_effects(caster: Node3D, at: Vector3) -> void:
	Ice.ice(caster, at, radius, colour)
	Sound.play("frost")


func blow() -> Combat.Blow:
	return Combat.Blow.PIERCE
