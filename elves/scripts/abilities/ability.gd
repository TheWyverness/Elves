extends Resource
## One ability. The numbers live in the .tres files in res://abilities.
## Resources are shared, so cooldowns are kept by the caster, not in here.

@export var display_name := ""
## Every ability must have one. New ones: pick it in the .tres file.
@export_enum("Melee", "Archery", "Arcane", "Fire", "Ice", "Electric", "Focus") var affinity := ""
@export var colour := Color.WHITE
@export var cooldown := 5.0
@export var ai_windup := 0.3
@export var sound := ""
## How far an unblocked hit knocks the target back.
@export var knockback := 1.4
## Whether computer heroes and minions may be given it.
@export var ai_usable := true
## A computer fighter fixes its aim when the wind-up starts, so it can be stepped out of.
@export var locks_aim := false


## Aimed abilities are held to show their path and released to fire.
func is_aimed() -> bool:
	return false


## Whether a person holds the key to see where it will land and releases to use it.
func is_held() -> bool:
	return is_aimed()


## Whether it would do anything if released now. If not, a person keeps it and
## its cooldown.
func can_use(_caster: Node3D, _aim_point: Vector3) -> bool:
	return true


## Draws where a held ability will land.
func show_preview(_preview: Node3D, _caster: Node3D, _yaw: float, _aim_point: Vector3) -> void:
	pass


## Whether the computer should bother using it from here.
func is_useful(_caster: Node3D, _distance: float) -> bool:
	return true


## Each kind of ability replaces this.
func use(_caster: Node3D, _aim_point: Vector3) -> void:
	pass
