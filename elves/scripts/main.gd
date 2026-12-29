extends Node
## Entry point: global settings, the fortress lobby, connecting to a friend and
## starting or leaving a match.

const Lobby := preload("res://scripts/lobby.gd")
const Profile := preload("res://scripts/profile.gd")
const Match := preload("res://scripts/match.gd")
const Sound := preload("res://scripts/sound.gd")
const Locations := preload("res://scripts/world/locations.gd")
const Roster := preload("res://scripts/roster.gd")
const Session := preload("res://scripts/net/session.gd")
const Stats := preload("res://scripts/stats.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Run := preload("res://scripts/run.gd")

const GAME_SPEED := 0.8

var profile := Profile.new()

var _lobby: Lobby
var _match: Match
var _run: Run              # null unless on an exploration run
var _session: Session      # null unless playing, or waiting to play, online
var _hosted_mode := ""     # host: "coop" or "versus"
var _guest := 0            # host: the friend's number once she has said hello
var _guest_loadout := []
var _guest_stats := {}
var _matches := 0          # host: numbers each online match
var _banked := [0, 0]      # hero and minion kills of this match already saved


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # so that M works while paused
	Engine.time_scale = GAME_SPEED
	get_tree().physics_interpolation = true
	get_viewport().physics_object_picking = true  # clicking buildings
	profile.load_saved()
	_setup_input()
	add_child(Sound.new())
	show_lobby()


func show_lobby() -> void:
	if _match:
		_bank_kills()  # kept even if the battle was quit
		profile.save()  # and minions' kills
	_run = null  # quitting a run part way forfeits its loot
	_leave_online()
	_clear_match()
	get_tree().paused = false
	Engine.time_scale = GAME_SPEED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_lobby = Lobby.new()
	_lobby.profile = profile
	_lobby.chosen.connect(start)
	_lobby.host_requested.connect(host_game)
	_lobby.join_requested.connect(join_game)
	_lobby.cancel_requested.connect(func() -> void:
		_leave_online()
		_lobby.set_online(""))
	add_child(_lobby)


## A battle at a place on the world map, or training.
func start(place_id: String) -> void:
	_leave_online()
	if place_id == "training":
		_begin(Roster.setup("training", [Array(profile.loadout)], [profile.stats()]))
	else:
		var covens: Array = profile.covens if profile.bring_covens else []
		var place := Locations.find(place_id)
		if place.get("battle", "") == "exploration":
			_run = Run.new()
			_run.place_id = place_id
			_run.covens = covens
			_start_level()
			return
		_begin(Roster.battle(place, Array(profile.loadout), profile.stats(), covens))
		_match.finished.connect(profile.record_battle.bind(covens))


## Builds the run's current level: new country, stronger enemies.
func _start_level() -> void:
	_begin(Roster.battle(Locations.find(_run.place_id), Array(profile.loadout), profile.stats(),
			_run.covens, _run.level), _run)
	# Deferred, as the portal is found in the middle of a physics step.
	_match.portal_entered.connect(_next_level, CONNECT_DEFERRED)
	_match.finished.connect(_end_run)


func _next_level() -> void:
	if not _run:
		return
	_bank_kills()
	_run.leave_level(_match.player, _match.spoils, _match.ally_kills())
	_run.level += 1
	_start_level()


## The hero fell, came home by Fortress Portal or cleared the last level.
func _end_run() -> void:
	_run.leave_level(_match.player, _match.spoils, _match.ally_kills())
	var lost := _run.lose_half() if _match.player.down else ""
	profile.crystals += _run.crystals
	profile.stash.append_array(_run.items)
	for rarity: int in _run.ingots:
		profile.ingots[rarity] += 1
	profile.record_battle(_run.covens)
	profile.save()
	_match.rewards = {"items": _run.items, "ingots": _run.ingots, "crystals": _run.crystals,
			"note": _run.headline(lost), "allies": _run.allies}
	_run = null


## Asks for a share code and waits for a friend to use it.
func host_game(mode: String) -> void:
	_new_session()
	_hosted_mode = mode
	_session.host(profile.server, 2)
	_lobby.set_online("Asking for a code...", "", true)


func join_game(share_code: String) -> void:
	_new_session()
	_session.join(profile.server, share_code)
	_lobby.set_online("Joining...", "", true)


func _new_session() -> void:
	_leave_online()
	_session = Session.new()
	_session.hosted.connect(func(share_code: String) -> void:
		_lobby.set_online("%s: waiting for your friend. Give her this code:"
				% Roster.MODE_NAMES[_hosted_mode], share_code, true))
	_session.joined.connect(func() -> void:
		_lobby.set_online("Found the game. Waiting for the host...", "", true)
		_session.send(["hello", Session.VERSION, Array(profile.loadout),
				profile.upgrades[profile.character], profile.worn(), profile.character]))
	_session.peer_left.connect(_on_peer_left)
	_session.received.connect(_on_message)
	_session.closed.connect(_on_closed)
	add_child(_session)


func _leave_online() -> void:
	if _session:
		_session.close()
		remove_child(_session)
		_session.queue_free()
		_session = null
	_guest = 0


func _on_message(from: int, message: Array) -> void:
	match message[0]:
		"hello":
			if not _session.is_host or _guest != 0 or message.size() < 2:
				return
			if not message[1] is int or message[1] != Session.VERSION \
					or message.size() != 6:
				_session.send(["refuse", "You and the host have different versions."], from)
				return
			_guest = from
			_guest_loadout = Roster.checked_loadout(message[2])
			_guest_stats = Stats.compute(Stats.checked_upgrades(message[3]),
					Stats.checked_gear(message[4]), Stats.checked_hero(message[5]))
			_start_online()
		"start":
			if not _session.is_host and message.size() == 2 and message[1] is Dictionary:
				_begin(message[1])
		"refuse":
			if not _session.is_host and message.size() == 2:
				_on_closed(str(message[1]))
		"input", "state":
			if _match and _match.sync:
				_match.sync.handle(from, message)


## Host: builds the match and tells the friend to build the same one.
func _start_online() -> void:
	_matches += 1
	var config := Roster.setup(_hosted_mode,
			[Array(profile.loadout), _guest_loadout],
			[profile.stats(), _guest_stats], _matches)
	_session.send(["start", config])
	_begin(config)


func _on_peer_left(id: int) -> void:
	if id == _guest:
		_on_closed("Your friend left.")


func _on_closed(reason: String) -> void:
	_leave_online()
	if _match:
		_match.connection_lost(reason)
		_match.session = null
	elif _lobby:
		_lobby.set_online(reason)


func _begin(config: Dictionary, run: Run = null) -> void:
	if _lobby:
		remove_child(_lobby)  # at once, so its camera and sky do not linger
		_lobby.queue_free()
		_lobby = null
	_clear_match()
	get_tree().paused = false
	Engine.time_scale = GAME_SPEED
	_match = Match.new()
	_match.process_mode = Node.PROCESS_MODE_PAUSABLE
	_match.config = config
	_match.session = _session
	_match.run = run
	_match.left.connect(show_lobby)
	_match.won.connect(_reward)
	_match.rematch_requested.connect(_start_online)
	_match.ended.connect(_record_battle)
	_match.level_cleared.connect(func() -> void:
		profile.add_hero_record(_match.player.stats.hero, {"levels": 1}))
	_banked = [0, 0]
	add_child(_match)


## Removed at once, so that a rematch does not find the old fighters.
func _clear_match() -> void:
	if _match:
		remove_child(_match)
		_match.queue_free()
		_match = null


## Saves the kills the hero has made since they were last saved.
func _bank_kills() -> void:
	if not _match or _match.training or not _match.player:
		return
	var hero := _match.player
	profile.add_hero_record(hero.stats.hero, {"heroes": hero.hero_kills - _banked[0],
			"minions": hero.minion_kills - _banked[1]})
	_banked = [hero.hero_kills, hero.minion_kills]


## A fight was seen through. A whole exploration run counts as one battle.
func _record_battle() -> void:
	_bank_kills()
	profile.add_hero_record(_match.player.stats.hero, {"battles": 1})


func _reward() -> void:
	if _match.run:
		return  # a run pays out when it ends
	profile.crystals += Profile.DUEL_REWARD
	var items: Array[Dictionary] = []
	items.append_array(_match.spoils.items)
	for i in Loot.drop_count(_match.defeated_tiers()):
		items.append(Loot.roll())
	for i in Loot.EXTRA_COMMONS:
		items.append(Loot.roll(0))
	for item in items:
		profile.add_item(item)  # also saves
	for rarity: int in _match.spoils.ingots:
		profile.ingots[rarity] += 1
	profile.save()
	_match.rewards.items = items
	_match.rewards.ingots = _match.spoils.ingots
	_match.rewards.crystals = Profile.DUEL_REWARD


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))


## Registers the controls in code, so there is nothing to set up in the editor.
func _setup_input() -> void:
	var keys := {
		"move_forward": KEY_W, "move_back": KEY_S,
		"move_left": KEY_A, "move_right": KEY_D,
		"jump": KEY_SPACE, "block": KEY_SHIFT, "swap": KEY_F, "heal": KEY_C,
		"ability_1": KEY_Q, "ability_2": KEY_E, "ability_3": KEY_R,
		"cycle_1": KEY_1, "cycle_2": KEY_2, "cycle_3": KEY_3,
		"mute": KEY_M, "pause": KEY_ESCAPE, "portal": KEY_B,
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		# Physical keys keep WASD in place on non-QWERTY keyboards.
		event.physical_keycode = keys[action]
		InputMap.action_add_event(action, event)

	var buttons := {"attack": MOUSE_BUTTON_LEFT, "dash": MOUSE_BUTTON_RIGHT}
	for action: String in buttons:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var click := InputEventMouseButton.new()
		click.button_index = buttons[action]
		InputMap.action_add_event(action, click)
