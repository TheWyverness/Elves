extends RefCounted
## Places on the world map. "kind" is only the look of the map marker. "battle"
## is how the fight goes:
##   "arena" (the default): a mirrored arena with every enemy there at the start.
##       "hero" is at most one; "melee"/"ranged"/"incubus" count minions.
##   "defense": the same arena, with "groups" arriving one wave at a time.
##   "exploration": open country, with "groups" each camped somewhere in it.
##       Camps nearest the way in come first. A group's "band" may make it a
##       "patrol", which walks a loop, or an "ambush", which lies hidden until
##       walked into. Without one it is a camp.
## A group may hold "melee", "ranged", "incubus" and "hero". Never more than one hero in all.
## "description" is the flavour text shown when the place is picked.
## "biome" is a key of Arena.BIOMES; a place without one picks at random.

const ALL: Array[Dictionary] = [
	{"id": "training", "name": "Training yard", "description": "Straw targets and open ground. A safe place to practise.",
		"kind": "camp", "at": Vector2(0.12, 0.78), "hero": false, "melee": 0, "ranged": 0, "biome": "meadow"},
	{"id": "duel", "name": "Duelling ground", "description": "A ring where one rival waits to face you alone.",
		"kind": "camp", "at": Vector2(0.27, 0.62), "hero": true, "melee": 0, "ranged": 0},
	{"id": "oakhaven", "name": "Oakhaven", "description": "A quiet village under attack. Hold the square until the raiders stop coming.",
		"kind": "village", "at": Vector2(0.36, 0.82), "biome": "meadow",
		"battle": "defense", "groups": [
			{"melee": 3}, {"melee": 3, "ranged": 2}, {"melee": 2, "ranged": 3, "incubus": 2}]},
	{"id": "watchtower", "name": "Broken watchtower", "description": "A fallen tower in the snow. Hunt down the bands camped around it.",
		"kind": "ruin", "at": Vector2(0.18, 0.34), "biome": "snow",
		"battle": "exploration", "groups": [
			{"melee": 2, "ranged": 1}, {"ranged": 3}, {"melee": 3, "ranged": 2},
			{"band": "patrol", "melee": 2, "ranged": 1}, {"band": "ambush", "melee": 3}]},
	{"id": "crypt", "name": "Sunken crypt", "description": "Something stirs below the water line. Survive what climbs out of the dark.",
		"kind": "dungeon", "at": Vector2(0.47, 0.45), "biome": "dungeon",
		"battle": "defense", "groups": [
			{"melee": 4}, {"melee": 4, "ranged": 2}, {"melee": 6, "ranged": 2}, {"melee": 3, "ranged": 4, "incubus": 3}]},
	{"id": "silverport", "name": "Silverport", "description": "A desert port held by a rival hero and their retinue.",
		"kind": "city", "at": Vector2(0.68, 0.74), "hero": true, "melee": 3, "ranged": 3, "incubus": 1, "biome": "desert"},
	{"id": "mine", "name": "Ember mine", "description": "Abandoned tunnels lit by lava, with intruders dug in throughout.",
		"kind": "dungeon", "at": Vector2(0.63, 0.24), "biome": "lava",
		"battle": "exploration", "groups": [
			{"melee": 3}, {"melee": 2, "ranged": 1}, {"melee": 2, "ranged": 2},
			{"melee": 3, "ranged": 1}, {"melee": 1, "ranged": 2, "incubus": 1},
			{"band": "patrol", "melee": 2, "ranged": 1}, {"band": "patrol", "melee": 1, "incubus": 1},
			{"band": "ambush", "melee": 3}, {"band": "ambush", "melee": 2, "incubus": 1}]},
	{"id": "keep", "name": "Obsidian keep", "description": "A black fortress, and the strongest garrison on the map.",
		"kind": "dungeon", "at": Vector2(0.86, 0.36), "hero": true, "melee": 5, "ranged": 4, "incubus": 3, "biome": "dungeon"},
]


static func find(id: String) -> Dictionary:
	for place in ALL:
		if place.id == id:
			return place
	return ALL[1]
