extends CanvasLayer
## Esc pauses the match. This node keeps running while everything else stops.

signal quit_requested

var allowed := true  # turned off once a duel is over

var _root: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 2
	_root = ColorRect.new()
	_root.color = Color(0, 0, 0, 0.6)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 240
	centre.add_child(column)
	for entry: Array in [["Resume", _set_paused.bind(false)],
			["Return to fortress", func() -> void: quit_requested.emit()]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size.y = 44
		button.pressed.connect(entry[1])
		column.add_child(button)


func _unhandled_input(event: InputEvent) -> void:
	if allowed and event.is_action_pressed("pause"):
		_set_paused(not get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_root.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
