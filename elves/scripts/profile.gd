extends RefCounted
## What carries over between sessions: Crystals, building levels, stat upgrades,
## character setup, gear and ingots.

const Module := preload("res://scripts/fortress/module.gd")
const Equipment := preload("res://scripts/fortress/equipment.gd")
const Stats := preload("res://scripts/stats.gd")
const Loot := preload("res://scripts/fortress/loot.gd")

const PATH := "user://fortress.cfg"
const DUEL_REWARD := 50
const FORGE_COST := 4  # ingots of one rarity for an item of the next

var crystals := 100  # enough for one upgrade straight away
var upgrades := {}  # stat id -> rank bought
var levels := {}  # module id -> level, missing means 1
var loadout: Array[int] = [0, 1, 2]  # which abilities are on Q, E and R
var character := "wyverness"
var stash: Array[Dictionary] = []  # every item owned, worn or not
var gear := {}  # weapon or gear slot id -> index into stash, missing means empty
var ingots: Array[int] = [0, 0, 0, 0, 0]  # how many of each rarity, as in loot.gd
var server := "ws://127.0.0.1:9080"  # the share-code relay


func level(module: Module) -> int:
	return clampi(levels.get(module.id, 1), 1, module.max_level())


func upgrade_cost(module: Module) -> int:
	var at := level(module)
	return 0 if at >= module.max_level() else module.upgrade_costs[at - 1]


func upgrade(module: Module) -> bool:
	var cost := upgrade_cost(module)
	if cost == 0 or crystals < cost:
		return false
	crystals -= cost
	levels[module.id] = level(module) + 1
	save()
	return true


func stats() -> Dictionary:
	return Stats.compute(upgrades, worn(), character)


## The items being worn: slot id -> item.
func worn() -> Dictionary:
	var items := {}
	for slot: String in gear:
		items[slot] = stash[gear[slot]]
	return items


func add_item(item: Dictionary) -> void:
	stash.append(item)
	save()


## Wears an item from the stash, or empties the slot if index is -1.
func equip(slot: String, index: int) -> void:
	for other: String in gear.keys():
		if gear[other] == index:
			gear.erase(other)  # one ring cannot be on both hands
	if index < 0:
		gear.erase(slot)
	else:
		gear[slot] = index
	save()


## Throws away an item that is not being worn.
func discard(index: int) -> void:
	if index in gear.values():
		return
	_remove(index)
	save()


## Takes an item out of the stash, keeping the worn slots pointing at their items.
func _remove(index: int) -> void:
	stash.remove_at(index)
	for slot: String in gear:
		if gear[slot] > index:
			gear[slot] -= 1


## Turns an item that is not being worn into one ingot of its rarity.
func melt(index: int) -> bool:
	if index < 0 or index >= stash.size() or index in gear.values():
		return false
	ingots[stash[index].rarity] += 1
	discard(index)  # also saves
	return true


## Where in the stash the unworn items of this rarity are.
func unworn(rarity: int) -> Array:
	return range(stash.size()).filter(func(i: int) -> bool:
		return stash[i].rarity == rarity and not i in gear.values())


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


func buy_upgrade(id: String) -> bool:
	var rank: int = upgrades.get(id, 0)
	var cost := Stats.cost(id, rank, character)
	if Stats.at_limit(id, stats()[id]) or cost == 0 or crystals < cost:
		return false
	crystals -= cost
	upgrades[id] = rank + 1
	save()
	return true


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("fortress", "crystals", crystals)
	file.set_value("fortress", "upgrades", upgrades)
	file.set_value("fortress", "levels", levels)
	file.set_value("fortress", "loadout", loadout)
	file.set_value("fortress", "character", character)
	file.set_value("fortress", "gear", gear)
	file.set_value("fortress", "stash", stash)
	file.set_value("fortress", "ingots", ingots)
	file.set_value("online", "server", server)
	file.save(PATH)


func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return  # first visit
	# Saves from before Crystals kept the same amount as gold.
	crystals = file.get_value("fortress", "crystals",
			file.get_value("fortress", "gold", crystals))
	upgrades = Stats.checked_upgrades(file.get_value("fortress", "upgrades", {}))
	levels = file.get_value("fortress", "levels", levels)
	server = file.get_value("online", "server", server)
	var saved: Array = file.get_value("fortress", "loadout", loadout)
	if saved.size() == 3:
		loadout.assign(saved)
	_load_equipment(file)
	_load_ingots(file)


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
	gear.clear()
	var saved_gear: Dictionary = file.get_value("fortress", "gear", {})
	var saved_stash: Array = file.get_value("fortress", "stash", [])
	var moved := {}  # index in the file -> index in the stash
	for i in saved_stash.size():
		var item := Loot.checked(saved_stash[i])
		if not item.is_empty():
			moved[i] = stash.size()
			stash.append(item)
	for slot: String in Equipment.GEAR:
		var saved: Variant = saved_gear.get(slot)  # older saves held item names
		if saved is int and saved in moved \
				and stash[moved[saved]].slot == Equipment.GEAR[slot][1]:
			gear[slot] = moved[saved]
