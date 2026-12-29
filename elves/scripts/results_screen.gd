extends CanvasLayer
## Shown when a battle is over: the kills of every allied hero and minion, and
## the Crystals, ingots and gear brought home.

const Loot := preload("res://scripts/fortress/loot.gd")

const PANEL := Color(0.09, 0.07, 0.12, 0.96)
const GOLD := Color(1, 0.84, 0.4)

var title := ""
var allies: Array = []  # {"name", "colour", "kills"}, as match.ally_kills() gives them
var rewards := {}       # as in match.gd

var _note: Label
var _buttons: HBoxContainer


func _ready() -> void:
	layer = 3
	var shade := ColorRect.new()  # also keeps clicks away from the fight
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 120)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_content_margin_all(20)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	panel.add_child(page)

	_label(page, title, 48).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note = _label(page, rewards.note, 18)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.visible = _note.text != ""

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 32)
	page.add_child(columns)
	_kill_list(_column(columns, "Kills"))
	_loot_list(_column(columns, "Acquired"))

	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 16)
	page.add_child(_buttons)


## A line under the title, such as that the friend has left.
func set_note(text: String) -> void:
	_note.text = text
	_note.visible = true


## Replaces the buttons with these [text, action] pairs. None takes the focus, so
## that a key still held from the fight cannot skip the screen.
func set_buttons(entries: Array) -> void:
	for old in _buttons.get_children():
		_buttons.remove_child(old)
		old.queue_free()
	for entry: Array in entries:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(200, 48)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(entry[1])
		_buttons.add_child(button)


func _kill_list(list: VBoxContainer) -> void:
	for ally: Dictionary in allies:
		var row := HBoxContainer.new()
		list.add_child(row)
		var who := _label(row, ally.name, 18, ally.colour)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(row, "%d %s" % [ally.kills, "kill" if ally.kills == 1 else "kills"], 18)


## Crystals, then ingots and gear, the best first.
func _loot_list(list: VBoxContainer) -> void:
	if rewards.crystals > 0:
		_label(list, "%d Crystals" % rewards.crystals, 18, GOLD)
	for rarity in range(Loot.RARITIES.size() - 1, -1, -1):
		var count: int = rewards.ingots.count(rarity)
		if count > 0:
			_label(list, "%d x %s ingot%s" % [count, Loot.RARITIES[rarity].name,
					"" if count == 1 else "s"], 18, Loot.RARITIES[rarity].colour)
	var items: Array = rewards.items.duplicate()
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rarity > b.rarity)
	for item: Dictionary in items:
		_label(list, "%s (%s)" % [Loot.title(item), Loot.RARITIES[item.rarity].name],
				18, Loot.colour(item))
		_label(list, Loot.describe(item), 13)
	if items.is_empty() and rewards.ingots.is_empty():
		_label(list, "No gear or ingots this time.", 16)


## A headed list that scrolls when it is long. Returns where the rows go.
func _column(parent: Node, heading: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	_label(column, heading, 24)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _label(parent: Node, text: String, font_size := 16, colour := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART \
			if parent is VBoxContainer else TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label
