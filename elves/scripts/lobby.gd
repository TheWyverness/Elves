extends Node
## The fortress between battles: click a building to open it.

signal chosen(place_id: String)
signal host_requested(mode: String)
signal join_requested(share_code: String)
signal cancel_requested

const ScholarScreen := preload("res://scripts/fortress/scholar_screen.gd")
const BlacksmithScreen := preload("res://scripts/fortress/blacksmith_screen.gd")
const VaultScreen := preload("res://scripts/fortress/vault_screen.gd")
const MonsterForgeScreen := preload("res://scripts/fortress/monster_forge_screen.gd")
const WorldMapScreen := preload("res://scripts/world/world_map_screen.gd")
const Module := preload("res://scripts/fortress/module.gd")
const FortressView := preload("res://scripts/fortress/fortress_view.gd")
const Profile := preload("res://scripts/profile.gd")
const Sound := preload("res://scripts/sound.gd")

const MODULES: Array[Module] = [
	preload("res://modules/blacksmith.tres"),
	preload("res://modules/scholar.tres"),
	preload("res://modules/vaultkeeper.tres"),
	preload("res://modules/monster_forge.tres"),
	preload("res://modules/world_map.tres"),
]

var profile: Profile  # owned by main.gd
# What main.gd knows about the connection, shown on the world map.
var online_status := ""
var online_code := ""
var online_busy := false

var _view: FortressView
var _signs := {}  # Module -> Button
var _crystals: Label
var _panel: PanelContainer
var _content: VBoxContainer
var _open: Module
var _ui: CanvasLayer
var _scholar: ScholarScreen  # null unless open
var _vault: VaultScreen  # null unless open
var _blacksmith: BlacksmithScreen  # null unless open
var _monster_forge: MonsterForgeScreen  # null unless open
var _typed_code := ""
var _map_screen: WorldMapScreen  # null unless open


func _ready() -> void:
	_view = FortressView.new()
	add_child(_view)
	_view.picked.connect(_open_id)
	_ui = CanvasLayer.new()
	add_child(_ui)

	_crystals = Label.new()
	_crystals.position = Vector2(20, 14)
	_crystals.add_theme_font_size_override("font_size", 24)
	_crystals.add_theme_color_override("font_color", Color(1, 0.84, 0.4))
	_ui.add_child(_crystals)

	for module in MODULES:
		_view.build(module, profile.level(module))
		var button := Button.new()
		button.pressed.connect(_show_module.bind(module))
		_ui.add_child(button)
		_signs[module] = button

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -360
	_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.07, 0.12, 0.96)
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	_ui.add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)
	_refresh_signs()


func _process(_delta: float) -> void:
	# Every frame, so the signs stay put when the window is resized.
	for module: Module in _signs:
		var button: Button = _signs[module]
		button.position = _view.label_position(module.id) - button.size / 2


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _panel.visible:
		_close()


func _open_id(id: String) -> void:
	for module in MODULES:
		if module.id == id:
			_show_module(module)


func _close() -> void:
	_panel.visible = false
	_open = null


func set_online(status: String, share_code := "", busy := false) -> void:
	online_status = status
	online_code = share_code
	online_busy = busy
	if _open and _open.id == "world_map":
		_show_module(_open)


func _refresh_signs() -> void:
	_crystals.text = "Crystals: %d" % profile.crystals
	for module: Module in _signs:
		_signs[module].text = "%s  (level %d)" % [module.display_name, profile.level(module)]
		_signs[module].reset_size()


func _show_module(module: Module) -> void:
	if module.id == "scholar":
		_open_scholar(module)
		return
	if module.id == "vaultkeeper":
		_open_vault(module)
		return
	if module.id == "blacksmith":
		_open_blacksmith(module)
		return
	if module.id == "monster_forge":
		_open_monster_forge(module)
		return
	# _open is already the world map only while its side panel is showing.
	if module.id == "world_map" and _open != module:
		_open_map(module)
		return
	_open = module
	_panel.visible = true
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	var title := _label(module.display_name, 30)
	title.add_theme_color_override("font_color", module.colour)
	_label(module.description)
	_content.add_child(HSeparator.new())
	match module.id:
		"world_map": _map_page()
	_content.add_child(HSeparator.new())

	var level := profile.level(module)
	_label("Level %d of %d" % [level, module.max_level()])
	var cost := profile.upgrade_cost(module)
	if cost == 0:
		_label("Fully upgraded.")
	else:
		var upgrade := _button("Upgrade for %d Crystals" % cost, _upgrade.bind(module))
		upgrade.disabled = profile.crystals < cost
		if upgrade.disabled:
			_label("Win duels to earn %d more Crystals." % (cost - profile.crystals), 13)
		_label("Upgrades change the building. New services are still to come.", 13)
	_button("Close", _close)


func _upgrade(module: Module) -> void:
	if not profile.upgrade(module):
		return
	Sound.play("mend")
	_view.build(module, profile.level(module))
	_refresh_signs()
	if module.id not in ["blacksmith", "scholar", "vaultkeeper", "monster_forge"]:
		_show_module.call_deferred(module)


func _open_scholar(module: Module) -> void:
	if _scholar:
		return
	_close()
	_ui.visible = false
	_scholar = ScholarScreen.new()
	_scholar.profile = profile
	_scholar.module = module
	_scholar.closed.connect(_close_scholar)
	_scholar.upgrade_requested.connect(func() -> void:
		_upgrade(module)
		_scholar.refresh())
	add_child(_scholar)


func _close_scholar() -> void:
	_scholar.queue_free()
	_scholar = null
	_ui.visible = true


func _open_vault(module: Module) -> void:
	if _vault:
		return
	_close()
	_ui.visible = false
	_vault = VaultScreen.new()
	_vault.profile = profile
	_vault.module = module
	_vault.closed.connect(_close_vault)
	_vault.upgrade_requested.connect(func() -> void:
		_upgrade(module)
		_vault.refresh())
	add_child(_vault)


func _close_vault() -> void:
	_vault.queue_free()
	_vault = null
	_ui.visible = true


func _open_blacksmith(module: Module) -> void:
	if _blacksmith:
		return
	_close()
	_ui.visible = false
	_blacksmith = BlacksmithScreen.new()
	_blacksmith.profile = profile
	_blacksmith.module = module
	_blacksmith.closed.connect(_close_blacksmith)
	_blacksmith.upgrade_requested.connect(func() -> void:
		_upgrade(module)
		_blacksmith.refresh())
	add_child(_blacksmith)


func _close_blacksmith() -> void:
	_blacksmith.queue_free()
	_blacksmith = null
	_ui.visible = true


func _open_monster_forge(module: Module) -> void:
	if _monster_forge:
		return
	_close()
	_ui.visible = false
	_monster_forge = MonsterForgeScreen.new()
	_monster_forge.profile = profile
	_monster_forge.module = module
	_monster_forge.closed.connect(_close_monster_forge)
	_monster_forge.upgrade_requested.connect(func() -> void:
		_upgrade(module)
		_monster_forge.refresh())
	add_child(_monster_forge)


func _close_monster_forge() -> void:
	_monster_forge.queue_free()
	_monster_forge = null
	_ui.visible = true


func _open_map(module: Module) -> void:
	if _map_screen:
		return
	_close()
	_ui.visible = false
	_map_screen = WorldMapScreen.new()
	_map_screen.profile = profile
	_map_screen.chosen.connect(func(id: String) -> void: chosen.emit(id))
	_map_screen.closed.connect(_close_map)
	_map_screen.friends_requested.connect(func() -> void:
		_close_map()
		_open = module
		_show_module(module))
	add_child(_map_screen)


func _close_map() -> void:
	_map_screen.queue_free()
	_map_screen = null
	_ui.visible = true


func _map_page() -> void:
	_online_section()


func _online_section() -> void:
	_content.add_child(HSeparator.new())
	_label("Play with a friend", 22)
	if online_status != "":
		_label(online_status)
	if online_busy:
		if online_code != "":
			_label(online_code, 44)
			_button("Copy code", func() -> void: DisplayServer.clipboard_set(online_code))
		_button("Cancel", func() -> void: cancel_requested.emit())
		return

	_button("Host co-op: the two of you against two", _host.bind("coop"))
	_button("Host versus: duel each other", _host.bind("versus"))
	var entry := LineEdit.new()
	entry.placeholder_text = "Friend's share code"
	entry.max_length = 5
	entry.text = _typed_code
	entry.text_changed.connect(func(text: String) -> void: _typed_code = text)
	entry.text_submitted.connect(func(_text: String) -> void: _join())
	_content.add_child(entry)
	_button("Join with code", _join)

	_label("Share-code server (both players need the same one)", 13)
	var server := LineEdit.new()
	server.text = profile.server
	server.text_changed.connect(func(text: String) -> void: profile.server = text.strip_edges())
	_content.add_child(server)


func _host(mode: String) -> void:
	profile.save()
	host_requested.emit(mode)


func _join() -> void:
	if _typed_code.strip_edges() == "":
		return
	profile.save()
	join_requested.emit(_typed_code)


func _label(text: String, font_size := 16) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	_content.add_child(label)
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	if action.is_valid():
		button.pressed.connect(action)
	_content.add_child(button)
	return button
