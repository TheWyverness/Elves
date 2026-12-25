extends Resource
## One ability. The numbers live in the .tres files in res://abilities.
## Resources are shared, so cooldowns are kept by the caster, not in here.

@export var display_name := ""
@export var colour := Color.WHITE
@export var cooldown := 5.0
@export var ai_windup := 0.3
@export var sound := ""
## How far an unblocked hit knocks the target back.
@export var knockback := 1.4


## Aimed abilities are held to show their path and released to fire.
func is_aimed() -> bool:
	return false


## Whether the computer should bother using it from here.
func is_useful(_caster: Node3D, _distance: float) -> bool:
	return true


## Each kind of ability replaces this.
func use(_caster: Node3D, _aim_point: Vector3) -> void:
	pass
