extends Node
## Keeps an online match in step. The host runs the whole game and sends what it
## looks like; guests send only what they want to do. So the rules live in one
## place and a guest cannot give herself health or damage.

const Session := preload("res://scripts/net/session.gd")
const Replicator := preload("res://scripts/net/replicator.gd")
const Fighter := preload("res://scripts/fighter.gd")
const Arrow := preload("res://scripts/arrow.gd")
const Combat := preload("res://scripts/combat.gd")
const Effects := preload("res://scripts/ability_effects.gd")
const DashEffects := preload("res://scripts/dash_effects.gd")
const Sound := preload("res://scripts/sound.gd")

var session: Session
var match_node: Node3D  # match.gd
var match_id := 0       # so that late messages from the last match are ignored

var _shots := {}        # guest only: net id -> Arrow


func _ready() -> void:
	# The host reports after everyone has moved; a guest asks before anything.
	process_physics_priority = 100 if session.is_host else -100
	Replicator.events.clear()
	Replicator.recording = session.is_host


func _exit_tree() -> void:
	Replicator.recording = false
	Replicator.events.clear()


func _physics_process(_delta: float) -> void:
	if session.is_host:
		_send_state()
	else:
		var player: Fighter = match_node.player
		player.read_local_input()
		session.send(["input", match_id, player.intent.pack()])


func handle(from: int, message: Array) -> void:
	if message.size() < 3 or not message[1] is int or message[1] != match_id:
		return
	if session.is_host and message[0] == "input":
		for fighter: Fighter in match_node.fighters:
			if fighter.peer == from and message[2] is Array:
				fighter.intent.unpack(message[2])
	elif not session.is_host and message[0] == "state" and message.size() == 5:
		_apply_state(message[2], message[3], message[4])


func _send_state() -> void:
	if session.is_backed_up():
		return  # events keep until the next one
	var fighters := []
	for fighter: Fighter in match_node.fighters:
		fighters.append(fighter.net_state())
	var shots := []
	for shot: Arrow in get_tree().get_nodes_in_group("projectiles"):
		shots.append([shot.net_id, shot.global_position, shot.direction,
				shot.is_spell, shot.colour, shot.radius, shot.magic, shot.look])
	session.send(["state", match_id, fighters, shots, Replicator.take()])


func _apply_state(fighters: Array, shots: Array, events: Array) -> void:
	for i in mini(fighters.size(), match_node.fighters.size()):
		match_node.fighters[i].apply_state(fighters[i])

	var seen := {}
	for data: Array in shots:
		var id: int = data[0]
		seen[id] = true
		var shot: Arrow = _shots.get(id)
		if shot:
			shot.show_at(data[1], data[2])
			continue
		shot = Arrow.new()
		shot.visual_only = true
		shot.position = data[1]
		shot.direction = data[2]
		shot.is_spell = data[3]
		shot.colour = data[4]
		shot.radius = data[5]
		shot.magic = data[6]
		shot.look = data[7]
		match_node.add_child(shot)
		_shots[id] = shot
	for id: int in _shots.keys():
		if not seen.has(id):
			_shots[id].queue_free()
			_shots.erase(id)

	for event: Array in events:
		_play(event)


func _play(event: Array) -> void:
	match event[0]:
		"sound":
			Sound.play_local(event[1], event[2])
		"popup":
			Combat.popup(match_node, event[1], event[2], event[3])
		"fan":
			Effects.show_fan(match_node, event[1], event[2], event[3], event[4], event[5], event[6])
		"ring":
			Effects.show_ring(match_node, event[1], event[2], event[3], event[4])
		"rain":
			Effects.show_rain(match_node, event[1], event[2], event[3])
		"bolt":
			Effects.show_bolt(match_node, event[1], event[2], event[3])
		"blast":
			Effects.show_blast(match_node, event[1], event[2], event[3])
		"ice":
			Effects.show_ice(match_node, event[1], event[2], event[3])
		"surge":
			Effects.show_surge(match_node, event[1], event[2], event[3], event[4])
		"motes":
			Effects.show_motes(match_node, event[1], event[2], event[3])
		"dash":
			var effects := DashEffects.new()
			effects.position = event[1]
			effects.direction = event[2]
			effects.on_ground = event[3]
			match_node.add_child(effects)
		"jolt":
			match_node.fighters[event[1]].jolt(event[2], event[3])
		"struck":
			match_node.fighters[event[1]].contact = event[3]
			match_node.show_struck(event[2], match_node.fighters[event[1]])
		"no_stamina":
			match_node.fighters[event[1]].out_of_stamina.emit()
		"shoot":
			match_node.fighters[event[1]].show_shot()
		"down":
			match_node.fighters[event[1]].fall()
		"end":
			for i in mini(event[3].size(), match_node.fighters.size()):
				match_node.fighters[i].hero_kills = event[3][i][0]
				match_node.fighters[i].minion_kills = event[3][i][1]
			match_node.end(event[1], match_node.fighters[event[2]])
