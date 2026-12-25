extends Label3D
## A number that floats upwards, fades and removes itself.

const LIFETIME := 0.8


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true  # readable through the scarecrow and cover
	font_size = 96
	outline_size = 24
	pixel_size = 0.005
	modulate = Color(1.0, 0.65, 0.15)  # orange means a hit

	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position:y", position.y + 1.0, LIFETIME)
	tween.tween_property(self, "modulate:a", 0.0, LIFETIME).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "outline_modulate:a", 0.0, LIFETIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)
