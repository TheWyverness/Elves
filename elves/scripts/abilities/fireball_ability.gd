extends "res://scripts/abilities/projectile_ability.gd"
## A slow ball of fire that bursts on whatever it meets, or at the end of its
## range, and burns every enemy near the burst. Cover shields from it.

const FireballShot := preload("res://scripts/abilities/fireball_shot.gd")

@export var blast_radius := 3.5


func use(caster: Node3D, aim_point: Vector3) -> void:
	var shot := FireballShot.new()
	shot.blast_radius = blast_radius
	shot.look = "fireball"
	_launch(shot, caster, aim_point)
