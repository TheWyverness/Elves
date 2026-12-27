extends CanvasLayer
## Full-screen Vault: every item in the stash, best rarity first and then by
## name, with a filter for the effect it gives.

signal closed
signal upgrade_requested

const Equipment := preload("res://scripts/fortress/equipment.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Module := preload("res://scripts/fortress/module.gd")
const Profile := preload("res://scripts/profile.gd")

const BACK := Color(0.09, 0.07, 0.12)
const PANEL := Color(0.14, 0.11, 0.2)
const CARD_WIDTH := 260.0

## Filter name -> the stat ids (as in loot.gd) that count as that effect.
## An item shows under every filter that one of its bonuses belongs to.
## Every stat in Loot.BONUSES should be listed here.
const FILTERS := {
	"Attack": ["attack_damage", "attack_cooldown"],
	"Block and parry": ["block_charges", "parry_window"],
	"Critical hits": ["crit_chance", "crit_damage"],
	"Dash": ["dash_distance", "dash_cooldown"],
	"Flight": ["flight_speed", "flight_cost"],
	"HP": ["max_health"],
	"Move speed": ["move_speed"],
	"Stamina": ["max_stamina", "stamina_regen"],
}
const ALL := "All effects"

var profile: Profile
var module: Module

var _level: Label
var _upgrade: Button
var _crystals: Label
var _filter: OptionButton
var _count: Label
var _empty: Label
var _scroll: ScrollContainer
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

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 12)
	page.add_child(toolbar)
	_label(toolbar, "Filter by effect")
	_filter = OptionButton.new()
	_filter.custom_minimum_size = Vector2(220, 40)
	_filter.add_item(ALL)
	for effect: String in FILTERS:
		_filter.add_item(effect)
	_filter.item_selected.connect(func(_index: int) -> void:
		_fill()
		_scroll.scroll_vertical = 0)
	toolbar.add_child(_filter)
	_count = _label(toolbar, "")

	_empty = _label(page, "")

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	page.add_child(_scroll)
	_cards = HFlowContainer.new()  # as many cards across as the window fits
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("h_separation", 12)
	_cards.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_cards)

	refresh()
	_fill()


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


## Rebuilds the cards for the chosen filter.
func _fill() -> void:
	for card in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()

	var effect := _filter.get_item_text(_filter.selected)
	var shown := range(profile.stash.size()).filter(func(i: int) -> bool:
		return _gives(profile.stash[i], effect))
	shown.sort_custom(_before)
	for i: int in shown:
		_card(i)

	_count.text = "%d of %d items. Wear them at the Scholar." % [shown.size(), profile.stash.size()]
	_empty.visible = shown.is_empty()
	if profile.stash.is_empty():
		_empty.text = "Your stash is empty. Win a fight to find loot."
	else:
		_empty.text = "No items with a %s bonus. Pick another effect." % effect


func _gives(item: Dictionary, effect: String) -> bool:
	if effect == ALL:
		return true
	return FILTERS[effect].any(func(id: String) -> bool: return id in item.bonuses)


## Stash order: highest rarity first, then A to Z by name.
func _before(a: int, b: int) -> bool:
	var first := profile.stash[a]
	var second := profile.stash[b]
	if first.rarity != second.rarity:
		return first.rarity > second.rarity
	var order := Loot.title(first).naturalnocasecmp_to(Loot.title(second))
	if order != 0:
		return order < 0
	return a > b  # same name: newest first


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
	_label(column, "%s %s" % [Loot.RARITIES[item.rarity].name, Loot.KINDS[item.slot]], 13)
	var bonuses := _label(column, Loot.describe(item), 13)
	bonuses.size_flags_vertical = Control.SIZE_EXPAND_FILL  # lines up the buttons

	var who := profile.wearer(index)
	if who != "":
		var worn := _label(column, "Worn on " + Equipment.CHARACTERS[who], 14)
		worn.custom_minimum_size.y = 40
		worn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		_button(column, "Discard", _discard.bind(index))


func _discard(index: int) -> void:
	profile.discard(index)
	# Deferred so the pressed button is done with. Stash indices have shifted,
	# so every card is made again.
	_fill.call_deferred()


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
