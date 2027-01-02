extends CanvasLayer
## Full-screen 2D map in two levels. The world map shows only the realms, their
## borders and names. Clicking a realm opens its regional map, with its places:
## drag to move it, use the wheel to zoom, and pick a place to fight there.
## Esc closes that window, then the region, then returns to the fortress.

signal chosen(id: String)
signal friends_requested
signal closed

const Locations := preload("res://scripts/world/locations.gd")
const Profile := preload("res://scripts/profile.gd")
const MapArt := preload("res://scripts/world/world_map_art.gd")
var profile: Profile  # set before adding to the scene

const MAX_ZOOM := 1.6
const ZOOM_STEP := 1.15
## The mouse may move this far, in screen units, and still count as a click.
const CLICK_SLOP := 8.0
## Frame limit while the map is open; nothing on it moves by itself.
const MAP_FPS := 30
## Room left round a region's outermost places, in map units.
const MARGIN := 240.0
## Borders inside the mainland: each realm is what of the coast lies in its shape.
const SHAPES := {
	"demon": [900, 760, 1300, 780, 1800, 640, 2330, 780, 2520, 1200, 2330, 1600, 1800, 1760, 1300, 1600, 900, 1800],
	"coalition": [700, 0, 3700, 0, 3700, 520, 2750, 660, 2330, 780, 1800, 640, 1300, 780, 900, 760, 700, 760],
	"aldermere": [3700, 520, 3700, 2400, 3000, 2400, 2700, 1900, 2330, 1600, 2520, 1200, 2330, 780, 2750, 660],
	"wildlands": [700, 1800, 900, 1800, 1300, 1600, 1800, 1760, 2330, 1600, 2700, 1900, 3000, 2400, 700, 2400],
}
const TINTS := {"demon": Color(0.5, 0.24, 0.2), "coalition": Color(0.78, 0.83, 0.88),
		"aldermere": Color(0.45, 0.57, 0.27), "wildlands": Color(0.82, 0.68, 0.42), "isles": Color(0.25, 0.62, 0.42)}

static var _painted := {}  # realm id -> its painted texture, kept between visits

var _world: Control  # the country map
var _lands := {}  # realm id -> Array of polygons in map units
var _hovered := ""
var _region := ""  # the open region, or "" on the world map
var _area := Rect2()  # the part of the map the region shows
var _painting := {}
var _picture: TextureRect
var _loading: Label
var _region_buttons: Array[Control] = []
var _hint: Label
var _old_fps := 0
var _map: Control
var _view: Control  # the screen-sized window on to the map
var _overlay: Control  # frame, title and compass, which stay put
var _names := {}  # place id -> its name button
var _zoom := 1.0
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
	_build_lands()
	_world = Control.new()
	_world.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world.draw.connect(_draw_world)
	_world.gui_input.connect(_on_world_input)
	add_child(_world)
	_view.visible = false
	_map = Control.new()  # holds the picture and the place names, in map units
	_map.mouse_filter = Control.MOUSE_FILTER_PASS  # drags and wheel go on to the view
	_view.add_child(_map)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.add_child(_picture)
	_loading = Label.new()
	_loading.text = "Drawing the map..."
	_loading.add_theme_font_size_override("font_size", 24)
	_loading.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_view.add_child(_loading)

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
	_region_buttons = [
		_button(bar, "World map", _show_world),
		_button(bar, " + ", func() -> void: _zoom_at(_view.size * 0.5, ZOOM_STEP)),
		_button(bar, " − ", func() -> void: _zoom_at(_view.size * 0.5, 1.0 / ZOOM_STEP))]
	var hint := Label.new()
	_hint = hint
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 6)
	bar.add_child(hint)
	_build_popup()
	# Stop drawing the courtyard hidden behind the map, and ease off the frame rate.
	get_viewport().disable_3d = true
	_old_fps = Engine.max_fps
	Engine.max_fps = MAP_FPS
	_show_world()


func _exit_tree() -> void:
	get_viewport().disable_3d = false
	Engine.max_fps = _old_fps


func _build_lands() -> void:
	var coast := PackedVector2Array(MapArt.COAST)
	for id: String in SHAPES:
		var shape := PackedVector2Array()
		for i in range(0, SHAPES[id].size(), 2):
			shape.append(Vector2(SHAPES[id][i], SHAPES[id][i + 1]))
		_lands[id] = Geometry2D.intersect_polygons(coast, shape)
	_lands["isles"] = []
	for isle in MapArt.ISLES:
		var ring := PackedVector2Array()
		for i in 24:
			ring.append(Vector2(isle.x, isle.y) + Vector2.from_angle(TAU * i / 24.0) * Vector2(isle.z, isle.w))
		_lands["isles"].append(ring)


## Map units to screen: the whole world, fitted and centred.
func _world_transform() -> Transform2D:
	var fit := minf(_world.size.x / Locations.WORLD.x, _world.size.y / Locations.WORLD.y)
	return Transform2D(0.0, Vector2.ONE * fit, 0.0, (_world.size - Locations.WORLD * fit) * 0.5)


func _draw_world() -> void:
	var to_screen := _world_transform()
	for id: String in _lands:
		for land: PackedVector2Array in _lands[id]:
			var points := to_screen * land
			_world.draw_colored_polygon(points, TINTS[id].lightened(0.25) if id == _hovered else TINTS[id])
			points.append(points[0])
			_world.draw_polyline(points, MapArt.INK, 2.0, true)
	var font := _world.get_theme_default_font()
	for region: Array in MapArt.REGIONS:
		var at: Vector2 = to_screen * (region[2] as Vector2) - Vector2(150, 0)
		_world.draw_string_outline(font, at, region[1], HORIZONTAL_ALIGNMENT_CENTER, 300, 20, 8, MapArt.INK)
		_world.draw_string(font, at, region[1], HORIZONTAL_ALIGNMENT_CENTER, 300, 20, MapArt.PARCHMENT)


func _realm_at(screen: Vector2) -> String:
	var spot := _world_transform().affine_inverse() * screen
	for id: String in _lands:
		for land: PackedVector2Array in _lands[id]:
			if Geometry2D.is_point_in_polygon(spot, land):
				return id
	return ""


func _on_world_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over := _realm_at(event.position)
		if over != _hovered:
			_hovered = over
			_world.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if over else Control.CURSOR_ARROW
			_world.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _realm_at(event.position)
		if id:
			_open_region(id)


func _places() -> Array:
	return Locations.ALL.filter(func(p: Dictionary) -> bool: return p.get("realm", "demon") == _region)


func _show_world() -> void:
	_region = ""
	_hovered = ""
	_view.visible = false
	_world.visible = true
	_world.queue_redraw()
	for button in _region_buttons:
		button.visible = false
	_hint.text = "Choose a realm."
	_overlay.queue_redraw()


func _area_of(id: String) -> Rect2:
	var bounds := Rect2()
	for place in Locations.ALL:
		if place.get("realm", "demon") == id:
			bounds = Rect2(place.at, Vector2.ZERO) if bounds == Rect2() else bounds.expand(place.at)
	return bounds.grow(MARGIN).intersection(Rect2(Vector2.ZERO, Locations.WORLD))


func _open_region(id: String) -> void:
	_region = id
	_area = _area_of(id)
	_world.visible = false
	_view.visible = true
	for button in _region_buttons:
		button.visible = true
	_hint.text = "Drag to explore, scroll to zoom."
	for name_button: Button in _names.values():
		name_button.queue_free()
	_names.clear()
	for place: Dictionary in _places():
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
	_picture.position = _area.position
	_picture.size = _area.size
	_picture.texture = _painted.get(id)
	_loading.visible = _picture.texture == null
	if _loading.visible and not _painting.has(id):
		_paint(id)
	_zoom = _min_zoom()
	_place_map(Vector2.ZERO)
	_overlay.queue_redraw()


## Paints a region off screen, once, and keeps the result.
func _paint(id: String) -> void:
	_painting[id] = true
	var area := _area_of(id)
	var canvas := SubViewport.new()
	canvas.size = Vector2i(area.size)
	canvas.disable_3d = true
	canvas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(canvas)
	var art := MapArt.new()
	art.area = area
	art.realm = id
	art.position = -area.position
	canvas.add_child(art)
	await get_tree().process_frame
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := canvas.get_texture().get_image()
	canvas.queue_free()
	_painting.erase(id)
	if image:
		_painted[id] = ImageTexture.create_from_image(image)
	if _region == id:
		_picture.texture = _painted.get(id)
		_loading.visible = false


## Zooms out no further than where the whole region is on screen.
func _min_zoom() -> float:
	return minf(minf(_view.size.x / _area.size.x, _view.size.y / _area.size.y), MAX_ZOOM) if _area.has_area() else 1.0


func _on_resized() -> void:
	_world.queue_redraw()
	_overlay.queue_redraw()
	if _region:
		_zoom = clampf(_zoom, _min_zoom(), MAX_ZOOM)
		_place_map(_map.position)


## Zooms while keeping the spot under "at" where it is.
func _zoom_at(at: Vector2, factor: float) -> void:
	var spot := (at - _map.position) / _zoom
	_zoom = clampf(_zoom * factor, _min_zoom(), MAX_ZOOM)
	_place_map(at - spot * _zoom)


## Moves the region, never so far that its edge comes into view. A side that is
## shorter than the screen sits in the middle of it.
func _place_map(to: Vector2) -> void:
	var lowest := _view.size - _area.end * _zoom
	var highest := -_area.position * _zoom
	_map.scale = Vector2.ONE * _zoom
	for axis in 2:
		if lowest[axis] > highest[axis]:
			to[axis] = (lowest[axis] + highest[axis]) * 0.5
		else:
			to[axis] = clampf(to[axis], lowest[axis], highest[axis])
	_map.position = to
	# Names stay readable however far the map is zoomed.
	var name_scale := clampf(_zoom, 0.8, 1.15) / _zoom
	for button: Button in _names.values():
		button.scale = Vector2.ONE * name_scale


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
				for place: Dictionary in _places():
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
	var box := Rect2(view.x - 308, 18, 280, 38)
	var title := "THE ELVEN REACHES"
	for region: Array in MapArt.REGIONS:
		if region[0] == _region:
			title = region[1]
	_overlay.draw_rect(box, MapArt.PARCHMENT)
	_overlay.draw_rect(box, MapArt.INK, false, 2.5)
	_overlay.draw_rect(box.grow(-4), Color(MapArt.INK, 0.6), false, 1.0)
	_overlay.draw_string(font, box.position + Vector2(0, 26), title,
			HORIZONTAL_ALIGNMENT_CENTER, 280, 18, MapArt.INK)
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
		elif _region:
			_show_world()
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
	var totals := {"hero": 0, "succubus": 0, "incubus": 0, "huntress": 0}
	for group: Dictionary in groups:
		totals.hero += 1 if group.get("hero", false) else 0
		for minion: String in ["succubus", "incubus", "huntress"]:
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
	for minion: String in ["succubus", "incubus", "huntress"]:
		if totals[minion] > 0:
			lines.append("  %s minions: %d" % [minion.capitalize(), totals[minion]])
	return "\n".join(lines)
