extends Label3D
## A number or word that floats upwards, fades and removes itself.

const LIFETIME := 0.8

var colour := Color.WHITE


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true  # readable through the scarecrow and cover
	font_size = 96 if text.is_valid_int() else 64
	outline_size = 24
	pixel_size = 0.005
	modulate = colour

	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position:y", position.y + 1.0, LIFETIME)
	tween.tween_property(self, "modulate:a", 0.0, LIFETIME).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "outline_modulate:a", 0.0, LIFETIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)
