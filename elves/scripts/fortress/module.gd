extends Resource
## One building in the fortress. The numbers live in the .tres files in
## res://modules. Its current level is saved in the profile, not in here.

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var colour := Color.WHITE
## Crystals needed to reach level 2, then level 3, and so on.
@export var upgrade_costs := PackedInt32Array([100, 250])


func max_level() -> int:
	return upgrade_costs.size() + 1
