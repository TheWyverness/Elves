extends RefCounted
## One exploration run: how deep it has gone, what the hero carries from level
## to level and the loot which is hers only once the run ends.

const Loot := preload("res://scripts/fortress/loot.gd")

const MAX_LEVEL := 10
const LEVEL_CRYSTALS := 50  # for clearing a level

var place_id := ""
var covens: Array = []  # the minions brought, the same on every level
var level := 1
var health := -1.0      # below zero until she has left a level
var healing_charges := 0
var items: Array[Dictionary] = []
var ingots: Array[int] = []  # one rarity for each ingot
var crystals := 0


## Remembers how the hero is and takes what was found on the level.
func leave_level(hero: Node3D, spoils: Dictionary) -> void:
	health = hero.health
	healing_charges = hero.healing_charges
	items.append_array(spoils.items)
	ingots.append_array(spoils.ingots)
	crystals += spoils.crystals


## Defeat: a random half of the items and ingots goes, taken together, and half
## the Crystals. An odd one out is a coin toss. Says what was lost.
func lose_half() -> String:
	var count := items.size() + ingots.size()
	var losing := count / 2 + (randi() % 2 if count % 2 == 1 else 0)
	var lost_items := 0
	var lost_ingots := 0
	for i in losing:
		var pick := randi() % (items.size() + ingots.size())
		if pick < items.size():
			items.remove_at(pick)
			lost_items += 1
		else:
			ingots.remove_at(pick - items.size())
			lost_ingots += 1
	var lost_crystals := crystals / 2
	crystals -= lost_crystals
	return "Lost: %d items, %d ingots, %d Crystals" % [lost_items, lost_ingots, lost_crystals]


## What comes home. Commons are counted; anything better is named.
func summary(lost: String) -> String:
	var text := "Reached level %d\nKept: %d items, %d ingots, %d Crystals" \
			% [level, items.size(), ingots.size(), crystals]
	if lost != "":
		text += "\n" + lost
	var better := items.filter(func(item: Dictionary) -> bool: return item.rarity > 0)
	better.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rarity > b.rarity)
	for item: Dictionary in better.slice(0, 8):
		text += "\n%s (%s)" % [Loot.title(item), Loot.RARITIES[item.rarity].name]
	if better.size() > 8:
		text += "\nand %d more above Common" % (better.size() - 8)
	return text
