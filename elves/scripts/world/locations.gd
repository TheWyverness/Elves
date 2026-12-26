extends RefCounted
## Places on the world map. "hero" is at most one; "melee"/"ranged" count minions.

const ALL: Array[Dictionary] = [
	{"id": "training", "name": "Training yard", "kind": "camp", "at": Vector2(0.12, 0.78), "hero": false, "melee": 0, "ranged": 0},
	{"id": "duel", "name": "Duelling ground", "kind": "camp", "at": Vector2(0.27, 0.62), "hero": true, "melee": 0, "ranged": 0},
	{"id": "oakhaven", "name": "Oakhaven", "kind": "village", "at": Vector2(0.36, 0.82), "hero": false, "melee": 4, "ranged": 2},
	{"id": "watchtower", "name": "Broken watchtower", "kind": "ruin", "at": Vector2(0.18, 0.34), "hero": false, "melee": 2, "ranged": 5},
	{"id": "crypt", "name": "Sunken crypt", "kind": "dungeon", "at": Vector2(0.47, 0.45), "hero": false, "melee": 10, "ranged": 2},
	{"id": "silverport", "name": "Silverport", "kind": "city", "at": Vector2(0.68, 0.74), "hero": true, "melee": 4, "ranged": 3},
	{"id": "mine", "name": "Ember mine", "kind": "dungeon", "at": Vector2(0.63, 0.24), "hero": false, "melee": 11, "ranged": 5},
	{"id": "keep", "name": "Obsidian keep", "kind": "dungeon", "at": Vector2(0.86, 0.36), "hero": true, "melee": 8, "ranged": 4},
]


static func find(id: String) -> Dictionary:
	for place in ALL:
		if place.id == id:
			return place
	return ALL[1]
