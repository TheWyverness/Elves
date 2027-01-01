extends CanvasLayer
## Everything drawn over the game: crosshair, health, stamina, block charges, abilities,
## announcements and the Continue button.

const Player := preload("res://scripts/player.gd")
const Fighter := preload("res://scripts/fighter.gd")
const Combat := preload("res://scripts/combat.gd")

const FONT := preload("res://assets/fonts/Cinzel.ttf")
const Weapons := preload("res://scripts/weapons.gd")
## Ability emblems, the same as on the reticles (see assets/vfx/CREDITS.txt).
const EMBLEM := "res://assets/vfx/aim/emblem_%s.png"

const BAR_SIZE := Vector2(340, 16)
const ICON_SIZE := 56.0

# Blackened iron and old gold.
const IRON := Color(0.075, 0.062, 0.07, 0.92)
const IRON_LIGHT := Color(0.2, 0.17, 0.17, 0.92)
const GOLD := Color(0.76, 0.6, 0.3)
const GOLD_PALE := Color(0.98, 0.88, 0.62)
const PARCHMENT := Color(0.93, 0.87, 0.74)
const BLOOD := Color(0.68, 0.07, 0.1)
const FOE := Color(0.72, 0.13, 0.08)
const ALLY := Color(0.1, 0.55, 0.55)
const VIGOUR := Color(0.86, 0.6, 0.1)
const ARCANE := Color(0.25, 0.55, 0.9)
const HEALING := Color(0.14, 0.5, 0.24)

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
var _title: FontVariation  # headings
var _text: FontVariation   # everything smaller
var _time := 0.0
var _trail := {}    # fighter -> the health still draining from the bar
var _cooling := {}  # slot -> how much cooldown it had last frame
var _glints := {}   # slot -> time left of the flash as it comes ready
var _vignette: GradientTexture2D


func _ready() -> void:
	_title = _weight(800)
	_text = _weight(600)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE])
	_vignette = GradientTexture2D.new()
	_vignette.gradient = fade
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.05, 0.5)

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
	_banner.add_theme_font_override("font", _title)
	_banner.add_theme_color_override("font_color", GOLD_PALE)
	_banner.add_theme_constant_override("outline_size", 14)
	_banner.add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.02))
	_banner.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_banner.add_theme_constant_override("shadow_offset_y", 6)
	_banner.visible = false
	add_child(_banner)

	_notice = Label.new()  # smaller news, such as what a chest held
	_notice.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_notice.offset_top = -190
	_notice.offset_bottom = -158
	_notice.add_theme_font_override("font", _text)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", 22)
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


func hide_banner() -> void:
	_banner.visible = false
	_banner_left = 0.0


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
		_style_button(button)
		_buttons.add_child(button)


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_time += delta
	for fighter: Fighter in _trail.keys():
		if not is_instance_valid(fighter):
			_trail.erase(fighter)
			continue
		var now: float = fighter.health / fighter.stats.max_health
		_trail[fighter] = maxf(move_toward(_trail[fighter], now, delta * 0.35), now)
	for slot: String in _glints:
		_glints[slot] = maxf(_glints[slot] - delta, 0.0)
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
	_danger(screen)
	_crosshair(screen / 2.0)

	# Enemies across the top, team mates above your own bars.
	var enemies := fighters.filter(func(f: Fighter) -> bool: 
			return f.team != player.team and not f.is_minion and not f.dormant and not f.unaware)
	var minions := fighters.filter(func(f: Fighter) -> bool: 
			return f.is_minion and f.team != player.team and not f.down and not f.dormant)
	var own := fighters.filter(func(f: Fighter) -> bool:
			return f.is_minion and f.team == player.team)
	if not own.is_empty():
		var standing := own.filter(func(f: Fighter) -> bool: return not f.down)
		_plaque(Vector2(16, 16), ["Your minions  %d of %d" % [standing.size(), own.size()]], false)
	var news: Array = []
	if not minions.is_empty():
		news.append("Minions left  %d" % minions.size())
	if status:
		news.append_array(status.split("\n", false))
	if not news.is_empty():
		_plaque(Vector2(screen.x - 16, 16), news, true)
	var allies := fighters.filter(func(f: Fighter) -> bool:
		return f.team == player.team and f != player and not f.is_minion)
	for i in enemies.size():
		var title := "Opponent" if enemies.size() == 1 else "Opponent %d" % (i + 1)
		_named_bar(Vector2(left, 36 + i * 50), BAR_SIZE.x, enemies[i], title, FOE)
	for i in allies.size():
		_named_bar(Vector2(28, screen.y - 160 - i * 50), 220.0, allies[i], "Ally", ALLY)
	if player.down:
		_write(Vector2(left, screen.y - 112), "You are down", 26, Color(1.0, 0.45, 0.4),
				HORIZONTAL_ALIGNMENT_CENTER, BAR_SIZE.x, _title)

	_plate(Rect2(left - 14, screen.y - 66, BAR_SIZE.x + 28, 54), 12.0)
	_bar(Rect2(left, screen.y - 58, BAR_SIZE.x, 20),
			player.health / player.stats.max_health, BLOOD, _trail_of(player))
	_write(Vector2(left, screen.y - 43), "%d / %d" % [ceili(player.health),
			roundi(player.stats.max_health)], 12, PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER, BAR_SIZE.x)
	# The empty part of the stamina bar turns red on "no stamina".
	_bar(Rect2(left, screen.y - 31, BAR_SIZE.x, 12), player.stamina / player.stats.max_stamina,
			VIGOUR, 0.0, Color(0.75, 0.08, 0.06) if _flash > 0.0 else Color(0.03, 0.025, 0.03))
	# A gem at each end of the plate.
	_diamond(Vector2(left - 15, screen.y - 39), 11.0, BLOOD)
	_diamond(Vector2(left + BAR_SIZE.x + 15, screen.y - 39), 11.0, BLOOD)

	_charges(Vector2(left, screen.y - 84))

	# Abilities sit on the left, apart from F and dash.
	var step := ICON_SIZE + 12.0
	for slot in player.caster.slots.size():
		var ability := player.caster.slots[slot]
		var box := Rect2(left - 28 - (3 - slot) * step + 6, screen.y - 76, ICON_SIZE, ICON_SIZE)
		_ability_icon(box, ability.display_name, "QER"[slot], ability.colour,
				player.caster.cooldown_fraction(ability))
		_affinity(box, ability.affinity, ability.display_name.split(" ").size())

	var weapon := Rect2(left + BAR_SIZE.x + 28, screen.y - 76, ICON_SIZE, ICON_SIZE)
	var held: String = "blade" if player.weapons.using_blade else player.stats.ranged
	_slot(weapon, Color(0.4, 0.45, 0.55))
	_glyph(held, weapon.get_center())
	_key(weapon, "F")
	_affinity(weapon, Weapons.AFFINITIES[held], 0)
	var dash := Rect2(weapon.position + Vector2(step, 0), weapon.size)
	_slot(dash, ARCANE)
	_glyph("dash", dash.get_center())
	_cooldown(dash, "dash", player.dash_cooldown_left / player.stats.dash_cooldown)
	_key(dash, "RMB")
	var heal := Rect2(dash.position + Vector2(step, 0), dash.size)
	_healing(heal)
	if can_return:
		var home := Rect2(heal.position + Vector2(step, 0), heal.size)
		_slot(home, Color(0.3, 0.5, 0.85))
		_glyph("portal", home.get_center())
		_key(home, "B")
	if channel >= 0.0:
		var at := Vector2(left, screen.y / 2.0 + 90.0)
		_plate(Rect2(at - Vector2(12, 8), Vector2(BAR_SIZE.x + 24, 32)), 10.0)
		_bar(Rect2(at, BAR_SIZE), channel, ARCANE)
		_write(at + Vector2(0, 46), "Fortress Portal: stand still", 16, PARCHMENT,
				HORIZONTAL_ALIGNMENT_CENTER, BAR_SIZE.x)


## Healing Charges left out of the most this hero can carry. Grey when spent.
func _healing(rect: Rect2) -> void:
	var any := player.healing_charges > 0
	_slot(rect, HEALING if any else Color(0.25, 0.25, 0.25))
	_glyph("flask", rect.get_center() - Vector2(0, 3), Color.WHITE if any else Color(1, 1, 1, 0.3))
	_write(rect.position + Vector2(0, rect.size.y - 7),
			"%d / %d" % [player.healing_charges, player.max_healing_charges], 12,
			PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	_key(rect, "C")


## One small shield per block charge above the health bar; the next one fills as
## it returns.
func _charges(at: Vector2) -> void:
	var guard := player.guard
	var room := BAR_SIZE.x / guard.max_charges
	var width := minf(room - 4.0, 18.0)
	var first := at.x + (BAR_SIZE.x - (width + 4.0) * guard.max_charges + 4.0) / 2.0
	for i in guard.max_charges:
		var corner := Vector2(first + i * (width + 4.0), at.y)
		var shield := PackedVector2Array()
		for point: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55),
				Vector2(0.5, 1), Vector2(0, 0.55)]:
			shield.append(corner + point * Vector2(width, 15))
		_canvas.draw_colored_polygon(shield, IRON)
		var full := 1.0 if i < guard.charges else (guard.recharge if i == guard.charges else 0.0)
		if full > 0.05:
			_clipped(shield, Rect2(corner + Vector2(0, 15 * (1.0 - full)), Vector2(width, 15 * full)),
					Combat.BLUE if i < guard.charges else Color(Combat.BLUE, 0.45))
		_outline(shield, GOLD_PALE if i < guard.charges else GOLD.darkened(0.35), 1.5)


func _named_bar(at: Vector2, width: float, fighter: Fighter, title: String,
		colour: Color) -> void:
	_plate(Rect2(at - Vector2(12, 6), Vector2(width + 24, 28)), 10.0)
	_bar(Rect2(at, Vector2(width, BAR_SIZE.y)), fighter.health / fighter.stats.max_health,
			colour, _trail_of(fighter))
	_diamond(at + Vector2(-13, 8), 9.0, colour)
	_diamond(at + Vector2(width + 13, 8), 9.0, colour)
	_write(at + Vector2(0, -10), title, 15, PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER, width, _title)


func _ability_icon(rect: Rect2, title: String, key: String, colour: Color,
		remaining: float) -> void:
	_slot(rect, colour)
	var path := EMBLEM % title.to_snake_case()
	if not ResourceLoader.exists(path):
		path = EMBLEM % "ward"
	var inner := rect.grow(-8)
	_canvas.draw_texture_rect(load(path), Rect2(inner.position + Vector2(0, 2), inner.size),
			false, Color(0, 0, 0, 0.7))
	_canvas.draw_texture_rect(load(path), inner, false, colour.lightened(0.7))
	_cooldown(rect, key, remaining)
	_key(rect, key)
	var words := title.split(" ")
	for i in words.size():
		_write(rect.position + Vector2(-6, -7 - 12 * (words.size() - 1 - i)), words[i], 11,
				PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x + 12)


## The affinity, above a slot's name (which takes this many lines).
func _affinity(rect: Rect2, affinity: String, name_lines: int) -> void:
	_write(rect.position + Vector2(-6, -7 - 12 * name_lines), affinity.to_upper(), 9,
			GOLD_PALE, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x + 12)


## The dark sweep shrinks downwards as a cooldown runs out, and the slot flashes
## when it is ready again.
func _cooldown(rect: Rect2, slot: String, remaining: float) -> void:
	remaining = clampf(remaining, 0.0, 1.0)
	if remaining > 0.01:
		var shade := Rect2(rect.position + Vector2(0, rect.size.y * (1.0 - remaining)),
				Vector2(rect.size.x, rect.size.y * remaining))
		_clipped(_cut(rect.grow(-2), 10.0), shade, Color(0, 0, 0, 0.72))
		_canvas.draw_line(shade.position + Vector2(3, 0), shade.position + Vector2(shade.size.x - 3, 0),
				Color(GOLD_PALE, 0.7), 1.0)
	elif _cooling.get(slot, 0.0) > 0.01:
		_glints[slot] = 0.45
	_cooling[slot] = remaining
	var glint: float = _glints.get(slot, 0.0) / 0.45
	if glint > 0.0:
		_outline(_cut(rect.grow(2.0 + 6.0 * (1.0 - glint)), 13.0), Color(GOLD_PALE, glint), 2.5)


## An iron slot with a gold rim, lit from within by its colour.
func _slot(rect: Rect2, colour: Color) -> void:
	_canvas.draw_colored_polygon(_cut(rect.grow(4), 14.0), IRON)
	var face := _cut(rect, 12.0)
	var shades := PackedColorArray()
	for point in face:
		var down := (point.y - rect.position.y) / rect.size.y
		shades.append(colour.darkened(0.5 + 0.35 * down))
	_canvas.draw_polygon(face, shades)
	_outline(face, GOLD, 2.0)
	_outline(_cut(rect.grow(-3), 10.0), Color(0, 0, 0, 0.45), 1.0)


## The key that works a slot, on a tab over its lower edge.
func _key(rect: Rect2, key: String) -> void:
	var width := _text.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
	var tab := Rect2(rect.get_center().x - width / 2.0, rect.end.y - 2, width, 15)
	_canvas.draw_colored_polygon(_cut(tab, 4.0), IRON)
	_outline(_cut(tab, 4.0), GOLD, 1.0)
	_write(tab.position + Vector2(0, 11.5), key, 11, GOLD_PALE, HORIZONTAL_ALIGNMENT_CENTER, width)


## Simple drawn emblems for the slots that are not abilities.
func _glyph(kind: String, at: Vector2, tint := Color.WHITE) -> void:
	var steel := PARCHMENT * tint
	var gold := GOLD * tint
	var line := func(points: Array, colour: Color, width: float) -> void:
		var moved := PackedVector2Array()
		for point: Vector2 in points:
			moved.append(at + point)
		_canvas.draw_polyline(moved, colour, width, true)
	var shape := func(points: Array, colour: Color) -> void:
		var moved := PackedVector2Array()
		for point: Vector2 in points:
			moved.append(at + point)
		_canvas.draw_colored_polygon(moved, colour)
	match kind:
		"blade":
			shape.call([Vector2(17, -17), Vector2(13, -7), Vector2(-5, 11), Vector2(-11, 5),
					Vector2(7, -13)], steel)
			line.call([Vector2(-14, 0), Vector2(0, 14)], gold, 3.5)
			line.call([Vector2(-8, 8), Vector2(-16, 16)], gold, 4.0)
		"bow":
			line.call([Vector2(-12, -16), Vector2(2, -13), Vector2(11, -4), Vector2(13, 12)],
					gold, 3.5)
			line.call([Vector2(-12, -16), Vector2(13, 12)], steel, 1.0)
			line.call([Vector2(-15, 15), Vector2(10, -10)], steel, 2.0)
			shape.call([Vector2(16, -16), Vector2(12, -5), Vector2(5, -12)], steel)
		"prism":
			shape.call([Vector2(0, -17), Vector2(10, 0), Vector2(0, 17), Vector2(-10, 0)],
					Color(0.95, 0.25, 0.3) * tint)
			line.call([Vector2(0, -17), Vector2(0, 17)], steel, 1.0)
			_canvas.draw_arc(at, 15.0, -0.7, 0.7, 10, gold, 2.0, true)
			_canvas.draw_arc(at, 15.0, PI - 0.7, PI + 0.7, 10, gold, 2.0, true)
		"dash":
			for x: float in [-9.0, 1.0, 11.0]:
				line.call([Vector2(x - 5, -10), Vector2(x + 4, 0), Vector2(x - 5, 10)],
						Color(steel, 0.45 + (x + 9.0) / 36.0), 3.5)
		"flask":
			line.call([Vector2(-4, -15), Vector2(4, -15)], gold, 4.0)
			line.call([Vector2(0, -13), Vector2(0, -6)], steel, 6.0)
			_canvas.draw_circle(at + Vector2(0, 3), 11.0, steel)
			_canvas.draw_circle(at + Vector2(0, 3), 8.5, Color(0.75, 0.08, 0.14) * tint)
			_canvas.draw_circle(at + Vector2(-3, 0), 2.0, Color(1, 1, 1, 0.7) * tint)
		"portal":
			for i in 3:
				var turn := _time * 1.5 + i * TAU / 3.0
				_canvas.draw_arc(at, 14.0 - i * 4.0, turn, turn + 4.2, 20, steel, 2.5, true)


## A framed list in a top corner. at is its top left, or top right if asked.
func _plaque(at: Vector2, lines: Array, right: bool) -> void:
	var width := 0.0
	for line: String in lines:
		width = maxf(width, _text.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	var box := Rect2(at - Vector2(width + 28 if right else 0.0, 0),
			Vector2(width + 28, lines.size() * 22 + 14))
	_plate(box, 10.0)
	for i in lines.size():
		_write(box.position + Vector2(14, 23 + i * 22), lines[i], 15, PARCHMENT,
				HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, width)


func _plate(rect: Rect2, cut: float) -> void:
	var shape := _cut(rect, cut)
	var shades := PackedColorArray()
	for point in shape:
		shades.append(IRON_LIGHT.lerp(IRON, (point.y - rect.position.y) / rect.size.y))
	_canvas.draw_polygon(shape, shades)
	_outline(shape, GOLD.darkened(0.25), 1.5)


## A rounded-looking tube of colour. trail is what was lately lost, still draining.
func _bar(rect: Rect2, fraction: float, fill: Color, trail := 0.0,
		back := Color(0.03, 0.025, 0.03)) -> void:
	fraction = clampf(fraction, 0.0, 1.0)
	_canvas.draw_rect(rect.grow(2), IRON)
	_canvas.draw_rect(rect, back)
	if trail > fraction:
		_canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x * trail, rect.size.y)),
				Color(1.0, 0.82, 0.55, 0.75))
	if fraction > 0.003:
		var end := rect.position.x + rect.size.x * fraction
		var top := rect.position.y
		var middle := top + rect.size.y * 0.4
		for band: Array in [[top, middle, fill.lightened(0.08), fill.lightened(0.3)],
				[middle, rect.end.y, fill, fill.darkened(0.55)]]:
			_canvas.draw_polygon(PackedVector2Array([Vector2(rect.position.x, band[0]),
					Vector2(end, band[0]), Vector2(end, band[1]), Vector2(rect.position.x, band[1])]),
					PackedColorArray([band[2], band[2], band[3], band[3]]))
		_canvas.draw_line(Vector2(end, top), Vector2(end, rect.end.y), Color(1, 1, 1, 0.45), 1.5)
	for i in range(1, 10):  # notches at each tenth
		var x := rect.position.x + rect.size.x * i / 10.0
		_canvas.draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), Color(0, 0, 0, 0.3), 1.0)
	_canvas.draw_rect(rect.grow(1), GOLD.darkened(0.15), false, 1.5)


func _trail_of(fighter: Fighter) -> float:
	if not _trail.has(fighter):
		_trail[fighter] = fighter.health / fighter.stats.max_health
	return _trail[fighter]


## The edges of the screen throb red when health is low.
func _danger(screen: Vector2) -> void:
	var health: float = player.health / player.stats.max_health
	if player.down or health >= 0.3:
		return
	var strength: float = (0.3 - health) / 0.3 * 0.35 + 0.2 + sin(_time * 5.0) * 0.08
	_canvas.draw_texture_rect(_vignette, Rect2(Vector2.ZERO, screen), false,
			Color(0.6, 0.0, 0.02, strength))


func _crosshair(at: Vector2) -> void:
	_canvas.draw_circle(at, 3.0, Color(0, 0, 0, 0.6))
	_canvas.draw_circle(at, 1.8, Color.WHITE)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_canvas.draw_line(at + way * 6.0, at + way * 11.0, Color(0, 0, 0, 0.55), 3.0)
		_canvas.draw_line(at + way * 6.5, at + way * 10.5, GOLD_PALE, 1.2)


func _diamond(at: Vector2, size: float, gem: Color) -> void:
	for layer: Array in [[size, GOLD], [size - 2.0, IRON], [size - 4.0, gem]]:
		var reach: float = layer[0]
		_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -reach),
				at + Vector2(reach, 0), at + Vector2(0, reach), at + Vector2(-reach, 0)]), layer[1])
	_canvas.draw_circle(at + Vector2(-1, -1.5), 1.2, Color(1, 1, 1, 0.8))


## A rectangle with its corners cut off.
func _cut(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	cut = minf(cut, minf(rect.size.x, rect.size.y) * 0.45)
	return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y),
			Vector2(b.x, a.y + cut), Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y),
			Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut)])


func _outline(shape: PackedVector2Array, colour: Color, width: float) -> void:
	var closed := shape.duplicate()
	closed.append(shape[0])
	_canvas.draw_polyline(closed, colour, width, true)


## Fills the part of a shape that lies inside a rectangle.
func _clipped(shape: PackedVector2Array, area: Rect2, colour: Color) -> void:
	var box := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y),
			area.end, Vector2(area.position.x, area.end.y)])
	for part in Geometry2D.intersect_polygons(shape, box):
		if not Geometry2D.triangulate_polygon(part).is_empty():
			_canvas.draw_colored_polygon(part, colour)


func _write(at: Vector2, text: String, size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font: Font = null) -> void:
	if font == null:
		font = _text
	_canvas.draw_string_outline(font, at, text, align, width, size, 4, Color(0, 0, 0, 0.85))
	_canvas.draw_string(font, at, text, align, width, size, colour)


func _weight(weight: int) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = FONT
	var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
	font.variation_opentype = {tag: weight}
	return font


func _style_button(button: Button) -> void:
	for state: Array in [["normal", IRON, GOLD], ["hover", IRON_LIGHT, GOLD_PALE],
			["pressed", Color(0.3, 0.07, 0.07), GOLD_PALE], ["focus", Color.TRANSPARENT, GOLD_PALE]]:
		var box := StyleBoxFlat.new()
		box.bg_color = state[1]
		box.border_color = state[2]
		box.set_border_width_all(2)
		box.set_corner_radius_all(8)
		box.corner_detail = 1  # cut corners, like the rest
		button.add_theme_stylebox_override(state[0], box)
	button.add_theme_font_override("font", _text)
	button.add_theme_color_override("font_color", PARCHMENT)
