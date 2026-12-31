extends Node3D
## A chest in an exploration battle, holding ingots, an item or a Healing Rune.
## Walking up to it opens it. A rune waits inside until there is a spent Healing
## Charge for it to restore.

const Loot := preload("res://scripts/fortress/loot.gd")

enum Contents { INGOTS, ITEM, RUNE }

## Chance of each, in the order of Contents. They add up to 100.
const WEIGHTS: Array[int] = [45, 30, 25]
const MAX_INGOTS := 2
const SIZE := Vector3(1.0, 0.55, 0.7)

var contents := Contents.INGOTS
var opened := false
var empty := false

var _lid: Node3D
var _light: OmniLight3D


func _init() -> void:
	var pick := randi() % 100
	for i in WEIGHTS.size():
		pick -= WEIGHTS[i]
		if pick < 0:
			contents = i as Contents
			return


func _ready() -> void:
	var body := StaticBody3D.new()  # layer 1, solid like other cover
	var shape := BoxShape3D.new()
	shape.size = SIZE
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = SIZE.y / 2.0
	body.add_child(collider)
	add_child(body)

	var wood := Color(0.36, 0.2, 0.09)
	var gold := Color(0.95, 0.75, 0.25)
	_box(self, SIZE, wood, Vector3(0, SIZE.y / 2.0, 0))
	_lid = Node3D.new()  # hinged along the back
	_lid.position = Vector3(0, SIZE.y, -SIZE.z / 2.0)
	add_child(_lid)
	_box(_lid, Vector3(SIZE.x, 0.2, SIZE.z), wood, Vector3(0, 0.1, SIZE.z / 2.0))
	_box(_lid, Vector3(0.14, 0.22, SIZE.z + 0.02), gold, Vector3(0, 0.1, SIZE.z / 2.0))
	_box(self, Vector3(0.16, 0.2, 0.04), gold, Vector3(0, SIZE.y - 0.1, SIZE.z / 2.0 + 0.02))

	_light = OmniLight3D.new()  # so that it can be spotted
	_light.light_color = gold
	_light.light_energy = 1.2
	_light.omni_range = 4.0
	_light.position.y = 1.3
	add_child(_light)


func open() -> void:
	if opened:
		return
	opened = true
	# Timed to the sound: the latch gives, then the hinge creaks the lid back.
	var lift := create_tween()
	lift.tween_interval(0.12)
	lift.tween_property(_lid, "rotation:x", -1.9, 0.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Nothing left to take.
func clear() -> void:
	empty = true
	_light.visible = false


func _box(parent: Node, size: Vector3, colour: Color, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
