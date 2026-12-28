extends CanvasLayer
## Everything drawn over the game: crosshair, health, stamina, block charges, abilities,
## announcements and the Continue button.

const Player := preload("res://scripts/player.gd")
const Fighter := preload("res://scripts/fighter.gd")
const Combat := preload("res://scripts/combat.gd")

const BAR_SIZE := Vector2(340, 16)
const ICON_SIZE := 56.0

var player: Player
var fighters: Array[Fighter] = []  # everyone, the player included
var show_fight := true
var status := ""  # wave or camp progress, under the minion count
var can_return := false  # on an exploration run, so the Fortress Portal is to hand
var channel := -1.0      # how far its channelling has got, or -1 if it is not

var _canvas: Control
var _banner: Label
var _banner_left := 0.0
var _notice: Label
var _notice_left := 0.0
var _flash := 0.0
var _buttons: VBoxContainer


func _ready() -> void:
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)

	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner.offset_top = 90
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 72)
	_banner.add_theme_constant_override("outline_size", 14)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.visible = false
	add_child(_banner)

	_notice = Label.new()  # smaller news, such as what a chest held
	_notice.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_notice.offset_top = -150
	_notice.offset_bottom = -120
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", 24)
	_notice.add_theme_constant_override("outline_size", 8)
	_notice.add_theme_color_override("font_outline_color", Color.BLACK)
	_notice.visible = false
	add_child(_notice)

	player.out_of_stamina.connect(func() -> void: _flash = 0.4)


## A duration of 0 keeps the text up.
func announce(text: String, duration: float) -> void:
	_banner.text = text
	_banner.visible = true
	_banner_left = duration


func notice(text: String, colour: Color) -> void:
	_notice.text = text
	_notice.add_theme_color_override("font_color", colour)
	_notice.visible = true
	_notice_left = 3.0


## The item found, under the banner until the match is left.
func show_loot(text: String, colour: Color) -> void:
	var label := Label.new()
	label.text = text
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 190
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_color_override("font_color", colour)
	add_child(label)


## Replaces the buttons at the bottom with these [text, action] pairs.
func set_buttons(entries: Array) -> void:
	if _buttons:
		_buttons.queue_free()
	_buttons = VBoxContainer.new()
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_buttons.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_buttons.offset_left = -100
	_buttons.offset_right = 100
	_buttons.offset_top = -52
	_buttons.offset_bottom = -52
	add_child(_buttons)
	for entry: Array in entries:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(200, 48)
		button.pressed.connect(entry[1])
		_buttons.add_child(button)


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	if _banner_left > 0.0:
		_banner_left -= delta
		_banner.visible = _banner_left > 0.0
	_notice_left = maxf(_notice_left - delta, 0.0)
	_notice.visible = _notice_left > 0.0 and show_fight
	_canvas.queue_redraw()


func _draw_hud() -> void:
	if not show_fight:
		return
	var screen := _canvas.size
	var left := (screen.x - BAR_SIZE.x) / 2.0
	var dark := Color(0, 0, 0, 0.55)
	_canvas.draw_rect(Rect2(screen / 2.0 - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)

	# Enemies across the top, team mates above your own bars.
	var enemies := fighters.filter(func(f: Fighter) -> bool: 
			return f.team != player.team and not f.is_minion and not f.dormant and not f.unaware)
	var minions := fighters.filter(func(f: Fighter) -> bool: 
			return f.is_minion and f.team != player.team and not f.down and not f.dormant)
	var own := fighters.filter(func(f: Fighter) -> bool:
			return f.is_minion and f.team == player.team)
	if not own.is_empty():
		var standing := own.filter(func(f: Fighter) -> bool: return not f.down)
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(20, 40),
				"Your minions: %d of %d" % [standing.size(), own.size()],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	if not minions.is_empty():
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(screen.x - 220, 40),
				"Minions left: %d" % minions.size(), HORIZONTAL_ALIGNMENT_RIGHT, 200, 22)
	if status:
		_canvas.draw_multiline_string(ThemeDB.fallback_font, Vector2(screen.x - 320, 68), status,
				HORIZONTAL_ALIGNMENT_RIGHT, 300, 20)
	var allies := fighters.filter(func(f: Fighter) -> bool:
		return f.team == player.team and f != player and not f.is_minion)
	for i in enemies.size():
		var title := "Opponent" if enemies.size() == 1 else "Opponent %d" % (i + 1)
		_named_bar(Vector2(left, 24 + i * 46), enemies[i], title, Color(0.8, 0.2, 0.2))
	for i in allies.size():
		_named_bar(Vector2(20, screen.y - 140 - i * 46), allies[i], "Ally",
				Color(0.15, 0.65, 0.65))
	if player.down:
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(left, screen.y - 90),
				"You are down", HORIZONTAL_ALIGNMENT_CENTER, BAR_SIZE.x, 24)

	_bar(Vector2(left, screen.y - 56), player.health / player.stats.max_health,
			Color(0.8, 0.2, 0.2), dark)
	# The empty part of the stamina bar turns red on "no stamina".
	_bar(Vector2(left, screen.y - 34), player.stamina / player.stats.max_stamina,
			Color(0.95, 0.75, 0.2), Color(0.8, 0.1, 0.1, 0.85) if _flash > 0.0 else dark)

	_charges(Vector2(left, screen.y - 72))

	# Abilities sit on the left, apart from F and dash.
	for slot in player.caster.slots.size():
		var ability := player.caster.slots[slot]
		var box := Rect2(left - 20 - (3 - slot) * (ICON_SIZE + 10) + 10, screen.y - 74,
				ICON_SIZE, ICON_SIZE)
		_ability_icon(box, ability.display_name, "QER"[slot], ability.colour,
				player.caster.cooldown_fraction(ability))

	var weapon := Rect2(left + BAR_SIZE.x + 20, screen.y - 74, ICON_SIZE, ICON_SIZE)
	_icon(weapon, "Blade" if player.weapons.using_blade
			else player.stats.ranged.capitalize(), "F")
	var dash := Rect2(weapon.position + Vector2(ICON_SIZE + 10, 0), weapon.size)
	_icon(dash, "Dash", "RMB")
	_sweep(dash, player.dash_cooldown_left / player.stats.dash_cooldown)
	var heal := Rect2(dash.position + Vector2(ICON_SIZE + 10, 0), dash.size)
	_healing(heal)
	if can_return:
		_icon(Rect2(heal.position + Vector2(ICON_SIZE + 10, 0), heal.size), "Home", "B")
	if channel >= 0.0:
		var at := Vector2(left, screen.y / 2.0 + 90.0)
		_bar(at, channel, Color(0.35, 0.7, 1.0), dark)
		_canvas.draw_string(ThemeDB.fallback_font, at + Vector2(0, 36),
				"Fortress Portal: stand still", HORIZONTAL_ALIGNMENT_CENTER, BAR_SIZE.x, 16)


## Healing Charges left out of the most this hero can carry. Grey when spent.
func _healing(rect: Rect2) -> void:
	var any := player.healing_charges > 0
	_canvas.draw_rect(rect, Color(0.12, 0.45, 0.22, 0.85) if any else Color(0.2, 0.2, 0.2, 0.85))
	_canvas.draw_rect(rect, Color.WHITE, false, 2.0)
	for line: Array in [["Heal", 17, 14],
			["%d / %d" % [player.healing_charges, player.max_healing_charges], 35, 16],
			["C", 50, 12]]:
		_canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, line[1]), line[0],
				HORIZONTAL_ALIGNMENT_CENTER, ICON_SIZE, line[2])


## One pip per block charge above the health bar; the next one fills as it returns.
func _charges(at: Vector2) -> void:
	var guard := player.guard
	var width := (BAR_SIZE.x - 4.0 * (guard.max_charges - 1)) / guard.max_charges
	for i in guard.max_charges:
		var pip := Rect2(at + Vector2(i * (width + 4.0), 0), Vector2(width, 10))
		_canvas.draw_rect(pip, Color(0, 0, 0, 0.55))
		if i < guard.charges:
			_canvas.draw_rect(pip, Combat.BLUE)
		elif i == guard.charges:
			pip.size.x *= guard.recharge
			_canvas.draw_rect(pip, Color(Combat.BLUE, 0.45))


func _named_bar(at: Vector2, fighter: Fighter, title: String, colour: Color) -> void:
	_bar(at, fighter.health / fighter.stats.max_health, colour, Color(0, 0, 0, 0.55))
	_canvas.draw_string(ThemeDB.fallback_font, at + Vector2(0, 36), title,
			HORIZONTAL_ALIGNMENT_CENTER, BAR_SIZE.x, 16)


func _icon(rect: Rect2, title: String, key: String) -> void:
	_canvas.draw_rect(rect, Color(0.2, 0.35, 0.6, 0.85))
	_canvas.draw_rect(rect, Color.WHITE, false, 2.0)
	_canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 29), title,
			HORIZONTAL_ALIGNMENT_CENTER, ICON_SIZE, 16)
	_canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 48), key,
			HORIZONTAL_ALIGNMENT_CENTER, ICON_SIZE, 12)


func _ability_icon(rect: Rect2, title: String, key: String, colour: Color,
		remaining: float) -> void:
	_canvas.draw_rect(rect, colour.darkened(0.55))
	_canvas.draw_rect(rect, Color.WHITE, false, 2.0)
	var words := title.split(" ")
	for i in words.size():
		_canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 17 + 14 * i),
				words[i], HORIZONTAL_ALIGNMENT_CENTER, ICON_SIZE, 12)
	_canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 50), key,
			HORIZONTAL_ALIGNMENT_CENTER, ICON_SIZE, 14)
	_sweep(rect, remaining)


## The dark sweep shrinks downwards as a cooldown runs out.
func _sweep(rect: Rect2, remaining: float) -> void:
	var shade := Rect2(rect.position + Vector2(0, rect.size.y * (1.0 - remaining)),
			Vector2(rect.size.x, rect.size.y * remaining))
	_canvas.draw_rect(shade, Color(0, 0, 0, 0.7))


func _bar(at: Vector2, fraction: float, fill: Color, back: Color) -> void:
	_canvas.draw_rect(Rect2(at, BAR_SIZE), back)
	_canvas.draw_rect(Rect2(at, Vector2(BAR_SIZE.x * fraction, BAR_SIZE.y)), fill)
