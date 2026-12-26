extends CanvasLayer
## A small window showing one new item over the fortress. OK or Esc closes it.

const Loot := preload("res://scripts/fortress/loot.gd")

const WIDTH := 320.0

var item := {}  # set before adding to the tree


func _ready() -> void:
	layer = 3
	var shade := ColorRect.new()  # dims the fortress and stops clicks reaching it
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.07, 0.12)
	style.border_color = Loot.colour(item)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)

	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_label(column, "Forged!", 26)
	_label(column, Loot.title(item), 20).add_theme_color_override("font_color", Loot.colour(item))
	_label(column, "%s %s" % [Loot.RARITIES[item.rarity].name, Loot.KINDS[item.slot]], 13)
	column.add_child(HSeparator.new())
	_label(column, Loot.describe(item), 16)

	var button := Button.new()
	button.text = "OK"
	button.custom_minimum_size.y = 44
	button.pressed.connect(queue_free)
	column.add_child(button)
	button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()  # leaves the Blacksmith open
		queue_free()


func _label(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
