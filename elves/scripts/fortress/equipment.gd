extends RefCounted
## Everything a character can be set up with besides abilities. Add a name to a
## list here and it appears in the Scholar; give it bonuses in BONUSES.

const CHARACTERS := {"wyverness": "Wyverness"}

const WEAPON_SLOTS := {"melee": "Melee", "ranged": "Ranged"}
const WEAPONS := {"melee": ["Sword"], "ranged": ["Bow"]}

## Slot id -> [label, the kind of item that fits]. The items themselves are
## random drops: see loot.gd.
const GEAR := {
	"helm": ["Helm", "helm"],
	"armor": ["Armor", "armor"],
	"pants": ["Pants", "pants"],
	"gloves": ["Gloves", "gloves"],
	"boots": ["Boots", "boots"],
	"ring_1": ["Ring", "ring"],
	"ring_2": ["Ring", "ring"],
	"amulet": ["Amulet", "amulet"],
}
