extends RefCounted
## The gameplay stats of a hero. There are no levels or attributes: a stat is its
## base value, plus bought upgrades, plus whatever the gear adds.

const Equipment := preload("res://scripts/fortress/equipment.gd")
const Weapons := preload("res://scripts/weapons.gd")

const MAX_RANK := 5         # upgrades per stat
const FIRST_COST := 50      # Crystals for rank 1
const COST_PER_RANK := 25   # and this much more for each rank after

## Id -> label, base value, change per rank and the lowest allowed value.
## Attack damage and cooldown are multipliers, shared by blade and bow.
const DEFS := {
	"max_health": {"label": "HP", "base": 100.0, "step": 8.0, "min": 1.0},
	"max_stamina": {"label": "Stamina", "base": 100.0, "step": 8.0, "min": 1.0},
	"stamina_regen": {"label": "Stamina regen", "base": 7.0, "step": 0.5, "min": 0.0},
	"dash_distance": {"label": "Dash distance", "base": 5.04, "step": 0.25, "min": 0.0},
	"dash_cooldown": {"label": "Dash cooldown", "base": 1.5, "step": -0.08, "min": 0.5},
	"attack_damage": {"label": "Attack damage", "base": 1.0, "step": 0.04, "min": 0.0},
	"attack_cooldown": {"label": "Attack cooldown", "base": 1.0, "step": -0.03, "min": 0.7},
	"block_charges": {"label": "Block charges", "base": 4.0, "step": 1.0, "min": 1.0},
	"parry_window": {"label": "Parry window", "base": 0.22, "step": 0.01, "min": 0.05},
	"move_speed": {"label": "Move speed", "base": 7.0, "step": 0.2, "min": 1.0},
	"flight_speed": {"label": "Flight speed", "base": 9.8, "step": 0.3, "min": 1.0},
	"flight_cost": {"label": "Flight cost", "base": 16.0, "step": -1.0, "min": 4.0},
	"crit_chance": {"label": "Crit chance", "base": 0.05, "step": 0.03, "min": 0.0},
	"crit_damage": {"label": "Crit damage", "base": 1.5, "step": 0.1, "min": 1.0},
}


## Every stat for these upgrade ranks and worn gear (slot -> item name).
static func compute(upgrades := {}, gear := {}) -> Dictionary:
	var values := {}
	for id: String in DEFS:
		values[id] = DEFS[id].base + DEFS[id].step * upgrades.get(id, 0)
	for item: String in gear.values():
		var bonuses: Dictionary = Equipment.BONUSES.get(item, {})
		for id: String in bonuses:
			values[id] += bonuses[id]
	for id: String in DEFS:
		values[id] = maxf(values[id], DEFS[id].min)
	values.block_charges = roundi(values.block_charges)
	values.crit_chance = minf(values.crit_chance, 1.0)
	return values


## Only known stats with sensible ranks: saves and friends are not trusted.
static func checked_upgrades(value: Variant) -> Dictionary:
	var checked := {}
	if value is Dictionary:
		for id: String in DEFS:
			if value.get(id) is int:
				checked[id] = clampi(value[id], 0, MAX_RANK)
	return checked


static func checked_gear(value: Variant) -> Dictionary:
	var checked := {}
	if value is Dictionary:
		for slot: String in Equipment.GEAR:
			var item: Variant = value.get(slot)
			if item is String and item in Equipment.GEAR[slot][1]:
				checked[slot] = item
	return checked


## The cost of the rank after this one, or 0 if there is none.
static func cost(rank: int) -> int:
	return 0 if rank >= MAX_RANK else FIRST_COST + COST_PER_RANK * rank


## A stat as the character screens show it.
static func text(id: String, value: float) -> String:
	match id:
		"attack_damage":  # blade / bow
			return "%.1f / %.1f" % [Weapons.BLADE_DAMAGE * value, Weapons.BOW_DAMAGE * value]
		"attack_cooldown":
			return "%.2f / %.2f s" % [Weapons.BLADE_INTERVAL * value, Weapons.BOW_INTERVAL * value]
		"dash_cooldown", "parry_window":
			return "%.2f s" % value
		"dash_distance":
			return "%.2f m" % value
		"move_speed", "flight_speed":
			return "%.1f m/s" % value
		"stamina_regen", "flight_cost":
			return "%.1f /s" % value
		"crit_chance", "crit_damage":
			return "%d%%" % roundi(value * 100.0)
		_:
			return str(roundi(value))
