extends RefCounted
## Everything a character can be set up with besides abilities. Gear has no
## stats yet: add a name to a list here and it appears in the Scholar.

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
