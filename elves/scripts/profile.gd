extends RefCounted
## What carries over between sessions: Crystals, building levels, stat upgrades
## and character setup.

const Module := preload("res://scripts/fortress/module.gd")
const Equipment := preload("res://scripts/fortress/equipment.gd")
const Stats := preload("res://scripts/stats.gd")
const Loot := preload("res://scripts/fortress/loot.gd")

const PATH := "user://fortress.cfg"
const DUEL_REWARD := 50

var crystals := 100  # enough for one upgrade straight away
var upgrades := {}  # stat id -> rank bought
var levels := {}  # module id -> level, missing means 1
var loadout: Array[int] = [0, 1, 2]  # which abilities are on Q, E and R
var character := "wyverness"
var weapons := {"melee": "Sword", "ranged": "Bow"}
var stash: Array[Dictionary] = []  # every item owned, worn or not
var gear := {}  # slot id -> index into stash, missing means empty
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
	return Stats.compute(upgrades, worn())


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
	stash.remove_at(index)
	for slot: String in gear:
		if gear[slot] > index:
			gear[slot] -= 1
	save()


func buy_upgrade(id: String) -> bool:
	var rank: int = upgrades.get(id, 0)
	var cost := Stats.cost(id, rank)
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
	file.set_value("fortress", "weapons", weapons)
	file.set_value("fortress", "gear", gear)
	file.set_value("fortress", "stash", stash)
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


## Anything saved that no longer exists is left at its default.
func _load_equipment(file: ConfigFile) -> void:
	var who: String = file.get_value("fortress", "character", character)
	if who in Equipment.CHARACTERS:
		character = who
	var saved_weapons: Dictionary = file.get_value("fortress", "weapons", {})
	for slot: String in weapons:
		if saved_weapons.get(slot, "") in Equipment.WEAPONS[slot]:
			weapons[slot] = saved_weapons[slot]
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
