extends RefCounted
## What carries over between sessions: Crystals, building levels, stat upgrades
## and character setup.

const Module := preload("res://scripts/fortress/module.gd")
const Equipment := preload("res://scripts/fortress/equipment.gd")
const Stats := preload("res://scripts/stats.gd")

const PATH := "user://fortress.cfg"
const DUEL_REWARD := 50

var crystals := 100  # enough for one upgrade straight away
var upgrades := {}  # stat id -> rank bought
var levels := {}  # module id -> level, missing means 1
var loadout: Array[int] = [0, 1, 2]  # which abilities are on Q, E and R
var character := "wyverness"
var weapons := {"melee": "Sword", "ranged": "Bow"}
var gear := {}  # slot id -> item name, missing or "" means empty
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
	return Stats.compute(upgrades, gear)


func buy_upgrade(id: String) -> bool:
	var rank: int = upgrades.get(id, 0)
	var cost := Stats.cost(rank)
	if cost == 0 or crystals < cost:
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
	var saved_gear: Dictionary = file.get_value("fortress", "gear", {})
	for slot: String in Equipment.GEAR:
		if saved_gear.get(slot, "") in Equipment.GEAR[slot][1]:
			gear[slot] = saved_gear[slot]
