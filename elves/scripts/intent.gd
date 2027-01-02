extends RefCounted
## What a person wants her fighter to do. The keyboard fills this in for the
## local player and the network fills it in for a friend, so the fighter cannot
## tell the difference.
##
## Presses are counted, not flagged, so that a quick tap is never lost when two
## network messages arrive in the same frame.

const SLOTS := 3

var yaw := 0.0
var move := Vector2.ZERO  # x is right, y is back, as the keys give it
var aim := Vector3.ZERO
var jump_held := false
var block := false
var dash_held := false  # holding on after a dash keeps an Elf in stealth
var attack := false
var jumps := 0
var dashes := 0
var swaps := 0
var heals := 0  # Healing Charge presses
var ability_presses: Array[int] = [0, 0, 0]
var ability_held: Array[bool] = [false, false, false]


func pack() -> Array:
	return [yaw, move, aim, jump_held, block, attack, jumps, dashes, swaps,
			ability_presses.duplicate(), ability_held.duplicate(), heals, dash_held]


## Takes a friend's message, ignoring anything that is not what pack() makes.
func unpack(data: Array) -> void:
	var types := [TYPE_FLOAT, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_BOOL, TYPE_BOOL, TYPE_BOOL,
			TYPE_INT, TYPE_INT, TYPE_INT, TYPE_ARRAY, TYPE_ARRAY, TYPE_INT, TYPE_BOOL]
	if data.size() != types.size():
		return
	for i in types.size():
		if typeof(data[i]) != types[i]:
			return
	if not is_finite(data[0]) or not data[1].is_finite() or not data[2].is_finite():
		return
	yaw = data[0]
	move = data[1].limit_length(1.0)  # no running faster than the rules allow
	aim = data[2]
	jump_held = data[3]
	block = data[4]
	attack = data[5]
	jumps = data[6]
	dashes = data[7]
	swaps = data[8]
	heals = data[11]
	dash_held = data[12]
	for slot in SLOTS:
		if data[9].size() == SLOTS and data[9][slot] is int:
			ability_presses[slot] = data[9][slot]
		if data[10].size() == SLOTS and data[10][slot] is bool:
			ability_held[slot] = data[10][slot]
