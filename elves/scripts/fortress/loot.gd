extends RefCounted
## The loot table: how often each rarity drops and what an item of it can roll.
## An item is plain data, so it can be saved and sent to the host:
## {"slot": "helm", "rarity": 2, "bonuses": {"max_health": 16.0}}

## "weight" is the drop chance (they add up to 100), "lines" how many different
## stats an item has, "power" how large each one is.
const RARITIES := [
	{"name": "Common", "colour": Color(0.92, 0.92, 0.92), "weight": 55, "lines": 1, "power": 1.0},
	{"name": "Uncommon", "colour": Color(0.3, 0.85, 0.3), "weight": 27, "lines": 2, "power": 1.25},
	{"name": "Rare", "colour": Color(0.3, 0.55, 1.0), "weight": 12, "lines": 2, "power": 2.0},
	{"name": "Epic", "colour": Color(0.7, 0.35, 0.95), "weight": 5, "lines": 3, "power": 2.5},
	{"name": "Legendary", "colour": Color(1.0, 0.55, 0.1), "weight": 1, "lines": 4, "power": 3.0},
]

## Gear kind -> the name on the item.
const KINDS := {"helm": "Helm", "armor": "Armor", "pants": "Pants", "gloves": "Gloves",
		"boots": "Boots", "ring": "Ring", "amulet": "Amulet"}

## Stat id (as in stats.gd) -> [label, size of a Common roll]. A negative size
## means that lower is better.
const BONUSES := {
	"max_health": ["HP", 8.0],
	"max_stamina": ["Stamina", 8.0],
	"stamina_regen": ["Stamina regen /s", 0.5],
	"dash_distance": ["Dash distance", 0.25],
	"dash_cooldown": ["Dash cooldown s", -0.08],
	"attack_damage": ["% attack damage", 0.04],
	"attack_cooldown": ["% attack cooldown", -0.03],
	"block_charges": ["Block charge", 1.0],
	"parry_window": ["Parry window s", 0.01],
	"move_speed": ["Move speed", 0.2],
	"flight_speed": ["Flight speed", 0.3],
	"flight_cost": ["Flight cost /s", -1.0],
	"crit_chance": ["% crit chance", 0.02],
	"crit_damage": ["% crit damage", 0.1],
}
const PERCENT := ["attack_damage", "attack_cooldown", "crit_chance", "crit_damage"]
const BLOCK_CHARGE_RARITY := 3  # a whole charge is strong: Epic and up only
const SPREAD := 0.25            # a roll is this much above or below its size


## A new random item.
static func roll() -> Dictionary:
	var rarity := _roll_rarity()
	var pool := BONUSES.keys()
	if rarity < BLOCK_CHARGE_RARITY:
		pool.erase("block_charges")
	pool.shuffle()
	var bonuses := {}
	for id: String in pool.slice(0, RARITIES[rarity].lines):
		bonuses[id] = _amount(id, rarity, randf_range(1.0 - SPREAD, 1.0 + SPREAD))
	return {"slot": KINDS.keys().pick_random(), "rarity": rarity, "bonuses": bonuses}


static func _roll_rarity() -> int:
	var total := 0
	for rarity: Dictionary in RARITIES:
		total += rarity.weight
	var pick := randi() % total
	for i in RARITIES.size():
		pick -= RARITIES[i].weight
		if pick < 0:
			return i
	return 0


static func _amount(id: String, rarity: int, spread: float) -> float:
	if id == "block_charges":
		return 1.0
	return snappedf(BONUSES[id][1] * RARITIES[rarity].power * spread, 0.001)


## A copy holding only what could really have dropped, or {} if it is not an
## item: saves and friends are not trusted.
static func checked(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	var slot: Variant = value.get("slot")
	var rarity: Variant = value.get("rarity")
	var bonuses: Variant = value.get("bonuses")
	if not (slot is String and slot in KINDS and rarity is int and bonuses is Dictionary):
		return {}
	if rarity < 0 or rarity >= RARITIES.size():
		return {}
	var kept := {}
	for id: Variant in bonuses:
		if kept.size() >= RARITIES[rarity].lines:
			break
		if not (id is String and id in BONUSES and bonuses[id] is float):
			continue
		if id == "block_charges" and rarity < BLOCK_CHARGE_RARITY:
			continue
		var low := _amount(id, rarity, 1.0 - SPREAD)
		var high := _amount(id, rarity, 1.0 + SPREAD)
		kept[id] = clampf(bonuses[id], minf(low, high), maxf(low, high))
	return {"slot": slot, "rarity": rarity, "bonuses": kept}


static func title(item: Dictionary) -> String:
	return "%s %s" % [RARITIES[item.rarity].name, KINDS[item.slot]]


static func colour(item: Dictionary) -> Color:
	return RARITIES[item.rarity].colour


## One line per bonus, e.g. "+16 HP" or "-4.5% attack cooldown".
static func describe(item: Dictionary) -> String:
	var lines := PackedStringArray()
	for id: String in item.bonuses:
		var amount: float = item.bonuses[id] * (100.0 if id in PERCENT else 1.0)
		var number := String.num(absf(amount), 2 if absf(amount) < 1.0 else 1).trim_suffix(".0")
		var label: String = BONUSES[id][0]
		var gap := "" if label.begins_with("%") else " "
		lines.append(("-" if amount < 0.0 else "+") + number + gap + label)
	return "\n".join(lines)


## A small square of the rarity colour, for drop-down lists.
static func icon(item: Dictionary) -> Texture2D:
	var image := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	image.fill(colour(item))
	return ImageTexture.create_from_image(image)
