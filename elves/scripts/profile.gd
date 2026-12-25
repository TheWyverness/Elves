extends RefCounted
## What carries over between sessions: gold, building levels and abilities.

const Module := preload("res://scripts/fortress/module.gd")

const PATH := "user://fortress.cfg"
const DUEL_REWARD := 50

var gold := 100  # enough for one upgrade straight away
var levels := {}  # module id -> level, missing means 1
var loadout: Array[int] = [0, 1, 2]  # which abilities are on Q, E and R


func level(module: Module) -> int:
	return clampi(levels.get(module.id, 1), 1, module.max_level())


func upgrade_cost(module: Module) -> int:
	var at := level(module)
	return 0 if at >= module.max_level() else module.upgrade_costs[at - 1]


func upgrade(module: Module) -> bool:
	var cost := upgrade_cost(module)
	if cost == 0 or gold < cost:
		return false
	gold -= cost
	levels[module.id] = level(module) + 1
	save()
	return true


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("fortress", "gold", gold)
	file.set_value("fortress", "levels", levels)
	file.set_value("fortress", "loadout", loadout)
	file.save(PATH)


func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return  # first visit
	gold = file.get_value("fortress", "gold", gold)
	levels = file.get_value("fortress", "levels", levels)
	var saved: Array = file.get_value("fortress", "loadout", loadout)
	if saved.size() == 3:
		loadout.assign(saved)
