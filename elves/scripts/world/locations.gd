extends RefCounted
## Places on the world map. "at" is in map units on a map WORLD large, and "kind"
## is only the look of the map marker ("icon" picks its little picture, if not
## the usual one for the kind). "battle" is how the fight goes:
##   "arena" (the default): a mirrored arena with every enemy there at the start.
##       "hero" is at most one; "succubus"/"incubus" count minions.
##   "defense": the same arena, with "groups" arriving one wave at a time.
##   "exploration": open country, with "groups" each camped somewhere in it.
##       Camps nearest the way in come first. A group's "band" may make it a
##       "patrol", which walks a loop, or an "ambush", which lies hidden until
##       walked into. Without one it is a camp.
## A group may hold "succubus", "incubus", "huntress" and "hero". Never more than
## one hero in all. "hero" is true for one of the mountain's, or names one, as
## "huntress" does for the Elven Isles.
## "description" is the flavour text shown when the place is picked.
## "biome" is a key of Arena.BIOMES; a place without one picks at random.
## A "home" place is the player's own: it leads back to the fortress.
## A "locked" place belongs to a realm that is not in the game yet, and cannot
## be fought over. Its "realm" is a key of REALMS.
## ROADS and SEA_ROUTES join places by their ids.

const WORLD := Vector2(3600, 2400)

const REALMS := {
	"aldermere": "Kingdom of Aldermere",
	"isles": "The Elven Isles",
	"coalition": "Coalition of Mages",
	"wildlands": "Barbarian Wildlands",
}

const ALL: Array[Dictionary] = [
	# Demon Mountain. The first two must stay first: find() falls back to the second.
	{"id": "training", "name": "Training yard", "description": "Straw targets in the shadow of the fortress walls. A safe place to practise.",
		"kind": "camp", "at": Vector2(1610, 1315), "hero": false, "succubus": 0},
	{"id": "duel", "name": "Duelling ground", "description": "A ring of scorched stone where one rival waits to face you alone.",
		"kind": "camp", "at": Vector2(1990, 1315), "hero": true, "succubus": 0, "biome": "brimstone"},
	{"id": "fortress", "name": "Demon Fortress", "description": "Your seat of power, high on Demon Mountain.",
		"kind": "fortress", "at": Vector2(1800, 1190), "home": true},
	{"id": "cinder", "name": "Cinder hollow", "description": "A village on the ash slopes, under attack. Hold it until the raiders stop coming.",
		"kind": "village", "at": Vector2(1555, 1130), "biome": "brimstone",
		"battle": "defense", "groups": [
			{"succubus": 3},
			{"succubus": 5},
			{"succubus": 5, "incubus": 2}]},
	{"id": "watchtower", "name": "Broken watchtower", "description": "A fallen tower choked with ash. Hunt down the bands camped around it.",
		"kind": "ruin", "at": Vector2(1620, 930), "icon": "watchtower", "biome": "brimstone",
		"battle": "exploration", "groups": [
			{"succubus": 3},
			{"succubus": 3},
			{"succubus": 5},
			{"band": "patrol", "succubus": 3},
			{"band": "ambush", "succubus": 3}]},
	{"id": "crypt", "name": "Sunken crypt", "description": "Something stirs below the black water. Survive what climbs out of the dark.",
		"kind": "dungeon", "at": Vector2(2040, 1100), "icon": "crypt", "biome": "dungeon",
		"battle": "defense", "groups": [
			{"succubus": 4},
			{"succubus": 6},
			{"succubus": 8},
			{"succubus": 7, "incubus": 3}]},
	{"id": "mine", "name": "Ember mine", "description": "Abandoned tunnels lit by lava, with intruders dug in throughout.",
		"kind": "dungeon", "at": Vector2(1970, 900), "icon": "mine", "biome": "lava",
		"battle": "exploration", "groups": [
			{"succubus": 3},
			{"succubus": 3},
			{"succubus": 4},
			{"succubus": 4},
			{"succubus": 3, "incubus": 1},
			{"band": "patrol", "succubus": 3},
			{"band": "patrol", "succubus": 1, "incubus": 1},
			{"band": "ambush", "succubus": 3},
			{"band": "ambush", "succubus": 2, "incubus": 1}]},
	{"id": "keep", "name": "Obsidian keep", "description": "A black fortress, and the strongest rebel garrison on the mountain.",
		"kind": "dungeon", "at": Vector2(2215, 1290), "hero": true, "succubus": 9, "incubus": 3, "biome": "dungeon"},
	{"id": "sulphur", "name": "Sulphur gate", "description": "A smoking gatehouse held by a rival hero and their retinue.",
		"kind": "city", "at": Vector2(1390, 1200), "hero": true, "succubus": 6, "incubus": 1, "biome": "brimstone"},
	{"id": "ashfall", "name": "Ashfall crossing", "description": "Renegade succubi watch the only ford through the ash.",
		"kind": "camp", "at": Vector2(1720, 1460), "hero": false, "succubus": 3, "incubus": 0, "biome": "brimstone"},
	{"id": "bridge", "name": "Bone bridge", "description": "A span of old ribs over a river of fire, with a band of rebels on it.",
		"kind": "ruin", "at": Vector2(1960, 1510), "hero": false, "succubus": 3, "incubus": 2, "biome": "brimstone"},
	{"id": "shrine", "name": "Scorched shrine", "description": "A coven has claimed the shrine. It will not give it up in one go.",
		"kind": "ruin", "at": Vector2(1450, 1350), "biome": "dungeon",
		"battle": "defense", "groups": [
			{"succubus": 2, "incubus": 1},
			{"succubus": 3, "incubus": 2},
			{"succubus": 4, "incubus": 2}]},
	{"id": "spire", "name": "Widow's spire", "description": "A needle of black rock where a wild coven roosts.",
		"kind": "dungeon", "at": Vector2(1420, 990), "hero": false, "succubus": 7, "incubus": 0, "biome": "dungeon"},
	{"id": "pits", "name": "Sulphur pits", "description": "Yellow smoke hides the camps of deserters.",
		"kind": "village", "at": Vector2(2200, 950), "biome": "brimstone",
		"battle": "exploration", "groups": [
			{"succubus": 2, "incubus": 1},
			{"succubus": 3, "incubus": 1},
			{"incubus": 3},
			{"band": "patrol", "succubus": 2, "incubus": 1},
			{"band": "ambush", "succubus": 3}]},
	{"id": "altar", "name": "Blood altar", "description": "Incubus zealots guard their altar in waves.",
		"kind": "dungeon", "at": Vector2(2230, 1480), "biome": "dungeon",
		"battle": "defense", "groups": [
			{"incubus": 3},
			{"succubus": 2, "incubus": 3},
			{"succubus": 3, "incubus": 4},
			{"succubus": 4, "incubus": 4}]},
	{"id": "maw", "name": "Wyrm's maw", "description": "A cave mouth breathing heat. The brood inside does not welcome guests.",
		"kind": "dungeon", "at": Vector2(1430, 1555), "biome": "lava",
		"battle": "exploration", "groups": [
			{"succubus": 3, "incubus": 1},
			{"succubus": 3, "incubus": 2},
			{"succubus": 4, "incubus": 2},
			{"band": "patrol", "succubus": 2, "incubus": 2},
			{"band": "ambush", "succubus": 3, "incubus": 1},
			{"band": "ambush", "succubus": 2, "incubus": 2}]},
	# The four ways off the mountain.
	{"id": "north_pass", "name": "Frostward pass", "description": "The northern way down, where the ash meets the first snow.",
		"kind": "pass", "at": Vector2(1800, 730), "hero": true, "succubus": 5, "incubus": 3, "biome": "brimstone"},
	{"id": "east_pass", "name": "Greenward pass", "description": "The eastern way down, toward the fields of men.",
		"kind": "pass", "at": Vector2(2430, 1180), "hero": true, "succubus": 6, "incubus": 2, "biome": "brimstone"},
	{"id": "south_pass", "name": "Scorchward pass", "description": "The southern way down, into the dry heat.",
		"kind": "pass", "at": Vector2(1800, 1675), "hero": true, "succubus": 4, "incubus": 4, "biome": "brimstone"},
	{"id": "west_pass", "name": "Blackwater landing", "description": "A rebel-held harbour looking west to the isles.",
		"kind": "pass", "at": Vector2(1160, 1200), "hero": true, "succubus": 6, "incubus": 3, "biome": "brimstone"},
	# The Kingdom of Aldermere, to the east.
	{"id": "thornwatch", "name": "Thornwatch", "description": "The border fort that keeps an eye on the mountain.",
		"kind": "ruin", "at": Vector2(2680, 1180), "locked": true, "realm": "aldermere"},
	{"id": "millbrook", "name": "Millbrook", "description": "Watermills and wheat beside a slow river.",
		"kind": "village", "at": Vector2(2840, 975), "locked": true, "realm": "aldermere"},
	{"id": "hartwood", "name": "Hartwood lodge", "description": "Royal hunters keep the deep woods from here.",
		"kind": "camp", "at": Vector2(2850, 1400), "locked": true, "realm": "aldermere"},
	{"id": "greyford", "name": "Greyford", "description": "A stone ford where every eastern road meets.",
		"kind": "village", "at": Vector2(3050, 1180), "locked": true, "realm": "aldermere"},
	{"id": "orla", "name": "Saint Orla's abbey", "description": "Bells, relics and warrior monks.",
		"kind": "village", "at": Vector2(3080, 830), "locked": true, "realm": "aldermere"},
	{"id": "oakenshaw", "name": "Oakenshaw", "description": "Foresters and longbowmen among ancient oaks.",
		"kind": "village", "at": Vector2(3110, 1565), "locked": true, "realm": "aldermere"},
	{"id": "kingsbridge", "name": "Kingsbridge", "description": "The guarded crossing below the capital.",
		"kind": "ruin", "at": Vector2(3240, 1020), "locked": true, "realm": "aldermere"},
	{"id": "highcrown", "name": "Highcrown", "description": "Capital of Aldermere, seat of the human king.",
		"kind": "capital", "at": Vector2(3340, 1270), "locked": true, "realm": "aldermere"},
	# The Elven Isles, to the west.
	{"id": "coral", "name": "Coral reach", "description": "The nearest of the isles, ringed by reefs.",
		"kind": "camp", "at": Vector2(880, 1200), "realm": "isles", "hero": "huntress", "huntress": 3, "biome": "meadow"},
	{"id": "pearl", "name": "Pearlshallow", "description": "Divers' huts on stilts over clear water.",
		"kind": "village", "at": Vector2(700, 930), "realm": "isles", "biome": "meadow",
		"battle": "defense", "groups": [
			{"huntress": 3},
			{"huntress": 4},
			{"hero": "huntress", "huntress": 3}]},
	{"id": "palmwatch", "name": "Palmwatch", "description": "Elven lookouts among the tall palms.",
		"kind": "ruin", "at": Vector2(690, 1470), "realm": "isles", "biome": "meadow",
		"battle": "exploration", "groups": [
			{"huntress": 3},
			{"huntress": 3},
			{"hero": "huntress", "huntress": 3},
			{"band": "patrol", "huntress": 2},
			{"band": "ambush", "huntress": 3}]},
	{"id": "tidecaller", "name": "Tidecaller shrine", "description": "Where the tides are sung in and out.",
		"kind": "ruin", "at": Vector2(440, 700), "realm": "isles", "biome": "meadow",
		"battle": "defense", "groups": [
			{"huntress": 4},
			{"huntress": 5},
			{"huntress": 6},
			{"hero": "huntress", "huntress": 4}]},
	{"id": "sunspire", "name": "Sunspire grove", "description": "A grove of white trees around a golden spire.",
		"kind": "village", "at": Vector2(480, 1170), "realm": "isles", "biome": "meadow",
		"battle": "exploration", "groups": [
			{"huntress": 3},
			{"huntress": 4},
			{"hero": "huntress", "huntress": 4},
			{"band": "patrol", "huntress": 3},
			{"band": "ambush", "huntress": 3}]},
	{"id": "lagoon", "name": "Moonlit lagoon", "description": "Still water that shines long after dusk.",
		"kind": "camp", "at": Vector2(450, 1700), "realm": "isles", "hero": "huntress", "huntress": 7, "biome": "meadow"},
	{"id": "ilsaria", "name": "Ilsaria", "description": "Capital of the Elven Isles, a city of pale towers.",
		"kind": "capital", "at": Vector2(220, 1360), "realm": "isles", "hero": "huntress", "huntress": 12, "biome": "meadow"},
	# The Coalition of Mages, to the north.
	{"id": "frostgate", "name": "Frostgate", "description": "A warded arch at the edge of the Coalition's land.",
		"kind": "ruin", "at": Vector2(1800, 545), "locked": true, "realm": "coalition"},
	{"id": "rimewood", "name": "Rimewood", "description": "Hedge mages tend a forest that never thaws.",
		"kind": "village", "at": Vector2(1490, 450), "locked": true, "realm": "coalition"},
	{"id": "glasstarn", "name": "Glass tarn", "description": "A frozen lake that shows what is far away.",
		"kind": "camp", "at": Vector2(2120, 470), "locked": true, "realm": "coalition"},
	{"id": "runestones", "name": "Runestone circle", "description": "Old stones that still hum with power.",
		"kind": "ruin", "at": Vector2(1210, 330), "locked": true, "realm": "coalition"},
	{"id": "library", "name": "Icebound library", "description": "Every spell ever written down, kept under ice.",
		"kind": "dungeon", "at": Vector2(1700, 330), "locked": true, "realm": "coalition"},
	{"id": "aurora", "name": "Aurora observatory", "description": "Astronomers read omens in the night lights.",
		"kind": "village", "at": Vector2(2350, 320), "locked": true, "realm": "coalition"},
	{"id": "glacier", "name": "Hollow glacier", "description": "Blue caverns where apprentices are tested.",
		"kind": "dungeon", "at": Vector2(2660, 480), "locked": true, "realm": "coalition"},
	{"id": "concord", "name": "The Concord Spire", "description": "Capital of the Coalition, where the archmages sit.",
		"kind": "capital", "at": Vector2(2000, 170), "locked": true, "realm": "coalition"},
	# The Barbarian Wildlands, to the south.
	{"id": "dustgate", "name": "Dust gate", "description": "Bleached totems mark where the clans' land begins.",
		"kind": "ruin", "at": Vector2(1800, 1840), "locked": true, "realm": "wildlands"},
	{"id": "bonefire", "name": "Bonefire camp", "description": "Raiders gather round fires that never go out.",
		"kind": "camp", "at": Vector2(1420, 1930), "locked": true, "realm": "wildlands"},
	{"id": "redmesa", "name": "Red mesa", "description": "A flat-topped stronghold of red stone.",
		"kind": "village", "at": Vector2(2200, 1930), "locked": true, "realm": "wildlands"},
	{"id": "scorpion", "name": "Scorpion wells", "description": "The only sweet water for a week's march.",
		"kind": "village", "at": Vector2(1270, 2070), "locked": true, "realm": "wildlands"},
	{"id": "mammoth", "name": "Mammoth graveyard", "description": "Great ribs in the sand, sacred to the shamans.",
		"kind": "ruin", "at": Vector2(2390, 2080), "locked": true, "realm": "wildlands"},
	{"id": "dunes", "name": "Sunblind dunes", "description": "Riders vanish into the glare and come back armed.",
		"kind": "camp", "at": Vector2(1610, 2080), "locked": true, "realm": "wildlands"},
	{"id": "oasis", "name": "Raiders' oasis", "description": "Palms, loot and very sharp knives.",
		"kind": "village", "at": Vector2(2060, 2140), "locked": true, "realm": "wildlands"},
	{"id": "skullthrone", "name": "Skull throne", "description": "Seat of the warlord of all the clans.",
		"kind": "capital", "at": Vector2(1820, 2230), "locked": true, "realm": "wildlands"},
]

const ROADS := [
	["fortress", "training"], ["fortress", "duel"], ["fortress", "cinder"], ["fortress", "crypt"],
	["training", "ashfall"], ["duel", "bridge"], ["cinder", "sulphur"], ["cinder", "watchtower"],
	["crypt", "mine"], ["crypt", "keep"], ["sulphur", "shrine"], ["sulphur", "west_pass"],
	["sulphur", "spire"], ["shrine", "maw"], ["maw", "south_pass"], ["ashfall", "south_pass"],
	["bridge", "altar"], ["altar", "south_pass"], ["keep", "east_pass"], ["pits", "east_pass"],
	["mine", "pits"], ["watchtower", "north_pass"], ["mine", "north_pass"], ["spire", "watchtower"],
	["east_pass", "thornwatch"], ["thornwatch", "millbrook"], ["thornwatch", "hartwood"],
	["thornwatch", "greyford"], ["millbrook", "orla"], ["hartwood", "oakenshaw"],
	["greyford", "kingsbridge"], ["orla", "kingsbridge"], ["kingsbridge", "highcrown"],
	["oakenshaw", "highcrown"],
	["north_pass", "frostgate"], ["frostgate", "rimewood"], ["frostgate", "glasstarn"],
	["frostgate", "library"], ["rimewood", "runestones"], ["glasstarn", "aurora"],
	["aurora", "glacier"], ["library", "concord"], ["runestones", "concord"], ["aurora", "concord"],
	["south_pass", "dustgate"], ["dustgate", "bonefire"], ["dustgate", "redmesa"],
	["bonefire", "scorpion"], ["bonefire", "dunes"], ["redmesa", "mammoth"], ["redmesa", "oasis"],
	["dunes", "skullthrone"], ["oasis", "skullthrone"],
]
const SEA_ROUTES := [
	["west_pass", "coral"], ["coral", "pearl"], ["coral", "palmwatch"], ["coral", "sunspire"],
	["pearl", "tidecaller"], ["palmwatch", "lagoon"], ["sunspire", "ilsaria"],
	["tidecaller", "ilsaria"], ["lagoon", "ilsaria"],
]


static func find(id: String) -> Dictionary:
	for place in ALL:
		if place.id == id:
			return place
	return ALL[1]
