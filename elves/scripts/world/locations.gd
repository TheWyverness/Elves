extends RefCounted
## Places on the world map. "kind" is only the look of the map marker. "battle"
## is how the fight goes:
##   "arena" (the default): a mirrored arena with every enemy there at the start.
##       "hero" is at most one; "succubus"/"incubus" count minions.
##   "defense": the same arena, with "groups" arriving one wave at a time.
##   "exploration": open country, with "groups" each camped somewhere in it.
##       Camps nearest the way in come first. A group's "band" may make it a
##       "patrol", which walks a loop, or an "ambush", which lies hidden until
##       walked into. Without one it is a camp.
## A group may hold "succubus", "incubus" and "hero". Never more than one hero in all.
## "description" is the flavour text shown when the place is picked.
## "biome" is a key of Arena.BIOMES; a place without one picks at random.

const ALL: Array[Dictionary] = [
	{"id": "training", "name": "Training yard", "description": "Straw targets and open ground. A safe place to practise.",
		"kind": "camp", "at": Vector2(0.12, 0.78), "hero": false, "succubus": 0, "biome": "meadow"},
	{"id": "duel", "name": "Duelling ground", "description": "A ring where one rival waits to face you alone.",
		"kind": "camp", "at": Vector2(0.27, 0.62), "hero": true, "succubus": 0},
	{"id": "oakhaven", "name": "Oakhaven", "description": "A quiet village under attack. Hold the square until the raiders stop coming.",
		"kind": "village", "at": Vector2(0.36, 0.82), "biome": "meadow",
		"battle": "defense", "groups": [
			{"succubus": 3}, {"succubus": 5}, {"succubus": 5, "incubus": 2}]},
	{"id": "watchtower", "name": "Broken watchtower", "description": "A fallen tower in the snow. Hunt down the bands camped around it.",
		"kind": "ruin", "at": Vector2(0.18, 0.34), "biome": "snow",
		"battle": "exploration", "groups": [
			{"succubus": 3}, {"succubus": 3}, {"succubus": 5},
			{"band": "patrol", "succubus": 3}, {"band": "ambush", "succubus": 3}]},
	{"id": "crypt", "name": "Sunken crypt", "description": "Something stirs below the water line. Survive what climbs out of the dark.",
		"kind": "dungeon", "at": Vector2(0.47, 0.45), "biome": "dungeon",
		"battle": "defense", "groups": [
			{"succubus": 4}, {"succubus": 6}, {"succubus": 8}, {"succubus": 7, "incubus": 3}]},
	{"id": "silverport", "name": "Silverport", "description": "A desert port held by a rival hero and their retinue.",
		"kind": "city", "at": Vector2(0.68, 0.74), "hero": true, "succubus": 6, "incubus": 1, "biome": "desert"},
	{"id": "mine", "name": "Ember mine", "description": "Abandoned tunnels lit by lava, with intruders dug in throughout.",
		"kind": "dungeon", "at": Vector2(0.63, 0.24), "biome": "lava",
		"battle": "exploration", "groups": [
			{"succubus": 3}, {"succubus": 3}, {"succubus": 4},
			{"succubus": 4}, {"succubus": 3, "incubus": 1},
			{"band": "patrol", "succubus": 3}, {"band": "patrol", "succubus": 1, "incubus": 1},
			{"band": "ambush", "succubus": 3}, {"band": "ambush", "succubus": 2, "incubus": 1}]},
	{"id": "keep", "name": "Obsidian keep", "description": "A black fortress, and the strongest garrison on the map.",
		"kind": "dungeon", "at": Vector2(0.86, 0.36), "hero": true, "succubus": 9, "incubus": 3, "biome": "dungeon"},
]


static func find(id: String) -> Dictionary:
	for place in ALL:
		if place.id == id:
			return place
	return ALL[1]
