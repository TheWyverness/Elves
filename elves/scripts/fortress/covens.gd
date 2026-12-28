extends RefCounted
## The player's minions. A coven is like a platoon of one kind of minion. Both
## are plain data, so they can be saved:
## {"kind": "succubus", "name": "The Ashen Veil",
##         "minions": [{"name": "Lilith", "tier": 0, "ranged": false,
##                 "battles": 0, "kills": 0}]}
## A tier is an index into Loot.RARITIES. "ranged" is the player's choice of bow
## over blade. A minion's sex follows from her or his
## kind, so it is not stored. "battles" counts the battles fought to the end, and
## "kills" the enemies this minion has dealt the last hit to.

const Loot := preload("res://scripts/fortress/loot.gd")

const MAX_COVENS := 2
const MAX_MINIONS := 10  # in each coven
const NAME_LENGTH := 32  # the longest minion or coven name

const KINDS := {
	"succubus": {"name": "Succubus", "plural": "Succubi", "sex": "Female"},
	"incubus": {"name": "Incubus", "plural": "Incubi", "sex": "Male"},
}

const MINION_NAMES := {
	"succubus": ["Lilith", "Seraphine", "Morrigan", "Vespera", "Nyx", "Isolde", "Ravenna",
			"Calista", "Belladonna", "Lucretia", "Mirelle", "Zephyra", "Ysolde", "Carmilla",
			"Delphine", "Evadne", "Saskia", "Thessaly", "Ondine", "Rowena", "Sabine",
			"Vionnet", "Elowen", "Maelis"],
	"incubus": ["Azrael", "Corvin", "Lucan", "Dorian", "Malachar", "Severin", "Kael",
			"Ambrose", "Varric", "Thorne", "Caspian", "Draven", "Orpheus", "Ronan",
			"Alaric", "Belisar", "Evander", "Lazarus", "Mordecai", "Ilric", "Tiberon",
			"Vaelen", "Silas", "Gideon"],
}

# A coven name is "The <first> <second>".
const COVEN_FIRST := ["Ashen", "Crimson", "Hollow", "Midnight", "Thorned", "Silver",
		"Obsidian", "Whispering", "Ember", "Frostbound", "Veiled", "Gilded"]
const COVEN_SECOND := ["Veil", "Talons", "Circle", "Choir", "Crown", "Wings", "Court",
		"Rose", "Fang", "Flame", "Shadow", "Host"]


## A name for a new minion that none of the taken ones has. Once every name is
## in use they come round again with a number.
static func minion_name(kind: String, taken: Array) -> String:
	var pool: Array = MINION_NAMES[kind]
	var free := pool.filter(func(n: String) -> bool: return not n in taken)
	if not free.is_empty():
		return free.pick_random()
	var base: String = pool.pick_random()
	var number := 2
	while "%s %d" % [base, number] in taken:
		number += 1
	return "%s %d" % [base, number]


static func coven_name(taken: Array) -> String:
	var result := ""
	while result == "" or result in taken:
		result = "The %s %s" % [COVEN_FIRST.pick_random(), COVEN_SECOND.pick_random()]
	return result


## A typed name without stray spaces and not too long. May be empty.
static func clean_name(text: String) -> String:
	return text.strip_edges().left(NAME_LENGTH).strip_edges()


## A copy of saved covens holding only what makes sense: at most one coven of
## each kind and MAX_COVENS in all.
static func checked(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	var seen := {}
	for coven: Variant in value:
		if result.size() >= MAX_COVENS:
			break
		if not coven is Dictionary:
			continue
		var kind: Variant = coven.get("kind")
		var title: Variant = coven.get("name")
		var members: Variant = coven.get("minions")
		if not (kind is String and kind in KINDS and not kind in seen
				and title is String and members is Array):
			continue
		var minions: Array[Dictionary] = []
		for minion: Variant in members:
			if not minion is Dictionary:
				continue
			var called: Variant = minion.get("name")
			var tier: Variant = minion.get("tier")
			# Saves from before battles were counted have none.
			var fought: Variant = minion.get("battles", 0)
			var slain: Variant = minion.get("kills", 0)
			if called is String and tier is int and tier >= 0 and tier < Loot.RARITIES.size():
				# Saves from before the choice keep how each one used to fight:
				# succubi took turns at blade and bow, incubi used the blade.
				var bow: Variant = minion.get("ranged",
						kind == "succubus" and minions.size() % 2 == 1)
				minions.append({"name": clean_name(called), "tier": tier,
						"ranged": bow == true,
						"battles": maxi(fought, 0) if fought is int else 0,
						"kills": maxi(slain, 0) if slain is int else 0})
		seen[kind] = true
		result.append({"kind": kind, "name": clean_name(title), "minions": minions})
	return result
