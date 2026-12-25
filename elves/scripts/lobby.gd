extends Node
## The fortress between battles: click a building to open it.

signal chosen(training: bool)

const Caster := preload("res://scripts/caster.gd")
const Module := preload("res://scripts/fortress/module.gd")
const FortressView := preload("res://scripts/fortress/fortress_view.gd")
const Profile := preload("res://scripts/profile.gd")
const Sound := preload("res://scripts/sound.gd")

const MODULES: Array[Module] = [
	preload("res://modules/blacksmith.tres"),
	preload("res://modules/scholar.tres"),
	preload("res://modules/vaultkeeper.tres"),
	preload("res://modules/world_map.tres"),
]

var profile: Profile  # owned by main.gd

var _view: FortressView
var _signs := {}  # Module -> Button
var _gold: Label
var _panel: PanelContainer
var _content: VBoxContainer
var _open: Module


func _ready() -> void:
	_view = FortressView.new()
	add_child(_view)
	_view.picked.connect(_open_id)
	var ui := CanvasLayer.new()
	add_child(ui)

	_gold = Label.new()
	_gold.position = Vector2(20, 14)
	_gold.add_theme_font_size_override("font_size", 24)
	_gold.add_theme_color_override("font_color", Color(1, 0.84, 0.4))
	ui.add_child(_gold)

	for module in MODULES:
		_view.build(module, profile.level(module))
		var button := Button.new()
		button.pressed.connect(_show_module.bind(module))
		ui.add_child(button)
		_signs[module] = button

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -360
	_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.07, 0.12, 0.96)
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	ui.add_child(_panel)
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


func _refresh_signs() -> void:
	_gold.text = "Gold: %d" % profile.gold
	for module: Module in _signs:
		_signs[module].text = "%s  (level %d)" % [module.display_name, profile.level(module)]
		_signs[module].reset_size()


func _show_module(module: Module) -> void:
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
		"blacksmith": _blacksmith_page()
		"scholar": _scholar_page()
		"vaultkeeper": _vault_page()
		"world_map": _map_page()
	_content.add_child(HSeparator.new())

	var level := profile.level(module)
	_label("Level %d of %d" % [level, module.max_level()])
	var cost := profile.upgrade_cost(module)
	if cost == 0:
		_label("Fully upgraded.")
	else:
		var upgrade := _button("Upgrade for %d gold" % cost, _upgrade.bind(module))
		upgrade.disabled = profile.gold < cost
		if upgrade.disabled:
			_label("Win duels to earn %d more gold." % (cost - profile.gold), 13)
		_label("Upgrades change the building. New services are still to come.", 13)
	_button("Close", _close)


func _upgrade(module: Module) -> void:
	if not profile.upgrade(module):
		return
	Sound.play("mend")
	_view.build(module, profile.level(module))
	_refresh_signs()
	_show_module.call_deferred(module)


func _blacksmith_page() -> void:
	_label("Blade: 11 damage, every 0.55 s")
	_label("Bow: 9 damage, every 0.7 s")
	_label("Forging is not available yet.", 13)


func _scholar_page() -> void:
	var pickers: Array[OptionButton] = []
	for slot in 3:
		var row := HBoxContainer.new()
		_content.add_child(row)
		var key := Label.new()
		key.text = "QER"[slot]
		key.custom_minimum_size.x = 30
		row.add_child(key)
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for ability in Caster.ALL:
			picker.add_item(ability.display_name)
		picker.select(profile.loadout[slot])
		picker.item_selected.connect(_pick.bind(slot, pickers))
		row.add_child(picker)
		pickers.append(picker)


## An ability can only be in one slot, so picking a used one swaps the two.
func _pick(index: int, slot: int, pickers: Array[OptionButton]) -> void:
	var other := profile.loadout.find(index)
	if other >= 0 and other != slot:
		profile.loadout[other] = profile.loadout[slot]
		pickers[other].select(profile.loadout[other])
	profile.loadout[slot] = index
	profile.save()


func _vault_page() -> void:
	_label("Gold held: %d" % profile.gold)
	_label("Your stash is empty.")


func _map_page() -> void:
	_button("Duelling ground: fight a duel", func() -> void: chosen.emit(false))
	_label("Win to earn %d gold." % Profile.DUEL_REWARD, 13)
	_button("Training yard: practise", func() -> void: chosen.emit(true))
	_button("Dungeons: not yet discovered", Callable()).disabled = true
	_label("WASD move, mouse aim, left click attack, right click dash, Space jump or hover, "
			+ "Shift block, F swap, M mute, Esc pause", 13)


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
