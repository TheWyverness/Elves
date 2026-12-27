extends RefCounted
## Everything a character can be set up with besides abilities. Add an entry to a
## list here and it appears in the Scholar.

const CHARACTERS := {"wyverness": "Wyverness", "elsavier": "Elsavier"}

## The slots in GEAR that hold weapons. An empty one means the basic weapon,
## with no bonuses, so a hero can always attack.
const WEAPON_SLOTS: Array[String] = ["melee", "ranged"]

## Slot id -> [label, the kind of item that fits]. The items themselves are
## random drops: see loot.gd.
const GEAR := {
	"melee": ["Melee", "sword"],
	"ranged": ["Ranged", "bow"],
	"helm": ["Helm", "helm"],
	"armor": ["Armor", "armor"],
	"pants": ["Pants", "pants"],
	"gloves": ["Gloves", "gloves"],
	"boots": ["Boots", "boots"],
	"ring_1": ["Ring", "ring"],
	"ring_2": ["Ring", "ring"],
	"amulet": ["Amulet", "amulet"],
}
