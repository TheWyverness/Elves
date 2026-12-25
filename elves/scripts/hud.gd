extends CanvasLayer
## Health and stamina bars, the weapon in hand and the dash cooldown, along the bottom of the screen.

const Player := preload("res://scripts/player.gd")

const BAR_SIZE := Vector2(340, 16)
const ICON_SIZE := 56.0

var player: Player

var _canvas: Control
var _flash := 0.0


func _ready() -> void:
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)
	player.out_of_stamina.connect(func() -> void: _flash = 0.4)


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_canvas.queue_redraw()


func _draw_hud() -> void:
	var screen := _canvas.size
	var left := (screen.x - BAR_SIZE.x) / 2.0

	_bar(Vector2(left, screen.y - 56), player.health / Player.MAX_HEALTH,
			Color(0.8, 0.2, 0.2), Color(0, 0, 0, 0.55))
	# The empty part of the stamina bar turns red on "no stamina".
	var back := Color(0.8, 0.1, 0.1, 0.85) if _flash > 0.0 else Color(0, 0, 0, 0.55)
	_bar(Vector2(left, screen.y - 34), player.stamina / Player.MAX_STAMINA,
			Color(0.95, 0.75, 0.2), back)

	# Weapon icon: F swaps.
	var weapon := Rect2(left + BAR_SIZE.x + 20, screen.y - 74, ICON_SIZE, ICON_SIZE)
	_icon(weapon, "Blade" if player.weapons.using_blade else "Bow", "F")

	# Dash icon: the dark sweep shrinks downwards as the cooldown runs out.
	var icon := Rect2(weapon.position + Vector2(ICON_SIZE + 10, 0), weapon.size)
	_icon(icon, "Dash", "RMB")
	var remaining := player.dash_cooldown_left / Player.DASH_COOLDOWN
	var shade := Rect2(icon.position + Vector2(0, ICON_SIZE * (1.0 - remaining)),
			Vector2(ICON_SIZE, ICON_SIZE * remaining))
	_canvas.draw_rect(shade, Color(0, 0, 0, 0.7))


func _icon(rect: Rect2, title: String, key: String) -> void:
	_canvas.draw_rect(rect, Color(0.2, 0.35, 0.6, 0.85))
	_canvas.draw_rect(rect, Color.WHITE, false, 2.0)
	_canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 29), title,
			HORIZONTAL_ALIGNMENT_CENTER, ICON_SIZE, 16)
	_canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 48), key,
			HORIZONTAL_ALIGNMENT_CENTER, ICON_SIZE, 12)


func _bar(at: Vector2, fraction: float, fill: Color, back: Color) -> void:
	_canvas.draw_rect(Rect2(at, BAR_SIZE), back)
	_canvas.draw_rect(Rect2(at, Vector2(BAR_SIZE.x * fraction, BAR_SIZE.y)), fill)
