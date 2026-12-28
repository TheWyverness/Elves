extends RefCounted
## Who is in a match, for each mode. The result is plain data, so the host can
## send it to guests and everyone builds the same match.

const Caster := preload("res://scripts/caster.gd")
const Stats := preload("res://scripts/stats.gd")
const Arena := preload("res://scripts/arena.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Covens := preload("res://scripts/fortress/covens.gd")

const AI := -1
const COOP_OPPONENTS := 2
const MODE_NAMES := {"duel": "Duel", "training": "Training", "coop": "Co-op", "versus": "Versus"}


## loadouts holds the ability numbers of each person and heroes their stats, the
## host's first. The computer fights with base stats.
static func setup(mode: String, loadouts: Array, heroes: Array, match_id := 0) -> Dictionary:
	var fighters := []
	for peer in loadouts.size():
		# In versus the guest is the other side; otherwise people stick together.
		var team := peer % 2 if mode == "versus" else 0
		fighters.append({"team": team, "peer": peer, "loadout": loadouts[peer],
				"stats": heroes[peer]})
	if mode == "duel" or mode == "coop":
		for i in (COOP_OPPONENTS if mode == "coop" else 1):
			fighters.append({"team": 1, "peer": AI, "loadout": [], "stats": _ai_stats()})
	var biome := "meadow" if mode == "training" else _random_biome()
	return {"mode": mode, "id": match_id, "fighters": fighters,
			"biome": biome, "seed": randi()}


## One person against a map location's hero and/or minions. Offline only.
## Enemies in a wave or camp carry its number as "group". The minions of any
## covens given fight on the person's side.
static func battle(place: Dictionary, loadout: Array, hero: Dictionary,
		covens: Array = []) -> Dictionary:
	var fighters := [{"team": 0, "peer": 0, "loadout": loadout, "stats": hero}]
	fighters.append_array(_coven_fighters(covens))
	var kind: String = place.get("battle", "arena")
	var groups: Array = place.get("groups", [place])
	for number in groups.size():
		var group: Dictionary = groups[number]
		var enemies: Array = []
		if group.get("hero", false):
			enemies.append({})
		for minion: String in ["melee", "ranged", "incubus"]:
			for i: int in group.get(minion, 0):
				enemies.append({"minion": minion})
		for enemy: Dictionary in enemies:
			var stats := _ai_stats()
			if enemy.has("minion"):
				enemy["tier"] = Loot.roll().rarity  # as rare as a dropped item
				stats = Stats.compute({}, {},
						"elsavier" if enemy.minion == "incubus" else Stats.DEFAULT_HERO)
			enemy.merge({"team": 1, "peer": AI, "loadout": [], "stats": stats})
			if kind != "arena":
				enemy["group"] = number
			fighters.append(enemy)
	var biome: String = place.get("biome", "")
	# What each group does in an exploration battle, as in locations.gd.
	var bands := groups.map(func(g: Dictionary) -> String: return g.get("band", "camp"))
	return {"mode": "battle", "kind": kind, "bands": bands, "id": 0,
			"fighters": fighters, "biome": biome if biome else _random_biome(), "seed": randi()}


## Succubi take turns at blade and bow; incubi only fight with the blade.
static func _coven_fighters(covens: Array) -> Array:
	var result := []
	for coven: Dictionary in covens:
		var members: Array = coven.minions.slice(0, Covens.MAX_MINIONS)
		for i in members.size():
			var form := "incubus"
			if coven.kind == "succubus":
				form = "melee" if i % 2 == 0 else "ranged"
			result.append({"team": 0, "peer": AI, "loadout": [], "minion": form,
					"tier": members[i].tier, "stats": Stats.compute({}, {},
					"elsavier" if form == "incubus" else Stats.DEFAULT_HERO)})
	return result


## A computer hero is any of the heroes, with base stats.
static func _ai_stats() -> Dictionary:
	return Stats.compute({}, {}, Stats.HEROES.keys().pick_random())


static func _random_biome() -> String:
	return Arena.BIOMES.keys().pick_random()


## A friend's choice of abilities, or the default if it is not a sensible one.
static func checked_loadout(value: Variant) -> Array:
	if value is Array and value.size() == 3:
		var seen := {}
		for index: Variant in value:
			if index is int and index >= 0 and index < Caster.ALL.size():
				seen[index] = true
		if seen.size() == 3:
			return value
	return [0, 1, 2]
