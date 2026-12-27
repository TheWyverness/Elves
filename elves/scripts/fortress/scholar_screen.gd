extends CanvasLayer
## Full-screen character setup: character, abilities, weapons, gear and stats.
## Every choice is saved as soon as it is made.

signal closed
signal upgrade_requested

const Caster := preload("res://scripts/caster.gd")
const CharacterModel := preload("res://scripts/character_model.gd")
const Equipment := preload("res://scripts/fortress/equipment.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Module := preload("res://scripts/fortress/module.gd")
const Profile := preload("res://scripts/profile.gd")
const Stats := preload("res://scripts/stats.gd")

const BACK := Color(0.09, 0.07, 0.12)
const PANEL := Color(0.14, 0.11, 0.2)

var profile: Profile
var module: Module

var _level: Label
var _upgrade: Button
var _abilities: Array[OptionButton] = []
var _crystals: Label
var _gear_pickers := {}  # slot id -> OptionButton
var _stat_rows := {}  # stat id -> [value label, upgrade button]
var _preview_world: SubViewport
var _preview_model: CharacterModel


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

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	page.add_child(columns)
	_character_column(_column(columns, "Character"))
	var middle := _column(columns, "Abilities")
	_ability_rows(middle)
	_label(middle, "Weapons", 22)
	_weapon_rows(middle)
	_gear_rows(_column(columns, "Gear"))
	_stats_rows(_column(columns, "Stats"))
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		closed.emit()


## Updates the Crystals, stats, level and upgrade buttons.
func refresh() -> void:
	_crystals.text = "Crystals: %d" % profile.crystals
	var stats := profile.stats()
	for id: String in _stat_rows:
		var rank: int = profile.upgrades[profile.character].get(id, 0)
		var cost := Stats.cost(id, rank, profile.character)
		if Stats.at_limit(id, stats[id]):
			cost = 0
		_stat_rows[id][0].text = Stats.text(id, stats[id])
		var button: Button = _stat_rows[id][1]
		button.text = "Max" if cost == 0 else "+ %d" % cost
		button.disabled = cost == 0 or profile.crystals < cost
		button.tooltip_text = "%s: rank %d of %d. Costs Crystals." % [
				Equipment.CHARACTERS[profile.character], rank,
				Stats.max_rank(id, profile.character)]
	_level.text = "Level %d of %d" % [profile.level(module), module.max_level()]
	var cost := profile.upgrade_cost(module)
	_upgrade.visible = cost > 0
	_upgrade.text = "Upgrade for %d Crystals" % cost
	_upgrade.disabled = profile.crystals < cost
	_upgrade.tooltip_text = "Upgrades change the building."


func _character_column(column: VBoxContainer) -> void:
	var picker := OptionButton.new()
	for id: String in Equipment.CHARACTERS:
		picker.add_item(Equipment.CHARACTERS[id])
		picker.set_item_metadata(-1, id)
		if id == profile.character:
			picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(index: int) -> void:
		profile.character = picker.get_item_metadata(index)
		profile.save()
		_show_model()
		_fill_gear()  # each hero has their own gear
		refresh())    # and their own stats
	column.add_child(picker)

	# The same model that fights, in a little world of its own.
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(view)
	_preview_world = view
	_show_model()
	var camera := Camera3D.new()
	camera.fov = 35.0
	camera.position = Vector3(0, 1.15, 4.6)
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, -30, 0)
	view.add_child(light)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.5, 0.45, 0.65)
	var world := WorldEnvironment.new()
	world.environment = environment
	view.add_child(world)


func _show_model() -> void:
	if _preview_model:
		_preview_model.queue_free()
	_preview_model = CharacterModel.new()
	_preview_model.hero = profile.character
	_preview_model.rotation.y = PI - 0.35  # turned to face us
	_preview_world.add_child(_preview_model)


func _ability_rows(column: VBoxContainer) -> void:
	for slot in 3:
		var picker := _row(column, "QER"[slot])
		for ability in Caster.ALL:
			picker.add_item("%s (%d s)" % [ability.display_name, ability.cooldown])
		picker.select(profile.loadout[slot])
		picker.item_selected.connect(_pick_ability.bind(slot))
		_abilities.append(picker)


## An ability can only be in one slot, so picking a used one swaps the two.
func _pick_ability(index: int, slot: int) -> void:
	var other := profile.loadout.find(index)
	if other >= 0 and other != slot:
		profile.loadout[other] = profile.loadout[slot]
		_abilities[other].select(profile.loadout[other])
	profile.loadout[slot] = index
	profile.save()


func _weapon_rows(column: VBoxContainer) -> void:
	for slot in Equipment.WEAPON_SLOTS:
		_item_row(column, slot)


func _gear_rows(column: VBoxContainer) -> void:
	for slot: String in Equipment.GEAR:
		if not slot in Equipment.WEAPON_SLOTS:
			_item_row(column, slot)
	_label(column, "Hover over an item to see its bonuses.\nPicking another hero's item moves it.", 13)
	_fill_gear()  # the weapon rows too, which were made first


## A drop-down of the stash items that can go in this weapon or gear slot.
func _item_row(column: VBoxContainer, slot: String) -> void:
	var picker := _row(column, Equipment.GEAR[slot][0])
	picker.fit_to_longest_item = false
	picker.item_selected.connect(func(index: int) -> void:
		profile.equip(slot, picker.get_item_id(index) - 1)
		_fill_gear()  # a ring may have changed hands
		refresh())    # items change stats
	_gear_pickers[slot] = picker


## Lists the stash items that fit each slot, best rarity first. An entry's id
## is its place in the stash plus one; 0 is the empty choice.
func _fill_gear() -> void:
	for slot: String in _gear_pickers:
		var picker: OptionButton = _gear_pickers[slot]
		picker.clear()
		var empty := "Empty"
		if slot in Equipment.WEAPON_SLOTS:
			empty = "Basic " + Loot.KINDS[Equipment.GEAR[slot][1]]
		picker.add_item(empty, 0)
		var fits := range(profile.stash.size()).filter(func(i: int) -> bool:
			return profile.stash[i].slot == Equipment.GEAR[slot][1])
		fits.sort_custom(func(a: int, b: int) -> bool:
			return profile.stash[a].rarity > profile.stash[b].rarity)
		var tooltip := ""
		var colour := Color.WHITE
		for i: int in fits:
			var item := profile.stash[i]
			var text := Loot.title(item)
			var help := Loot.describe(item)
			var who := profile.wearer(i)
			if who != "":
				var worn_on: String = "Worn on " + Equipment.CHARACTERS[who]
				text += " (%s)" % worn_on
				help += "\n" + worn_on
			picker.add_icon_item(Loot.icon(item), text, i + 1)
			picker.set_item_tooltip(picker.item_count - 1, help)
			if profile.gear[profile.character].get(slot, -1) == i:
				picker.select(picker.item_count - 1)
				tooltip = Loot.title(item) + "\n" + help
				colour = Loot.colour(item)
		picker.clip_text = true
		picker.tooltip_text = tooltip
		picker.add_theme_color_override("font_color", colour)


## Every gameplay stat, each with a button to buy its next rank.
func _stats_rows(column: VBoxContainer) -> void:
	column.get_parent().size_flags_stretch_ratio = 1.5
	var scroll := ScrollContainer.new()  # for short windows
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("v_separation", 2)
	scroll.add_child(grid)
	for id: String in Stats.DEFS:
		_label(grid, Stats.DEFS[id].label, 14).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := _label(grid, "", 14)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var button := _button(grid, "", func() -> void:
			if profile.buy_upgrade(id):
				refresh())
		button.custom_minimum_size = Vector2(58, 26)
		button.add_theme_font_size_override("font_size", 13)
		_stat_rows[id] = [value, button]


func _column(parent: Node, heading: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_content_margin_all(16)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	_label(column, heading, 22)
	return column


func _row(parent: Node, text: String) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_label(row, text).custom_minimum_size.x = 70
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.custom_minimum_size.y = 36
	row.add_child(picker)
	return picker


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
