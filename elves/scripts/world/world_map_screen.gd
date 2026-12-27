extends CanvasLayer
## Full-screen 2D map. Pick a place, then Fight. Esc returns to the fortress.

signal chosen(id: String)
signal friends_requested
signal closed

const Locations := preload("res://scripts/world/locations.gd")
const Profile := preload("res://scripts/profile.gd")
const COLOURS := {"camp": Color(0.75, 0.55, 0.3), "village": Color(0.45, 0.65, 0.3),
		"city": Color(0.3, 0.5, 0.85), "ruin": Color(0.55, 0.55, 0.55), "dungeon": Color(0.55, 0.2, 0.55)}

var profile: Profile  # set before adding to the scene

var _map: Control
var _bring: CheckButton
var _info: Label
var _fight: Button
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
	_info = Label.new()
	_info.text = "Choose a place."
	_info.add_theme_font_size_override("font_size", 20)
	bar.add_child(_info)
	_bring = CheckButton.new()
	_bring.text = "Bring minion covens (%d)" % profile.minion_count()
	_bring.button_pressed = profile.bring_covens
	_bring.toggled.connect(func(on: bool) -> void:
		profile.bring_covens = on
		profile.save())
	_bring.visible = false
	bar.add_child(_bring)
	_fight = _button(bar, "Fight!", func() -> void: chosen.emit(_selected))
	_fight.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 40
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _select(place: Dictionary) -> void:
	_selected = place.id
	var groups: Array = place.get("groups", [place])
	var melee := 0
	var ranged := 0
	var hero := false
	for group: Dictionary in groups:
		melee += group.get("melee", 0)
		ranged += group.get("ranged", 0)
		hero = hero or group.get("hero", false)
	var parts := PackedStringArray()
	if hero:
		parts.append("1 enemy hero")
	if melee + ranged > 0:
		parts.append("%d melee and %d ranged minions" % [melee, ranged])
	var text := " + ".join(parts) if parts else "practice targets"
	match place.get("battle", "arena"):
		"defense":
			text = "Defense, %d waves: %s" % [groups.size(), text]
		"exploration":
			text = "Exploration, %d camps: %s" % [groups.size(), text]
	_info.text = "%s: %s" % [place.name, text]
	_fight.visible = true
	_bring.visible = place.id != "training" and profile.minion_count() > 0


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
