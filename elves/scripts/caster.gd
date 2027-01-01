extends RefCounted
## One fighter's abilities: which she has, their cooldowns and any wind-up.

const Ability := preload("res://scripts/abilities/ability.gd")
const Sound := preload("res://scripts/sound.gd")

const ALL: Array[Ability] = [
	preload("res://abilities/firebolt.tres"),
	preload("res://abilities/frost_lance.tres"),
	preload("res://abilities/cleave.tres"),
	preload("res://abilities/ground_slam.tres"),
	preload("res://abilities/arrow_rain.tres"),
	preload("res://abilities/inferno.tres"),
	preload("res://abilities/shield_bash.tres"),
	preload("res://abilities/chain_lightning.tres"),
	preload("res://abilities/resurrection.tres"),  # new ones go last: saves hold numbers
	preload("res://abilities/multi_shot.tres"),
	preload("res://abilities/fireball.tres"),
	preload("res://abilities/blizzard.tres"),
	preload("res://abilities/magic_missile.tres"),
	preload("res://abilities/lightning.tres"),
	preload("res://abilities/war_cry.tres"),
	preload("res://abilities/ember_aura.tres"),
]

var slots: Array[Ability] = []
var winding_up: Ability  # null unless a wind-up is in progress

var _cooldowns := {}  # Ability -> seconds left
var _windup_left := 0.0


## The abilities the computer's fighters choose from.
static func ai_pool() -> Array:
	return ALL.filter(func(a: Ability) -> bool: return a.ai_usable)


func is_ready(ability: Ability) -> bool:
	return _cooldowns.get(ability, 0.0) <= 0.0


## 1 just after casting, falling to 0 when ready again.
func cooldown_fraction(ability: Ability) -> float:
	return maxf(_cooldowns.get(ability, 0.0), 0.0) / ability.cooldown


## For guests, who are told the cooldowns instead of counting them.
func set_cooldown_fraction(ability: Ability, fraction: float) -> void:
	_cooldowns[ability] = fraction * ability.cooldown


func cast(caster: Node3D, ability: Ability, aim_point: Vector3) -> void:
	_cooldowns[ability] = ability.cooldown
	Sound.play(ability.sound)
	ability.use(caster, aim_point)


## For the computer, which gives a warning before each cast.
func begin_windup(ability: Ability) -> void:
	winding_up = ability
	_windup_left = ability.ai_windup


func cancel() -> void:
	winding_up = null


func tick(delta: float, caster: Node3D, aim_point: Vector3) -> void:
	for ability: Ability in _cooldowns:
		_cooldowns[ability] -= delta
	if winding_up:
		_windup_left -= delta
		if _windup_left <= 0.0:
			var ability := winding_up
			winding_up = null
			cast(caster, ability, aim_point)


## Puts the next unused ability into a slot.
func cycle(slot: int) -> void:
	var index := ALL.find(slots[slot])
	for step in range(1, ALL.size()):
		var candidate := ALL[(index + step) % ALL.size()]
		if candidate not in slots:
			slots[slot] = candidate
			return
