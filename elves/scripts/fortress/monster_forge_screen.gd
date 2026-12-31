extends CanvasLayer
## Full-screen Monster Forge: creating minions on the left, the covens they join
## on the right, where minions are also upgraded.

signal closed

const Covens := preload("res://scripts/fortress/covens.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Module := preload("res://scripts/fortress/module.gd")
const Profile := preload("res://scripts/profile.gd")
const Sound := preload("res://scripts/sound.gd")

const BACK := Color(0.09, 0.07, 0.12)
const PANEL := Color(0.14, 0.11, 0.2)
const LEFT_WIDTH := 320.0
const POWER_WIDTH := 52.0

var profile: Profile
var module: Module

var _crystals: Label
var _held: Label
var _held_uncommon: Label
var _created: Label  # says who was made last
var _create_buttons := {}  # kind -> Button
var _slots: HBoxContainer
var _edit_buttons: Array[Array] = []  # per coven, its minions' Edit buttons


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


## Updates the Crystals.
func refresh() -> void:
	_crystals.text = "Crystals: %d" % profile.crystals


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
	_label(column, "Upgrade a minion", 22)
	_held_uncommon = _label(column, "", 18)
	_held_uncommon.add_theme_color_override("font_color", Loot.RARITIES[1].colour)
	_note(column, "A Common minion with %d Power can become Uncommon for %d Uncommon ingots."
			% [Profile.UPGRADE_POWER, Profile.UPGRADE_COST])


## Brings the ingots, buttons and covens up to date with the profile.
func _update() -> void:
	_held.text = "Common ingots: %d" % profile.ingots[0]
	_held_uncommon.text = "Uncommon ingots: %d" % profile.ingots[1]
	for kind: String in _create_buttons:
		_create_buttons[kind].disabled = not profile.can_create_minion(kind)
		var at := profile.coven_of(kind)
		var full: bool = at >= 0 and profile.covens[at].minions.size() >= Covens.MAX_MINIONS
		_create_buttons[kind].tooltip_text = "This coven is full." if full else ""
	for slot in _slots.get_children():
		_slots.remove_child(slot)
		slot.queue_free()
	_edit_buttons.clear()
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
			func(text: String) -> void: profile.rename_coven(index, text), 22)
	title.tooltip_text = "Rename the coven."
	var count: int = coven.minions.size()
	var size_text := "%d of %d %s" % [count, Covens.MAX_MINIONS, kind.plural]
	if count >= Covens.MAX_MINIONS:
		size_text += " (full)"
	_label(column, size_text, 14)

	var heading := HBoxContainer.new()  # over the Power column
	heading.add_theme_constant_override("separation", 0)
	column.add_child(heading)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(gap)
	var power_title := _label(heading, "Power", 14)
	power_title.custom_minimum_size.x = POWER_WIDTH
	power_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_title.tooltip_text = "Battles plus kills."
	power_title.mouse_filter = Control.MOUSE_FILTER_STOP  # or no tooltip
	var beside_bar := Control.new()  # keeps the title clear of the scroll bar
	heading.add_child(beside_bar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var bar := scroll.get_v_scroll_bar()
	var fit_heading := func() -> void:
		beside_bar.custom_minimum_size.x = bar.get_combined_minimum_size().x if bar.visible else 0.0
	bar.visibility_changed.connect(fit_heading)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var buttons := []
	buttons.resize(count)  # in the coven's own order, whatever the rows' order
	for i in _by_power(coven.minions):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		list.add_child(row)
		var who := VBoxContainer.new()  # the name, with the rarity under it
		who.add_theme_constant_override("separation", 0)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(who)
		var tier: Dictionary = Loot.RARITIES[coven.minions[i].tier]
		var edit := _name_field(who,
				func() -> String: return profile.covens[index].minions[i].name,
				func(text: String) -> void: profile.rename_minion(index, i, text),
				16, tier.colour)
		edit.tooltip_text = "Rename this minion."
		buttons[i] = edit
		var standing := HBoxContainer.new()  # the rarity, and Upgrade once ready
		standing.add_theme_constant_override("separation", 8)
		who.add_child(standing)
		var rank := _label(standing, tier.name, 14)
		rank.add_theme_color_override("font_color", tier.colour)
		if profile.ready_to_upgrade(index, i):
			_upgrade_button(standing, index, i)
		var info := VBoxContainer.new()  # stacked, to leave the name its room
		info.add_theme_constant_override("separation", 0)
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.custom_minimum_size.x = 76  # keeps the column straight
		row.add_child(info)
		var fought: int = coven.minions[i].battles
		_label(info, "%d %s" % [fought, "battle" if fought == 1 else "battles"], 13)
		var slain: int = coven.minions[i].kills
		_label(info, "%d %s" % [slain, "kill" if slain == 1 else "kills"], 13)
		var power := _label(row, str(Profile.minion_power(coven.minions[i])), 18)
		power.custom_minimum_size.x = POWER_WIDTH
		power.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		power.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_edit_buttons.append(buttons)


## The minions' places in their coven, highest Power first. Equals keep the
## order they joined in.
func _by_power(minions: Array) -> Array:
	var order := range(minions.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first := Profile.minion_power(minions[a])
		var second := Profile.minion_power(minions[b])
		return a < b if first == second else first > second)
	return order


func _upgrade_button(parent: Node, coven: int, index: int) -> void:
	var button := Button.new()
	button.text = "Upgrade (%d ingots)" % Profile.UPGRADE_COST
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Loot.RARITIES[1].colour)
	button.disabled = not profile.can_upgrade_minion(coven, index)
	button.tooltip_text = "Become Uncommon for %d Uncommon ingots." % Profile.UPGRADE_COST
	button.pressed.connect(_upgrade.bind(coven, index))
	parent.add_child(button)


## A name shown as fixed text, with a small Edit button that swaps in a text
## box. Enter, Save or clicking elsewhere keeps the new name, Esc drops it, and
## a blank name keeps the old one. Returns the button.
func _name_field(parent: Node, current: Callable, rename: Callable, font_size := 16,
		colour := Color.WHITE) -> Button:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var label := _label(box, current.call(), font_size)
	label.add_theme_color_override("font_color", colour)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var field := LineEdit.new()
	field.max_length = Covens.NAME_LENGTH
	field.custom_minimum_size.y = 36
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", font_size)
	field.visible = false
	box.add_child(field)
	var button := Button.new()
	button.text = "Edit"
	button.custom_minimum_size = Vector2(52, 28)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 13)
	box.add_child(button)

	var finish := func(keep: bool) -> void:
		if not field.visible:
			return  # already finished
		if keep:
			rename.call(field.text)
		label.text = current.call()
		field.visible = false
		label.visible = true
		button.text = "Edit"
		button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(func() -> void:
		if field.visible:
			finish.call(true)
			button.grab_focus()
			return
		field.text = current.call()
		label.visible = false
		field.visible = true
		button.text = "Save"
		# Clicking Save must not first take the focus from the text box.
		button.focus_mode = Control.FOCUS_NONE
		field.grab_focus()
		field.edit()
		field.select_all())
	field.text_submitted.connect(func(_text: String) -> void:
		finish.call(true)
		button.grab_focus())
	field.focus_exited.connect(func() -> void: finish.call(true))
	field.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			field.accept_event()  # or Esc would close the whole screen
			finish.call(false)
			button.grab_focus())
	return button


func _create(kind: String) -> void:
	var minion := profile.create_minion(kind)
	if minion.is_empty():
		return
	Sound.play("mend")
	var at := profile.coven_of(kind)
	_created.text = "%s has joined %s. Press Edit to change the name." \
			% [minion.name, profile.covens[at].name]
	_update()
	_show_minion(at, profile.covens[at].minions.size() - 1)


func _upgrade(coven: int, index: int) -> void:
	if not profile.upgrade_minion(coven, index):
		return
	Sound.play("forge")
	_update()
	_show_minion(coven, index)


## Focuses a minion's Edit button, which scrolls to it, once the list has been
## laid out.
func _show_minion(coven: int, index: int) -> void:
	var button: Button = _edit_buttons[coven][index]
	await get_tree().process_frame
	if is_instance_valid(button):
		button.grab_focus()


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
