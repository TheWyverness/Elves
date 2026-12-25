extends CanvasLayer
## Health and stamina bars, and the dash cooldown, along the bottom of the screen.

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

	# Dash icon: the dark sweep shrinks downwards as the cooldown runs out.
	var icon := Rect2(left + BAR_SIZE.x + 20, screen.y - 74, ICON_SIZE, ICON_SIZE)
	_canvas.draw_rect(icon, Color(0.2, 0.35, 0.6, 0.85))
	var remaining := player.dash_cooldown_left / Player.DASH_COOLDOWN
	var shade := Rect2(icon.position + Vector2(0, ICON_SIZE * (1.0 - remaining)),
			Vector2(ICON_SIZE, ICON_SIZE * remaining))
	_canvas.draw_rect(shade, Color(0, 0, 0, 0.7))
	_canvas.draw_rect(icon, Color.WHITE, false, 2.0)
	_canvas.draw_string(ThemeDB.fallback_font, icon.position + Vector2(0, 33), "Dash",
			HORIZONTAL_ALIGNMENT_CENTER, ICON_SIZE, 16)


func _bar(at: Vector2, fraction: float, fill: Color, back: Color) -> void:
	_canvas.draw_rect(Rect2(at, BAR_SIZE), back)
	_canvas.draw_rect(Rect2(at, Vector2(BAR_SIZE.x * fraction, BAR_SIZE.y)), fill)
