extends CanvasLayer
## Title screen: choose a mode and the abilities for Q, E and R.

signal chosen(training: bool)

const Caster := preload("res://scripts/caster.gd")

var loadout: Array[int]  # shared with main.gd, so the choice is remembered

var _pickers: Array[OptionButton] = []


func _ready() -> void:
	var back := ColorRect.new()
	back.color = Color(0.09, 0.07, 0.12)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 340
	column.add_theme_constant_override("separation", 10)
	centre.add_child(column)

	_label(column, "DUEL", 56)
	_button(column, "Duel", false)
	_button(column, "Training", true)

	for slot in 3:
		var row := HBoxContainer.new()
		column.add_child(row)
		var key := Label.new()
		key.text = "QER"[slot]
		key.custom_minimum_size.x = 30
		row.add_child(key)
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for ability in Caster.ALL:
			picker.add_item("%s · %s" % [ability.display_name, ability.affinity])
		picker.select(loadout[slot])
		picker.item_selected.connect(_pick.bind(slot))
		row.add_child(picker)
		_pickers.append(picker)

	_label(column, "WASD move · Mouse aim · Left click attack · Right click dash (Elves: hold for stealth)\n"
			+ "Space jump / hover · Shift block · F swap · M mute · Esc pause", 13)


## An ability can only be in one slot, so picking a used one swaps the two.
func _pick(index: int, slot: int) -> void:
	var other := loadout.find(index)
	if other >= 0 and other != slot:
		loadout[other] = loadout[slot]
		_pickers[other].select(loadout[other])
	loadout[slot] = index


func _label(parent: Node, text: String, font_size: int) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)


func _button(parent: Node, text: String, training: bool) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	button.pressed.connect(func() -> void: chosen.emit(training))
	parent.add_child(button)
