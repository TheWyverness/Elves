extends CanvasLayer
## Full-screen 2D map, larger than the screen: drag to move it and use the wheel
## to zoom. Pick a place to see what waits there, then start the battle or close.
## Esc closes that window, then returns to the fortress.

signal chosen(id: String)
signal friends_requested
signal closed

const Locations := preload("res://scripts/world/locations.gd")
const Profile := preload("res://scripts/profile.gd")
const MapArt := preload("res://scripts/world/world_map_art.gd")
var profile: Profile  # set before adding to the scene

const MAX_ZOOM := 1.6
const START_ZOOM := 0.8
const ZOOM_STEP := 1.15
## Below this zoom only the capitals and the fortress keep their names.
const NAMES_ZOOM := 0.55
## The mouse may move this far, in screen units, and still count as a click.
const CLICK_SLOP := 8.0

var _map: Control
var _view: Control  # the screen-sized window on to the map
var _overlay: Control  # frame, title and compass, which stay put
var _names := {}  # place id -> its name button
var _zoom := START_ZOOM
var _pressing := false
var _dragged := 0.0
var _last_mouse := Vector2.ZERO
var _popup: Control  # the window for the picked place
var _title: Label
var _description: Label
var _enemies: Label
var _bring: CheckButton
var _start: Button
var _selected := ""


func _ready() -> void:
	var beyond := ColorRect.new()  # open sea, where the screen is wider than the map
	beyond.color = Color(0.07, 0.17, 0.25)
	beyond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(beyond)
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.clip_contents = true
	_view.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_view.gui_input.connect(_on_view_input)
	add_child(_view)
	_map = MapArt.new()
	_map.mouse_filter = Control.MOUSE_FILTER_PASS  # drags and wheel go on to the view
	_view.add_child(_map)
	for place in Locations.ALL:
		var button := Button.new()
		button.text = place.name
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		_style_name(button, place.get("locked", false))
		button.pressed.connect(_click.bind(place))
		_map.add_child(button)
		button.reset_size()
		var drop := 22.0
		if place.kind == "fortress":
			drop = 44.0
		elif place.kind == "capital":
			drop = 32.0
		button.position = place.at + Vector2(-button.size.x * 0.5, drop)
		button.pivot_offset = Vector2(button.size.x * 0.5, 0)
		_names[place.id] = button

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_view.resized.connect(_on_resized)

	var bar := HBoxContainer.new()
	bar.position = Vector2(20, 16)
	bar.add_theme_constant_override("separation", 14)
	add_child(bar)
	_button(bar, "Back (Esc)", func() -> void: closed.emit())
	_button(bar, "Friends & map upgrades", func() -> void: friends_requested.emit())
	_button(bar, "Demon Fortress", _go_home)
	_button(bar, " + ", func() -> void: _zoom_at(_view.size * 0.5, ZOOM_STEP))
	_button(bar, " − ", func() -> void: _zoom_at(_view.size * 0.5, 1.0 / ZOOM_STEP))
	var hint := Label.new()
	hint.text = "Drag to explore, scroll to zoom."
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 6)
	bar.add_child(hint)
	_build_popup()
	_go_home.call_deferred()


## Zooms out no further than where the whole map is on screen.
func _min_zoom() -> float:
	return minf(_view.size.x / Locations.WORLD.x, _view.size.y / Locations.WORLD.y)


func _go_home() -> void:
	_zoom = clampf(START_ZOOM, _min_zoom(), MAX_ZOOM)
	_place_map(_view.size * 0.5 - (Locations.find("fortress").at as Vector2) * _zoom)


func _on_resized() -> void:
	_zoom = clampf(_zoom, _min_zoom(), MAX_ZOOM)
	_place_map(_map.position)
	_overlay.queue_redraw()


## Zooms while keeping the spot under "at" where it is.
func _zoom_at(at: Vector2, factor: float) -> void:
	var spot := (at - _map.position) / _zoom
	_zoom = clampf(_zoom * factor, _min_zoom(), MAX_ZOOM)
	_place_map(at - spot * _zoom)


## Moves the map, never so far that its edge comes into view. A side of the map
## that is shorter than the screen sits in the middle of it.
func _place_map(to: Vector2) -> void:
	var lowest := _view.size - Locations.WORLD * _zoom
	_map.scale = Vector2.ONE * _zoom
	for axis in 2:
		to[axis] = lowest[axis] * 0.5 if lowest[axis] > 0.0 else clampf(to[axis], lowest[axis], 0.0)
	_map.position = to
	# Names stay readable however far the map is zoomed.
	var name_scale := clampf(_zoom, 0.8, 1.15) / _zoom
	for place in Locations.ALL:
		var button: Button = _names[place.id]
		button.scale = Vector2.ONE * name_scale
		button.visible = _zoom >= NAMES_ZOOM or place.kind in ["capital", "fortress"]


func _on_view_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_pressing = true
			_dragged = 0.0
			_last_mouse = button.global_position
		else:
			_pressing = false
			# A click on a marker itself, not only on its name.
			if _view.get_global_rect().has_point(button.global_position):
				var spot := _map.get_global_transform().affine_inverse() * button.global_position
				for place in Locations.ALL:
					if spot.distance_to(place.at) <= (40.0 if place.kind == "fortress" else 22.0):
						_click(place)
						break
	elif button and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var at := _view.get_global_transform().affine_inverse() * button.global_position
		_zoom_at(at, ZOOM_STEP if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
	elif motion and _pressing:
		if not motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_pressing = false
			return
		# Measured on screen: motion passed up from a name arrives in its scale.
		var moved := motion.global_position - _last_mouse
		_last_mouse = motion.global_position
		_dragged += moved.length()
		_place_map(_map.position + moved)
	elif event is InputEventPanGesture:
		_place_map(_map.position - (event as InputEventPanGesture).delta * 20.0)
	elif event is InputEventMagnifyGesture:
		_zoom_at(_view.size * 0.5, (event as InputEventMagnifyGesture).factor)



## Picks a place, unless the press was really a drag of the map.
func _click(place: Dictionary) -> void:
	if _dragged <= CLICK_SLOP and not _popup.visible:
		_select(place)


func _draw_overlay() -> void:
	var view := _overlay.size
	_overlay.draw_rect(Rect2(Vector2.ONE * 6, view - Vector2.ONE * 12), MapArt.INK, false, 4.0)
	_overlay.draw_rect(Rect2(Vector2.ONE * 11, view - Vector2.ONE * 22), Color(MapArt.PARCHMENT, 0.7), false, 1.5)
	var font := _overlay.get_theme_default_font()
	# Title, top right.
	var box := Rect2(view.x - 268, 18, 240, 38)
	_overlay.draw_rect(box, MapArt.PARCHMENT)
	_overlay.draw_rect(box, MapArt.INK, false, 2.5)
	_overlay.draw_rect(box.grow(-4), Color(MapArt.INK, 0.6), false, 1.0)
	_overlay.draw_string(font, box.position + Vector2(0, 26), "THE ELVEN REACHES",
			HORIZONTAL_ALIGNMENT_CENTER, 240, 18, MapArt.INK)
	# Compass, bottom right.
	var at := view - Vector2(70, 66)
	var r := 34.0
	_overlay.draw_arc(at, r * 0.62, 0, TAU, 48, Color(MapArt.PARCHMENT, 0.8), 1.5, true)
	for i: int in [1, 3, 5, 7, 0, 2, 4, 6]:  # the long points lie on top
		var direction := Vector2.from_angle(i * PI / 4.0 - PI / 2.0)
		var reach := r if i % 2 == 0 else r * 0.55
		var side := direction.orthogonal() * r * 0.16
		_overlay.draw_colored_polygon(PackedVector2Array([at, at + side, at + direction * reach]), MapArt.PARCHMENT)
		_overlay.draw_colored_polygon(PackedVector2Array([at, at + direction * reach, at - side]), Color(0.45, 0.2, 0.12))
	var north := at + Vector2(-5, -r - 4)
	_overlay.draw_string_outline(font, north, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 6, MapArt.INK)
	_overlay.draw_string(font, north, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MapArt.PARCHMENT)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _popup.visible:
			_popup.visible = false
		else:
			closed.emit()


## A place's name, as a small scroll on the map.
func _style_name(button: Button, locked: bool) -> void:
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1.0, 0.95, 0.76) if state in ["hover", "pressed"] else Color(0.93, 0.85, 0.64)
		if locked:
			box.bg_color = box.bg_color.darkened(0.2)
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
	_start = _button(buttons, "Start battle", _confirm)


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
	var home: bool = place.get("home", false)
	var locked: bool = place.get("locked", false)
	if locked:
		_enemies.text = "%s\nThis land cannot be entered yet." % Locations.REALMS[place.realm]
	else:
		_enemies.text = "Your faction's stronghold." if home else _enemy_text(place)
	var count := profile.minion_count()
	_bring.text = "Bring minion covens (%d)" % count
	_bring.disabled = count == 0
	_bring.visible = not (home or locked or place.id == "training")  # minions do not train
	_start.visible = not locked
	_start.text = "Enter fortress" if home else "Start battle"
	_popup.visible = true
	if _start.visible:
		_start.grab_focus()


func _confirm() -> void:
	var place := Locations.find(_selected)
	if place.get("home", false):
		closed.emit()
	elif not place.get("locked", false):
		chosen.emit(_selected)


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
