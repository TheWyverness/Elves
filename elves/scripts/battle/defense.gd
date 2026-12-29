extends Node
## Runs a defense: enemies arrive at the arena's edge in waves. Health carries
## over from one wave to the next, and nothing heals in the break between them.
##
## Every enemy is made when the match starts and waits out of the world until
## her wave, so the match is only won once the last wave has fallen.

const Arena := preload("res://scripts/arena.gd")
const Fighter := preload("res://scripts/fighter.gd")
const Effects := preload("res://scripts/ability_effects.gd")
const Sound := preload("res://scripts/sound.gd")

const GATE_RADIUS := 18.5
const GATES := 8
const SAFE_DISTANCE := 16.0  # a wave does not arrive nearer to the player than this
const GATES_PER_WAVE := 3
const BREAK_TIME := 4.0

var match_node: Node3D  # match.gd

var _waves: Array = []  # of Array[Fighter]
var _wave := -1
var _resting := false


## Where enemies come in. The arena keeps these clear of cover.
static func gates() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for i in GATES:
		spots.append(Vector2.from_angle(TAU * i / GATES) * GATE_RADIUS)
	return spots


func setup() -> void:
	var entries: Array = match_node.config.fighters
	for i in entries.size():
		if not entries[i].has("group"):
			continue
		var group: int = entries[i].group
		while _waves.size() <= group:
			_waves.append([])
		var fighter: Fighter = match_node.fighters[i]
		_waves[group].append(fighter)
		fighter.set_dormant(true)
	_send(0)


func status() -> String:
	return "Wave %d of %d" % [_wave + 1, _waves.size()]


func _physics_process(_delta: float) -> void:
	if match_node.over or _resting or _wave >= _waves.size() - 1:
		return
	if _waves[_wave].all(func(f: Fighter) -> bool: return f.down):
		_rest()


func _rest() -> void:
	_resting = true
	match_node.player.healing_locked = true
	match_node.announce("Wave cleared", 2.0)
	await match_node.wait(BREAK_TIME)
	if match_node.over:
		return
	match_node.player.healing_locked = false
	_send(_wave + 1)
	match_node.announce("Wave %d" % (_wave + 1), 1.5)
	Sound.play_local("start")
	_resting = false


func _send(wave: int) -> void:
	_wave = wave
	var from: Vector3 = match_node.player.position
	var player_at := Vector2(from.x, from.z)
	var open := gates().filter(func(gate: Vector2) -> bool:
		return gate.distance_to(player_at) >= SAFE_DISTANCE)
	open.shuffle()
	open.resize(mini(open.size(), GATES_PER_WAVE))

	var used := {}  # gate -> how many have come through it
	var arrivals: Array = _waves[wave]
	for i in arrivals.size():
		var fighter: Fighter = arrivals[i]
		var gate: Vector2 = open[i % open.size()]
		var number: int = used.get(gate, 0)
		used[gate] = number + 1
		# Side by side along the edge, then a row further in.
		var at := gate + gate.normalized().orthogonal() * (number % 3 - 1) * 1.2 \
				- gate.normalized() * floorf(number / 3.0) * 1.2
		fighter.position = Vector3(at.x, Arena.height_at(at.x, at.y), at.y)
		fighter.face(from)
		fighter.set_dormant(false)
	for gate: Vector2 in used:
		Effects.show_ring(match_node, Vector3(gate.x, Arena.height_at(gate.x, gate.y), gate.y),
				2.5, Color(0.8, 0.15, 0.15))
