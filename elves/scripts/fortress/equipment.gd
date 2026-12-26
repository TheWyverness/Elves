extends RefCounted
## Everything a character can be set up with besides abilities. Add a name to a
## list here and it appears in the Scholar; give it bonuses in BONUSES.

const CHARACTERS := {"wyverness": "Wyverness"}

const WEAPON_SLOTS := {"melee": "Melee", "ranged": "Ranged"}
const WEAPONS := {"melee": ["Sword"], "ranged": ["Bow"]}

## Slot id -> [label, items]. An empty choice is always offered too.
const GEAR := {
	"helm": ["Helm", ["Plain helm"]],
	"armor": ["Armor", ["Plain armor"]],
	"pants": ["Pants", ["Plain pants"]],
	"gloves": ["Gloves", ["Plain gloves"]],
	"boots": ["Boots", ["Plain boots"]],
	"ring_1": ["Ring", ["Plain ring"]],
	"ring_2": ["Ring", ["Plain ring"]],
	"amulet": ["Amulet", ["Plain amulet"]],
}

## Item name -> {stat id: amount added}, using the ids and units in stats.gd.
## Gear only ever changes gameplay stats. The plain items add nothing, e.g.
## "Swift boots": {"move_speed": 0.5, "dash_cooldown": -0.1}
const BONUSES := {}
