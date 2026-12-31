extends CanvasLayer
## Full-screen 2D map. Pick a place to see what waits there, then
## start the battle or close. Esc closes that window, then returns to the fortress.

signal chosen(id: String)
signal friends_requested
signal closed

const Locations := preload("res://scripts/world/locations.gd")
const Profile := preload("res://scripts/profile.gd")
const MapArt := preload("res://scripts/world/world_map_art.gd")
var profile: Profile  # set before adding to the scene

var _map: Control
var _popup: Control  # the window for the picked place
var _title: Label
var _description: Label
var _enemies: Label
var _bring: CheckButton
var _start: Button
var _selected := ""


func _ready() -> void:
	_map = MapArt.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_map)
	for place in Locations.ALL:
		var button := Button.new()
		button.text = place.name
		button.anchor_left = place.at.x
		button.anchor_right = place.at.x
		button.anchor_top = place.at.y
		button.anchor_bottom = place.at.y
		button.grow_horizontal = Control.GROW_DIRECTION_BOTH
		button.offset_top = 22
		_style_name(button)
		button.pressed.connect(_select.bind(place))
		_map.add_child(button)

	var bar := HBoxContainer.new()
	bar.position = Vector2(20, 16)
	bar.add_theme_constant_override("separation", 14)
	add_child(bar)
	_button(bar, "Back (Esc)", func() -> void: closed.emit())
	_button(bar, "Friends & map upgrades", func() -> void: friends_requested.emit())
	var hint := Label.new()
	hint.text = "Choose a place."
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 6)
	bar.add_child(hint)
	_build_popup()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _popup.visible:
			_popup.visible = false
		else:
			closed.emit()


## A place's name, as a small scroll on the map.
func _style_name(button: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1.0, 0.95, 0.76) if state in ["hover", "pressed"] else Color(0.93, 0.85, 0.64)
		box.border_color = Color(0.32, 0.2, 0.1)
		box.set_border_width_all(2)
		box.set_corner_radius_all(4)
		box.content_margin_left = 9
		box.content_margin_right = 9
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		box.draw_center = state != "focus"
		button.add_theme_stylebox_override(state, box)
	for colour: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		button.add_theme_color_override(colour, Color(0.16, 0.11, 0.07))
	button.add_theme_font_size_override("font_size", 15)


## A small window over the middle of the map, hidden until a place is picked.
func _build_popup() -> void:
	# Dims the map and stops clicks reaching it while the window is open.
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	add_child(shade)
	_popup = shade
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 420
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.07, 0.12, 0.98)
	style.set_content_margin_all(20)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	_title = _label(column, 26)
	_description = _label(column, 16)
	column.add_child(HSeparator.new())
	_enemies = _label(column, 16)
	_bring = CheckButton.new()
	_bring.button_pressed = profile.bring_covens
	_bring.toggled.connect(func(on: bool) -> void:
		profile.bring_covens = on
		profile.save())
	column.add_child(_bring)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	_button(buttons, "Close", func() -> void: _popup.visible = false)
	_start = _button(buttons, "Start battle", func() -> void: chosen.emit(_selected))


func _label(parent: Control, font_size: int) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 40
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _select(place: Dictionary) -> void:
	_selected = place.id
	_title.text = place.name
	_description.text = place.description
	_enemies.text = _enemy_text(place)
	var count := profile.minion_count()
	_bring.text = "Bring minion covens (%d)" % count
	_bring.disabled = count == 0
	_bring.visible = place.id != "training"  # minions do not train
	_popup.visible = true
	_start.grab_focus()


## Everyone to be beaten there, added up over all waves or camps.
func _enemy_text(place: Dictionary) -> String:
	if place.id == "training":
		return "Enemies: none, only scarecrows"
	var groups: Array = place.get("groups", [place])
	var totals := {"hero": 0, "succubus": 0, "incubus": 0}
	for group: Dictionary in groups:
		totals.hero += int(group.get("hero", false))
		for minion: String in ["succubus", "incubus"]:
			totals[minion] += group.get(minion, 0)
	var heading := "Enemies"
	match place.get("battle", "arena"):
		"defense":
			heading = "Defense, %d waves. Enemies in all" % groups.size()
		"exploration":
			var camps := groups.filter(func(g: Dictionary) -> bool: return not g.has("band"))
			heading = "Exploration: %d camps, patrols and ambushes. Enemies in all" % camps.size()
	var lines := PackedStringArray([heading + ":"])
	if totals.hero > 0:
		lines.append("  Enemy hero: %d" % totals.hero)
	for minion: String in ["succubus", "incubus"]:
		if totals[minion] > 0:
			lines.append("  %s minions: %d" % [minion.capitalize(), totals[minion]])
	return "\n".join(lines)
