extends Node3D
## Wind streaks and dust left behind by a dash. Removes itself when done.

const Vfx := preload("res://scripts/vfx.gd")

const LIFETIME := 0.35

var direction := Vector3.FORWARD
var on_ground := true


func _ready() -> void:
	# These are animated every frame, so physics smoothing would fight them.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var side := direction.cross(Vector3.UP)

	for i in 7:
		var from := side * randf_range(-0.7, 0.7) + Vector3.UP * randf_range(0.3, 1.8) \
				+ direction * randf_range(0.0, 2.5)
		var streak := Vfx.beam(self, from, from + direction * randf_range(1.0, 2.2),
				Color(0.65, 0.8, 1.0, 0.7), 0.1)
		streak.create_tween().tween_property(streak, "scale", Vector3(0.01, 0.01, 1), LIFETIME)

	if on_ground:
		var dust := Vfx.particles(self, Vector3.UP * 0.2, Vfx.SMOKE, Color(0.65, 0.55, 0.4, 0.6),
				10, LIFETIME, 0.8, 1.5, Vector3.UP, true, false)
		# Positions are relative to where the dash began.
		dust.local_coords = true

	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)
