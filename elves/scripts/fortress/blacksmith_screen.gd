extends CanvasLayer
## Full-screen Blacksmith: weapon numbers and forging on the left, the stash to
## melt down on the right.

signal closed
signal upgrade_requested

const Equipment := preload("res://scripts/fortress/equipment.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Module := preload("res://scripts/fortress/module.gd")
const Profile := preload("res://scripts/profile.gd")
const ItemPopup := preload("res://scripts/fortress/item_popup.gd")
const Weapons := preload("res://scripts/weapons.gd")
const Sound := preload("res://scripts/sound.gd")

const BACK := Color(0.09, 0.07, 0.12)
const PANEL := Color(0.14, 0.11, 0.2)
const LEFT_WIDTH := 340.0
const CARD_WIDTH := 230.0
const COMMON := 0  # indices into Loot.RARITIES
const UNCOMMON := 1

var profile: Profile
var module: Module

var _level: Label
var _upgrade: Button
var _crystals: Label
var _forge_kind := "sword"  # the item type picked for forging
var _held: Array[Label] = []  # ingot counts, one per rarity
var _forge_buttons: Array[Button] = []
var _melt_all: Button
var _melt_uncommon: Button
var _empty: Label
var _cards: HFlowContainer


func _ready() -> void:
	layer = 2
	var back := ColorRect.new()  # also stops clicks reaching the buildings
	back.color = BACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	margin.add_child(page)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	page.add_child(header)
	var title := _label(header, module.display_name, 34)
	title.add_theme_color_override("font_color", module.colour)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crystals = _label(header, "")
	_level = _label(header, "")
	_upgrade = _button(header, "", func() -> void: upgrade_requested.emit())
	_button(header, "Done", func() -> void: closed.emit()).grab_focus()

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 32)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	_build_forge(_column(body, LEFT_WIDTH))
	_build_melt(body)

	refresh()
	_update()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		closed.emit()


## Updates the Crystals, level and upgrade button.
func refresh() -> void:
	_crystals.text = "Crystals: %d" % profile.crystals
	_level.text = "Level %d of %d" % [profile.level(module), module.max_level()]
	var cost := profile.upgrade_cost(module)
	_upgrade.visible = cost > 0
	_upgrade.text = "Upgrade for %d Crystals" % cost
	_upgrade.disabled = profile.crystals < cost
	_upgrade.tooltip_text = "Upgrades change the building."


## A scrolling column, so that nothing is lost in a small window.
func _column(parent: Node, width: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = width
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)
	return column


func _build_forge(column: VBoxContainer) -> void:
	for hero: String in Equipment.CHARACTERS:
		var stats := profile.stats(hero)
		_label(column, Equipment.CHARACTERS[hero], 18)
		for weapon: Array in [["Blade", Weapons.BLADE_DAMAGE, Weapons.BLADE_INTERVAL],
				["Bow", Weapons.BOW_DAMAGE, Weapons.BOW_INTERVAL]]:
			_label(column, "%s: %.1f damage, every %.2f s" % [weapon[0],
					weapon[1] * stats.attack_damage, weapon[2] * stats.attack_cooldown])
	column.add_child(HSeparator.new())
	_label(column, "Forge", 22)
	_label(column, "%d ingots make one random item of the next rarity." % Profile.FORGE_COST, 13)
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 36
	for kind: String in Loot.KINDS:
		picker.add_item(Loot.KINDS[kind])
		picker.set_item_metadata(-1, kind)
	picker.item_selected.connect(func(index: int) -> void:
		_forge_kind = picker.get_item_metadata(index)
		_update_forge())
	column.add_child(picker)

	for rarity in Loot.RARITIES.size():
		var held := _label(column, "")
		held.add_theme_color_override("font_color", Loot.RARITIES[rarity].colour)
		_held.append(held)
		if rarity < Loot.RARITIES.size() - 1:  # nothing is above the last rarity
			_forge_buttons.append(_button(column, "", _forge.bind(rarity)))


func _build_melt(parent: Node) -> void:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 10)
	parent.add_child(side)
	_label(side, "Melt down", 22)
	var help := _label(side, "An item becomes 1 ingot of its rarity. This cannot be undone. "
			+ "Unequip an item at the Scholar to melt it.", 13)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bulk := HFlowContainer.new()  # wraps in a narrow window
	bulk.add_theme_constant_override("h_separation", 10)
	bulk.add_theme_constant_override("v_separation", 10)
	side.add_child(bulk)
	_melt_all = _button(bulk, "", _on_melt_all.bind(COMMON))
	_melt_uncommon = _button(bulk, "", _on_melt_all.bind(UNCOMMON))
	_empty = _label(side, "Your stash is empty.")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	side.add_child(scroll)
	_cards = HFlowContainer.new()
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("h_separation", 12)
	_cards.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_cards)


## Brings the ingots, buttons and cards up to date with the profile.
func _update() -> void:
	for rarity in _held.size():
		_held[rarity].text = "%s ingots: %d" % [Loot.RARITIES[rarity].name, profile.ingots[rarity]]
	_update_forge()
	_update_bulk(_melt_all, COMMON)
	_update_bulk(_melt_uncommon, UNCOMMON)
	_empty.visible = profile.stash.is_empty()
	for card in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()
	var order := range(profile.stash.size())
	order.sort_custom(_before)
	for i: int in order:
		_card(i)


func _update_bulk(button: Button, rarity: int) -> void:
	var count := profile.unworn(rarity).size()
	button.text = "Melt All Unequipped %s Items (%d)" % [Loot.RARITIES[rarity].name, count]
	button.disabled = count == 0


## Card order: lowest rarity first, then A to Z by name.
func _before(a: int, b: int) -> bool:
	var first := profile.stash[a]
	var second := profile.stash[b]
	if first.rarity != second.rarity:
		return first.rarity < second.rarity
	var order := Loot.title(first).naturalnocasecmp_to(Loot.title(second))
	if order != 0:
		return order < 0
	return a > b  # same name: newest first


func _update_forge() -> void:
	for rarity in _forge_buttons.size():
		_forge_buttons[rarity].text = "Forge %s %s" % [Loot.RARITIES[rarity + 1].name,
				Loot.KINDS[_forge_kind]]
		_forge_buttons[rarity].disabled = not profile.can_forge(rarity)


func _card(index: int) -> void:
	var item := profile.stash[index]
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = CARD_WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Loot.colour(item)
	style.border_width_left = 4
	style.set_content_margin_all(12)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	_cards.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	var title := _label(column, Loot.title(item), 17)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override("font_color", Loot.colour(item))
	var bonuses := _label(column, Loot.describe(item), 13)
	bonuses.size_flags_vertical = Control.SIZE_EXPAND_FILL  # lines up the buttons

	var who := profile.wearer(index)
	if who != "":
		var worn := _label(column, "Worn on " + Equipment.CHARACTERS[who], 14)
		worn.custom_minimum_size.y = 40
		worn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		_button(column, "Melt into %s ingot" % Loot.RARITIES[item.rarity].name,
				_melt.bind(index))


# Each updates the screen afterwards, deferred so the pressed button is done with.
func _forge(rarity: int) -> void:
	var item := profile.forge(rarity, _forge_kind)
	if item.is_empty():
		return
	Sound.play("mend")
	_update.call_deferred()
	var popup := ItemPopup.new()
	popup.item = item
	add_child(popup)


func _melt(index: int) -> void:
	if not profile.melt(index):
		return
	Sound.play("block")
	_update.call_deferred()


func _on_melt_all(rarity: int) -> void:
	if profile.melt_all(rarity) == 0:
		return
	Sound.play("block")
	_update.call_deferred()


func _label(parent: Node, text: String, font_size := 16) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(100, 40)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
