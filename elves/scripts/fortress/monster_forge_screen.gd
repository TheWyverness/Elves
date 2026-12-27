extends CanvasLayer
## Full-screen Monster Forge: creating minions on the left, the covens they join
## on the right.

signal closed
signal upgrade_requested

const Covens := preload("res://scripts/fortress/covens.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Module := preload("res://scripts/fortress/module.gd")
const Profile := preload("res://scripts/profile.gd")
const Sound := preload("res://scripts/sound.gd")

const BACK := Color(0.09, 0.07, 0.12)
const PANEL := Color(0.14, 0.11, 0.2)
const LEFT_WIDTH := 320.0

var profile: Profile
var module: Module

var _level: Label
var _upgrade: Button
var _crystals: Label
var _held: Label
var _created: Label  # says who was made last
var _create_buttons := {}  # kind -> Button
var _slots: HBoxContainer
var _fields: Array[Array] = []  # per coven, its minions' name fields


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
	_build_create(body)
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", 16)
	_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_slots)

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


func _build_create(parent: Node) -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = LEFT_WIDTH
	column.add_theme_constant_override("separation", 10)
	parent.add_child(column)
	_label(column, "Create a minion", 22)
	_held = _label(column, "", 18)
	_held.add_theme_color_override("font_color", Loot.RARITIES[0].colour)
	_note(column, "%d Common ingots make 1 Common minion. " % Profile.MINION_COST
			+ "Melt Common items at the Blacksmith for more ingots.")
	for kind: String in Covens.KINDS:
		_create_buttons[kind] = _button(column, "Create %s (%s)"
				% [Covens.KINDS[kind].name, Covens.KINDS[kind].sex.to_lower()],
				_create.bind(kind))
	_created = _note(column, "")


## Brings the ingots, buttons and covens up to date with the profile.
func _update() -> void:
	_held.text = "Common ingots: %d" % profile.ingots[0]
	for kind: String in _create_buttons:
		_create_buttons[kind].disabled = not profile.can_create_minion(kind)
		var at := profile.coven_of(kind)
		var full: bool = at >= 0 and profile.covens[at].minions.size() >= Covens.MAX_MINIONS
		_create_buttons[kind].tooltip_text = "This coven is full." if full else ""
	for slot in _slots.get_children():
		_slots.remove_child(slot)
		slot.queue_free()
	_fields.clear()
	for i in Covens.MAX_COVENS:
		_slot(i)


func _slot(index: int) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = module.colour
	style.border_width_top = 4 if index < profile.covens.size() else 0
	style.set_content_margin_all(14)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	_slots.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	if index >= profile.covens.size():
		_label(column, "Empty coven slot", 22)
		_note(column, "The first minion of a new kind founds a coven here.")
		return

	var coven := profile.covens[index]
	var kind: Dictionary = Covens.KINDS[coven.kind]
	var title := _name_field(column, func() -> String: return profile.covens[index].name,
			func(text: String) -> void: profile.rename_coven(index, text))
	title.add_theme_font_size_override("font_size", 22)
	title.tooltip_text = "Click to rename the coven."
	var count: int = coven.minions.size()
	var size_text := "%d of %d %s" % [count, Covens.MAX_MINIONS, kind.plural]
	if count >= Covens.MAX_MINIONS:
		size_text += " (full)"
	_label(column, size_text, 14)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var fields := []
	for i in count:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		list.add_child(row)
		var field := _name_field(row,
				func() -> String: return profile.covens[index].minions[i].name,
				func(text: String) -> void: profile.rename_minion(index, i, text))
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fields.append(field)
		var tier: Dictionary = Loot.RARITIES[coven.minions[i].tier]
		var rank := _label(row, "%s, %s" % [tier.name, kind.sex.to_lower()], 14)
		rank.add_theme_color_override("font_color", tier.colour)
	_fields.append(fields)


## A name that can be typed over. It is saved as it is typed; if it is left
## blank, the old name comes back.
func _name_field(parent: Node, current: Callable, rename: Callable) -> LineEdit:
	var field := LineEdit.new()
	field.text = current.call()
	field.max_length = Covens.NAME_LENGTH
	field.custom_minimum_size.y = 36
	field.text_changed.connect(rename)
	field.focus_exited.connect(func() -> void: field.text = current.call())
	parent.add_child(field)
	return field


func _create(kind: String) -> void:
	var minion := profile.create_minion(kind)
	if minion.is_empty():
		return
	Sound.play("mend")
	var at := profile.coven_of(kind)
	_created.text = "%s has joined %s. Type to change the name." \
			% [minion.name, profile.covens[at].name]
	_update()
	# Ready to be renamed, once the list has been laid out and can scroll to it.
	var field: LineEdit = _fields[at].back()
	await get_tree().process_frame
	if is_instance_valid(field):
		field.grab_focus()
		field.edit()
		field.select_all()


func _label(parent: Node, text: String, font_size := 16) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


## Small print that wraps.
func _note(parent: Node, text: String) -> Label:
	var label := _label(parent, text, 13)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(100, 40)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
