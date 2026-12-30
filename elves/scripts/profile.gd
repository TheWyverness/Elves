extends RefCounted
## What carries over between sessions: Crystals, stat upgrades,
## character setup, gear, ingots and minions. Upgrades and gear belong to one
## hero each; Crystals, the stash, ingots and covens are shared.

const Equipment := preload("res://scripts/fortress/equipment.gd")
const Stats := preload("res://scripts/stats.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Covens := preload("res://scripts/fortress/covens.gd")

const PATH := "user://fortress.cfg"
const DUEL_REWARD := 50
const FORGE_COST := 4  # ingots of one rarity for an item or ingot of the next
const MINION_COST := 10  # Common ingots for one Common minion
const UPGRADE_POWER := 50  # battles plus kills before a Common minion can rise
const UPGRADE_COST := 20  # Uncommon ingots to make a Common minion Uncommon
const OLD_MEND := 4    # where the removed Mend ability was in Caster.ALL
# What is tracked for each hero: key -> label.
const HERO_RECORD := {"battles": "Battles", "heroes": "Heroes defeated",
		"minions": "Minions defeated", "levels": "Levels cleared"}
# Bought ranks saved under an older number are reset to none.
const UPGRADES_VERSION := 2

var crystals := 100
var upgrades := _per_hero()  # hero id -> {stat id -> rank bought}
var loadout: Array[int] = [0, 1, 2]  # which abilities are on Q, E and R
var character := "wyverness"
var stash: Array[Dictionary] = []  # every item owned, worn or not
var gear := _per_hero()  # hero id -> {slot id -> index into stash}, missing means empty
var ingots: Array[int] = [0, 0, 0, 0, 0]  # how many of each rarity, as in loot.gd
var covens: Array[Dictionary] = []  # the minions, as in covens.gd
var bring_covens := false  # take the minions into world map battles
var hero_records := _per_hero()  # hero id -> {HERO_RECORD key -> count}
var server := "ws://127.0.0.1:9080"  # the share-code relay


static func _per_hero() -> Dictionary:
	var result := {}
	for hero: String in Stats.HEROES:
		result[hero] = {}
	return result


## The stats of a hero, or of the chosen one if none is named.
func stats(hero := character) -> Dictionary:
	return Stats.compute(upgrades[hero], worn(hero), hero)


## The items a hero is wearing: slot id -> item.
func worn(hero := character) -> Dictionary:
	var items := {}
	for slot: String in gear[hero]:
		items[slot] = stash[gear[hero][slot]]
	return items


## Which hero is wearing this stash item, or "" if nobody is.
func wearer(index: int) -> String:
	for hero: String in gear:
		if index in gear[hero].values():
			return hero
	return ""


func add_item(item: Dictionary) -> void:
	stash.append(item)
	save()


## Puts a stash item on a hero, or empties the slot if index is -1. There is only
## one of each item, so it comes off whoever (and wherever) had it before.
func equip(slot: String, index: int, hero := character) -> void:
	if index < 0:
		gear[hero].erase(slot)
	else:
		for who: String in gear:
			for other: String in gear[who].keys():
				if gear[who][other] == index:
					gear[who].erase(other)
		gear[hero][slot] = index
	save()


## Throws away an item that nobody is wearing.
func discard(index: int) -> void:
	if wearer(index) != "":
		return
	_remove(index)
	save()


## Takes an item out of the stash, keeping the worn slots pointing at their items.
func _remove(index: int) -> void:
	stash.remove_at(index)
	for hero: String in gear:
		for slot: String in gear[hero]:
			if gear[hero][slot] > index:
				gear[hero][slot] -= 1


## Turns an item that is not being worn into one ingot of its rarity.
func melt(index: int) -> bool:
	if index < 0 or index >= stash.size() or wearer(index) != "":
		return false
	ingots[stash[index].rarity] += 1
	discard(index)  # also saves
	return true


## Where in the stash the unworn items of this rarity are.
func unworn(rarity: int) -> Array:
	return range(stash.size()).filter(func(i: int) -> bool:
		return stash[i].rarity == rarity and wearer(i) == "")


## Melts every unworn item of this rarity. Returns how many were melted.
func melt_all(rarity: int) -> int:
	var found := unworn(rarity)
	found.reverse()  # from the end, so the indices still to do do not shift
	for index: int in found:
		_remove(index)
	if not found.is_empty():
		ingots[rarity] += found.size()
		save()
	return found.size()


## Whether there are enough ingots of this rarity, and a rarity above it.
func can_forge(rarity: int) -> bool:
	return rarity >= 0 and rarity < Loot.RARITIES.size() - 1 and ingots[rarity] >= FORGE_COST


## Spends ingots on a random item of the chosen kind, one rarity higher.
## Returns the new item, or {} if it cannot be made.
func forge(rarity: int, kind: String) -> Dictionary:
	if not can_forge(rarity) or not kind in Loot.KINDS:
		return {}
	ingots[rarity] -= FORGE_COST
	var item := Loot.roll(rarity + 1, kind)
	add_item(item)  # also saves
	return item


## Spends ingots on 1 ingot, one rarity higher. Returns false if it cannot.
func forge_ingot(rarity: int) -> bool:
	if not can_forge(rarity):
		return false
	ingots[rarity] -= FORGE_COST
	ingots[rarity + 1] += 1
	save()
	return true


## Where in covens the coven of this kind is, or -1 if there is none yet.
func coven_of(kind: String) -> int:
	for i in covens.size():
		if covens[i].kind == kind:
			return i
	return -1


## Whether there are enough Common ingots and room in a coven for the new minion.
func can_create_minion(kind: String) -> bool:
	if not kind in Covens.KINDS or ingots[0] < MINION_COST:
		return false
	var at := coven_of(kind)
	if at < 0:
		return covens.size() < Covens.MAX_COVENS
	return covens[at].minions.size() < Covens.MAX_MINIONS


func minion_count() -> int:
	var total := 0
	for coven in covens:
		total += mini(coven.minions.size(), Covens.MAX_MINIONS)
	return total


## Counts one battle for every minion of these covens who was brought into it.
func record_battle(brought: Array) -> void:
	if brought.is_empty():
		return
	for coven: Dictionary in brought:
		for minion: Dictionary in coven.minions.slice(0, Covens.MAX_MINIONS):
			minion.battles += 1
	save()


## One of a hero's HERO_RECORD counts.
func hero_record(key: String, hero := character) -> int:
	return hero_records[hero].get(key, 0)


## Adds to a hero's counts: {HERO_RECORD key -> how many more}.
func add_hero_record(hero: String, gains: Dictionary) -> void:
	for key: String in gains:
		hero_records[hero][key] = hero_record(key, hero) + gains[key]
	save()


## Spends Common ingots on a Common minion, who joins the coven of its kind. The
## first of a kind founds that coven. Returns the minion, or {} if it cannot be
## made.
func create_minion(kind: String) -> Dictionary:
	if not can_create_minion(kind):
		return {}
	var at := coven_of(kind)
	if at < 0:
		var titles := covens.map(func(c: Dictionary) -> String: return c.name)
		var members: Array[Dictionary] = []
		covens.append({"kind": kind, "name": Covens.coven_name(titles), "minions": members})
		at = covens.size() - 1
	var taken: Array = covens[at].minions.map(func(m: Dictionary) -> String: return m.name)
	var minion := {"name": Covens.minion_name(kind, taken), "tier": 0,
			"battles": 0, "kills": 0}
	covens[at].minions.append(minion)
	ingots[0] -= MINION_COST
	save()
	return minion


## A minion's Power: the battles it has been brought into plus its kills.
static func minion_power(minion: Dictionary) -> int:
	return minion.battles + minion.kills


## Whether this minion has the Power to be upgraded, whatever the ingots. Only
## Common to Uncommon so far.
func ready_to_upgrade(coven: int, index: int) -> bool:
	var minion: Dictionary = covens[coven].minions[index]
	return minion.tier == 0 and minion_power(minion) >= UPGRADE_POWER


## Whether this minion is ready and there are enough Uncommon ingots.
func can_upgrade_minion(coven: int, index: int) -> bool:
	return ready_to_upgrade(coven, index) and ingots[1] >= UPGRADE_COST


## Spends Uncommon ingots to make a Common minion Uncommon. Returns false if it
## cannot.
func upgrade_minion(coven: int, index: int) -> bool:
	if not can_upgrade_minion(coven, index):
		return false
	ingots[1] -= UPGRADE_COST
	covens[coven].minions[index].tier = 1
	save()
	return true


## A blank name is ignored, so the old one stays.
func rename_coven(coven: int, text: String) -> void:
	_rename(covens[coven], text)


func rename_minion(coven: int, index: int, text: String) -> void:
	_rename(covens[coven].minions[index], text)


func _rename(named: Dictionary, text: String) -> void:
	var cleaned := Covens.clean_name(text)
	if cleaned != "" and cleaned != named.name:
		named.name = cleaned
		save()


## Buys the next rank of a stat for one hero.
func buy_upgrade(id: String, hero := character) -> bool:
	var rank: int = upgrades[hero].get(id, 0)
	var cost := Stats.cost(id, rank, hero)
	if Stats.at_limit(id, stats(hero)[id]) or cost == 0 or crystals < cost:
		return false
	crystals -= cost
	upgrades[hero][id] = rank + 1
	save()
	return true


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("fortress", "crystals", crystals)
	file.set_value("fortress", "hero_upgrades", upgrades)
	file.set_value("fortress", "upgrades_version", UPGRADES_VERSION)
	file.set_value("fortress", "loadout", loadout)
	file.set_value("fortress", "abilities_version", 2)
	file.set_value("fortress", "character", character)
	file.set_value("fortress", "hero_gear", gear)
	file.set_value("fortress", "stash", stash)
	file.set_value("fortress", "ingots", ingots)
	file.set_value("fortress", "covens", covens)
	file.set_value("fortress", "bring_covens", bring_covens)
	file.set_value("fortress", "hero_records", hero_records)
	file.set_value("online", "server", server)
	file.save(PATH)


func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return  # first visit
	# Saves from before Crystals kept the same amount as gold.
	crystals = file.get_value("fortress", "crystals",
			file.get_value("fortress", "gold", crystals))
	_load_upgrades(file)
	server = file.get_value("online", "server", server)
	var saved: Array = file.get_value("fortress", "loadout", loadout)
	if saved.size() == 3:
		if not file.has_section_key("fortress", "abilities_version"):
			saved = _without_mend(saved)
		loadout.assign(saved)
	_load_equipment(file)
	_load_ingots(file)
	_load_hero_records(file)
	covens = Covens.checked(file.get_value("fortress", "covens", []))
	bring_covens = file.get_value("fortress", "bring_covens", false) == true


## Saves from before Mend was removed number the abilities after it one higher.
## A slot that held Mend gets the first ability not already chosen.
static func _without_mend(saved: Array) -> Array:
	var result := saved.map(func(i: int) -> int:
		return -1 if i == OLD_MEND else (i - 1 if i > OLD_MEND else i))
	for slot in result.size():
		var spare := 0
		while result[slot] < 0:
			if not spare in result:
				result[slot] = spare
			spare += 1
	return result


## Ranks bought before the current prices are dropped, so both heroes start over.
## Crystals, gear and everything else are kept.
func _load_upgrades(file: ConfigFile) -> void:
	upgrades = _per_hero()
	if file.get_value("fortress", "upgrades_version", 1) != UPGRADES_VERSION:
		return
	var saved: Variant = file.get_value("fortress", "hero_upgrades", {})
	if not saved is Dictionary:
		return
	for hero: String in Stats.HEROES:
		upgrades[hero] = Stats.checked_upgrades(saved.get(hero, {}))


## Saves from before tracking start every count at none.
func _load_hero_records(file: ConfigFile) -> void:
	hero_records = _per_hero()
	var saved: Variant = file.get_value("fortress", "hero_records", {})
	if not saved is Dictionary:
		return
	for hero: String in Stats.HEROES:
		var counts: Variant = saved.get(hero, {})
		if not counts is Dictionary:
			continue
		for key: String in HERO_RECORD:
			if counts.get(key) is int:
				hero_records[hero][key] = maxi(counts[key], 0)


## Saves from before crafting have no ingots.
func _load_ingots(file: ConfigFile) -> void:
	var saved: Variant = file.get_value("fortress", "ingots", [])
	ingots.fill(0)
	if saved is Array:
		for i in mini(saved.size(), ingots.size()):
			if saved[i] is int:
				ingots[i] = maxi(saved[i], 0)


## Anything saved that no longer exists is left at its default.
func _load_equipment(file: ConfigFile) -> void:
	var who: String = file.get_value("fortress", "character", character)
	if who in Equipment.CHARACTERS:
		character = who
	stash.clear()
	var saved_stash: Array = file.get_value("fortress", "stash", [])
	var moved := {}  # index in the file -> index in the stash
	for i in saved_stash.size():
		var item := Loot.checked(saved_stash[i])
		if not item.is_empty():
			moved[i] = stash.size()
			stash.append(item)
	# Older saves had one set of gear: it goes to the hero who was chosen, as an
	# item cannot be on two heroes.
	var saved_gear: Variant = file.get_value("fortress", "hero_gear",
			{character: file.get_value("fortress", "gear", {})})
	gear = _per_hero()
	if not saved_gear is Dictionary:
		return
	for hero: String in gear:
		var slots: Variant = saved_gear.get(hero, {})
		if not slots is Dictionary:
			continue
		for slot: String in Equipment.GEAR:
			var saved: Variant = slots.get(slot)  # very old saves held item names
			if saved is int and saved in moved and wearer(moved[saved]) == "" \
					and Equipment.fits(slot, stash[moved[saved]].slot):
				gear[hero][slot] = moved[saved]
