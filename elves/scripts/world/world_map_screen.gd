extends CanvasLayer
## Full-screen 2D map. Pick a place to see what waits there, then
## start the battle or close. Esc closes that window, then returns to the fortress.

signal chosen(id: String)
signal friends_requested
signal closed

const Locations := preload("res://scripts/world/locations.gd")
const Profile := preload("res://scripts/profile.gd")
const COLOURS := {"camp": Color(0.75, 0.55, 0.3), "village": Color(0.45, 0.65, 0.3),
		"city": Color(0.3, 0.5, 0.85), "ruin": Color(0.55, 0.55, 0.55), "dungeon": Color(0.55, 0.2, 0.55)}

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
	_map = Control.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.draw.connect(_draw_map)
	_map.resized.connect(_map.queue_redraw)
	add_child(_map)
	for place in Locations.ALL:
		var button := Button.new()
		button.text = place.name
		button.anchor_left = place.at.x
		button.anchor_right = place.at.x
		button.anchor_top = place.at.y
		button.anchor_bottom = place.at.y
		button.grow_horizontal = Control.GROW_DIRECTION_BOTH
		button.offset_top = 16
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
	bar.add_child(hint)
	_build_popup()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _popup.visible:
			_popup.visible = false
		else:
			closed.emit()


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
	var totals := {"hero": 0, "melee": 0, "ranged": 0, "incubus": 0}
	for group: Dictionary in groups:
		totals.hero += int(group.get("hero", false))
		for minion: String in ["melee", "ranged", "incubus"]:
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
	for minion: String in ["melee", "ranged", "incubus"]:
		if totals[minion] > 0:
			lines.append("  %s minions: %d" % [minion.capitalize(), totals[minion]])
	return "\n".join(lines)


func _draw_map() -> void:
	var size := _map.size
	_map.draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.28, 0.4))  # sea
	var coast := PackedVector2Array()
	for p: Vector2 in [Vector2(0.04, 0.2), Vector2(0.3, 0.11), Vector2(0.55, 0.15), Vector2(0.9, 0.12),
			Vector2(0.96, 0.5), Vector2(0.8, 0.9), Vector2(0.5, 0.95), Vector2(0.06, 0.9)]:
		coast.append(p * size)
	_map.draw_colored_polygon(coast, Color(0.62, 0.56, 0.38))
	for p: Vector2 in [Vector2(0.4, 0.26), Vector2(0.45, 0.22), Vector2(0.74, 0.46), Vector2(0.78, 0.4)]:
		var at := p * size
		_map.draw_colored_polygon(PackedVector2Array([at + Vector2(-34, 24), at + Vector2(0, -30),
				at + Vector2(34, 24)]), Color(0.36, 0.3, 0.27))
	for p: Vector2 in [Vector2(0.1, 0.55), Vector2(0.13, 0.58), Vector2(0.54, 0.66), Vector2(0.57, 0.63)]:
		_map.draw_circle(p * size, 22, Color(0.2, 0.38, 0.2))
	for i in Locations.ALL.size() - 1:  # roads
		_map.draw_dashed_line(Locations.ALL[i].at * size, Locations.ALL[i + 1].at * size,
				Color(0.35, 0.24, 0.14), 3.0, 10.0)
	for place in Locations.ALL:
		_map.draw_circle(place.at * size, 15, Color.BLACK)
		_map.draw_circle(place.at * size, 12, COLOURS[place.kind])
