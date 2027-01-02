extends RefCounted
## The gameplay stats of a hero. There are no levels or attributes: a stat is its
## base value, plus bought upgrades, plus whatever the gear adds.

const Equipment := preload("res://scripts/fortress/equipment.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Weapons := preload("res://scripts/weapons.gd")

const MAX_RANK := 999       # upgrades per stat, unless it reaches its limit first
const FIRST_COST := 50      # Crystals for rank 1
const COST_GROWTH := 2    # and each rank after costs this many times the last
const COST_CAP := 1000000000000  # keeps very high ranks from overflowing

## Id -> label, base value, change per rank the lowest allowed value and, where
## more would break the game, the highest.
## Attack damage and cooldown are multipliers, shared by the blade and both ranged weapons.
const DEFS := {
	"max_health": {"label": "HP", "base": 100.0, "step": 8.0, "min": 1.0},
	# Kept as a fraction so that ranks add up; only whole charges can be used.
	"healing_charges": {"label": "Healing Charges", "base": 2.0, "step": 0.15, "min": 0.0, "max": 5.0},
	"max_stamina": {"label": "Stamina", "base": 100.0, "step": 8.0, "min": 1.0},
	"stamina_regen": {"label": "Stamina regen", "base": 7.0, "step": 0.5, "min": 0.0},
	"dash_distance": {"label": "Dash distance", "base": 5.04, "step": 0.25, "min": 0.0, "max": 12.0},
	"dash_cooldown": {"label": "Dash cooldown", "base": 2.2, "step": -0.08, "min": 0.5},
	"attack_damage": {"label": "Attack damage", "base": 1.0, "step": 0.04, "min": 0.0},
	"attack_cooldown": {"label": "Attack cooldown", "base": 1.0, "step": -0.03, "min": 0.6},
	# A fraction per rank, as with Healing Charges.
	"block_charges": {"label": "Block charges", "base": 4.0, "step": 0.25, "min": 1.0, "max": 20.0},
	"parry_window": {"label": "Parry window", "base": 0.15, "step": 0.01, "min": 0.05, "max": 0.4},
	"move_speed": {"label": "Move speed", "base": 7.0, "step": 0.2, "min": 1.0, "max": 14.0},
	"flight_speed": {"label": "Flight speed", "base": 9.8, "step": 0.3, "min": 1.0, "max": 20.0},
	"flight_cost": {"label": "Flight cost", "base": 16.0, "step": -1.0, "min": 4.0},
	"crit_chance": {"label": "Crit chance", "base": 0.05, "step": 0.03, "min": 0.0, "max": 1.0},
	"crit_damage": {"label": "Crit damage", "base": 1.5, "step": 0.1, "min": 1.0},
}


const DEFAULT_HERO := "wyverness"
## Hero id -> name, body size (times the usual capsule), voice pitch and the base
## stats that differ from DEFS. A hero with a "realm" belongs to its places: it
## is not picked at random elsewhere.
const HEROES := {
	"wyverness": {"label": "Wyverness", "radius": 1.0, "height": 1.0,
			"base": {}},
	"elsavier": {"label": "Elsavier", "radius": 1.12, "height": 1.05,
			"base": {
				# Tougher...
				"max_health": 135.0, "attack_damage": 1.15, "block_charges": 6.0,
				# ...and less agile.
				"max_stamina": 80.0, "stamina_regen": 6.0, "dash_distance": 4.2,
				"dash_cooldown": 2.6, "move_speed": 6.4, "flight_speed": 8.4,
				"flight_cost": 20.0,
			}},
	"huntress": {"label": "Elven Huntress", "radius": 1.0, "height": 1.0,
			"realm": "isles", "base": {}},
}


static func base(id: String, hero := DEFAULT_HERO) -> float:
	return HEROES[hero].base.get(id, DEFS[id].base)


## Saves and friends are not trusted to name a real hero.
static func checked_hero(value: Variant) -> String:
	return value if value is String and HEROES.has(value) else DEFAULT_HERO


## Every stat of a hero for these upgrade ranks and worn gear (slot -> item, see
## loot.gd). "hero" in the result says which hero they belong to, and "ranged"
## which kind of ranged weapon is in hand.
static func compute(upgrades := {}, gear := {}, hero := DEFAULT_HERO) -> Dictionary:
	var values := {"hero": hero, "ranged": gear.get("ranged", {}).get("slot", "bow")}
	for id: String in DEFS:
		values[id] = base(id, hero) + DEFS[id].step * upgrades.get(id, 0)
	for item: Dictionary in gear.values():
		for id: String in item.bonuses:
			values[id] += item.bonuses[id]
	for id: String in DEFS:
		values[id] = clampf(values[id], DEFS[id].min, DEFS[id].get("max", INF))
	return values


## Only known stats with sensible ranks: saves and friends are not trusted.
static func checked_upgrades(value: Variant) -> Dictionary:
	var checked := {}
	if value is Dictionary:
		for id: String in DEFS:
			if value.get(id) is int:
				var most := 0
				for hero: String in HEROES:
					most = maxi(most, max_rank(id, hero))
				checked[id] = clampi(value[id], 0, most)
	return checked


static func checked_gear(value: Variant) -> Dictionary:
	var checked := {}
	if value is Dictionary:
		for slot: String in Equipment.GEAR:
			var item := Loot.checked(value.get(slot))
			if not item.is_empty() and Equipment.fits(slot, item.slot):
				checked[slot] = item
	return checked


## The most ranks worth buying: a stat stops where it reaches its limit.
static func max_rank(id: String, hero := DEFAULT_HERO) -> int:
	var def: Dictionary = DEFS[id]
	var limit: float = def.get("max", INF) if def.step > 0.0 else def.min
	if is_inf(limit) or (def.step > 0.0 and not def.has("max")):
		return MAX_RANK
	return mini(ceili((limit - base(id, hero)) / def.step - 0.001), MAX_RANK)


## Whether another rank would change nothing, because gear counts too.
static func at_limit(id: String, value: float) -> bool:
	var def: Dictionary = DEFS[id]
	if def.step < 0.0:
		return value <= def.min + 0.0001
	return value >= def.get("max", INF) - 0.0001


## The cost of the rank after this one, or 0 if there is none.
static func cost(id: String, rank: int, hero := DEFAULT_HERO) -> int:
	if rank >= max_rank(id, hero):
		return 0
	return roundi(minf(FIRST_COST * pow(COST_GROWTH, rank), COST_CAP))


## The whole charges a Healing or block charges value is worth, rounding down. The small
## margin stops float error turning an exact whole number into one less.
static func whole_charges(value: float) -> int:
	return floori(value + 0.0001)


## A stat as the character screens show it.
static func text(id: String, value: float) -> String:
	match id:
		"healing_charges", "block_charges":  # usable charges, then the running total
			return "%d (%.2f)" % [whole_charges(value), value]
		"attack_damage":  # blade / ranged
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
