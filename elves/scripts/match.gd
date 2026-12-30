extends Node3D
## One match or training session: who is in it, how it starts and ends, and the
## feedback (sparks, shake, freeze, sound) when hits land.
##
## Offline and on the host this runs the game. On a guest the same match is
## built, but its fighters are puppets moved by match_sync.gd.

signal left
signal won  # this computer's player beat the computer
signal finished  # a world map battle was fought to the end, won or lost
signal ended     # any fight was seen through to the end, training aside
signal level_cleared  # exploration: every enemy on the level has fallen
signal rematch_requested
signal portal_entered  # exploration: on to the next level

const Arena := preload("res://scripts/arena.gd")
const Fighter := preload("res://scripts/fighter.gd")
const Player := preload("res://scripts/player.gd")
const AiFighter := preload("res://scripts/ai_fighter.gd")
const Minion := preload("res://scripts/minion.gd")
const Scarecrow := preload("res://scripts/scarecrow.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Hud := preload("res://scripts/hud.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const Combat := preload("res://scripts/combat.gd")
const Feedback := preload("res://scripts/feedback.gd")
const Sound := preload("res://scripts/sound.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Caster := preload("res://scripts/caster.gd")
const Session := preload("res://scripts/net/session.gd")
const MatchSync := preload("res://scripts/net/match_sync.gd")
const Replicator := preload("res://scripts/net/replicator.gd")
const Wilds := preload("res://scripts/wilds.gd")
const Defense := preload("res://scripts/battle/defense.gd")
const Exploration := preload("res://scripts/battle/exploration.gd")
const Run := preload("res://scripts/run.gd")
const ResultsScreen := preload("res://scripts/results_screen.gd")
const Stats := preload("res://scripts/stats.gd")

const GAME_SPEED := 0.8
const SPAWN_DISTANCE := 14.0  # from the middle, team 0 south and team 1 north
const SPAWN_SPACING := 5.0    # between team mates
const INTRO_TIME := 1.2
# Near, middle and one on top of a hill (x, z).
const SCARECROW_SPOTS: Array[Vector2] = [Vector2(-2, 10), Vector2(0, 0), Vector2(11, 0)]
const LOCAL_COLOUR := Color(0.15, 0.35, 0.85)  # blue is you
const ALLY_COLOUR := Color(0.1, 0.6, 0.6)
const ENEMY_COLOUR := Color(0.8, 0.15, 0.15)   # red is the other side

var config := {}          # from roster.gd
var session: Session      # null offline
var sync: MatchSync       # null offline
var run: Run              # the exploration run this level is part of, else null
var fighters: Array[Fighter] = []
var player: Player        # this computer's fighter
var training := false
var over := false
# Found during the fight: chests, minion drops and cleared levels. Ingots are
# rarities.
var spoils := {"items": [], "ingots": [], "crystals": 0}
var arena: Arena
# What the results screen lists. main.gd fills it in as the match ends. Ingots
# are rarities; "allies" is only set for an exploration run, to cover every level.
var rewards := {"items": [], "ingots": [], "crystals": 0, "note": "", "allies": []}

var _results: ResultsScreen  # null until the fight is over
var _battle: Node  # defense.gd or exploration.gd; null in an arena fight
var _camera_rig: CameraRig
var _hud: Hud
var _pause: PauseMenu
var _freeze_id := 0
var _freeze_until := 0  # real time in milliseconds


func _ready() -> void:
	training = config.mode == "training"
	var kind: String = config.get("kind", "arena")
	if kind == "exploration":
		arena = Wilds.new()
		arena.camp_count = config.bands.count("camp")
		arena.patrol_count = config.bands.count("patrol")
		arena.ambush_count = config.bands.count("ambush")
	else:
		arena = Arena.new()
	arena.biome = config.get("biome", "meadow")
	arena.layout_seed = config.get("seed", 0)
	arena.keep_clear = _spots_to_keep_clear()
	add_child(arena)
	_add_fighters()
	if run and run.health > 0.0:  # as she was on leaving the last level
		player.health = run.health
		player.healing_charges = run.healing_charges
	if kind != "arena":
		_battle = Defense.new() if kind == "defense" else Exploration.new()
		_battle.match_node = self

	_hud = Hud.new()
	_hud.player = player
	_hud.fighters = fighters
	_hud.can_return = run != null
	if _battle:
		add_child(_battle)
		_battle.setup()  # moves people about, so before the camera looks

	_camera_rig = CameraRig.new()
	_camera_rig.target = player
	_camera_rig.yaw = player.facing_yaw  # start looking at the other side
	add_child(_camera_rig)
	player.camera_rig = _camera_rig

	if training:
		for spot in SCARECROW_SPOTS:
			var scarecrow := Scarecrow.new()
			scarecrow.position = Vector3(spot.x, Arena.height_at(spot.x, spot.y), spot.y)
			scarecrow.struck.connect(show_struck.bind(scarecrow))
			add_child(scarecrow)

	add_child(_hud)

	_pause = PauseMenu.new()
	_pause.online = session != null
	_pause.quit_requested.connect(func() -> void: left.emit())
	_pause.toggled.connect(func(open: bool) -> void: player.menu_open = open)
	add_child(_pause)

	if session:
		sync = MatchSync.new()
		sync.session = session
		sync.match_node = self
		sync.match_id = config.id
		add_child(sync)

	if not training:
		_intro()


func _process(_delta: float) -> void:
	if _battle:
		_hud.status = _battle.status()
	if _battle is Exploration:
		_hud.channel = _battle.channel


## For defense.gd and exploration.gd.
func announce(text: String, duration: float) -> void:
	if not over:
		_hud.announce(text, duration)


func notice(text: String, colour: Color) -> void:
	_hud.notice(text, colour)


func wait(seconds: float) -> void:
	await _wait(seconds)


func _add_fighters() -> void:
	var local_peer := session.id if session else 0
	var local_team := 0
	for entry: Dictionary in config.fighters:
		if entry.peer == local_peer:
			local_team = entry.team

	var sizes := {}  # team -> how many heroes
	var minions := 0
	var allies := 0  # minions on the player's side
	for entry: Dictionary in config.fighters:
		if not entry.has("minion"):
			sizes[entry.team] = sizes.get(entry.team, 0) + 1

	var placed := {}
	for entry: Dictionary in config.fighters:
		var fighter: Fighter
		if entry.has("minion"):
			var minion := Minion.new()
			minion.tier = entry.tier
			minion.record = entry.get("record", {})
			minion.boost = entry.get("boost", {})
			if entry.team == 0:
				minion.leader = player  # listed first, so already made
			fighter = minion
		elif entry.peer == -1:
			fighter = AiFighter.new()
		else:
			var person := Player.new()
			person.local = entry.peer == local_peer
			for ability: int in entry.loadout:
				person.abilities.append(Caster.ALL[ability])
			person.can_cycle = training
			if person.local:
				player = person
			fighter = person
		fighter.team = entry.team
		fighter.stats = entry.stats
		fighter.peer = entry.peer
		fighter.index = fighters.size()
		fighter.puppet = session != null and not session.is_host

		var side := 1.0 if entry.team == 0 else -1.0
		var place: int = placed.get(entry.team, 0)
		placed[entry.team] = place + 1
		var across: float = (place - (sizes.get(entry.team, 1) - 1) / 2.0) * SPAWN_SPACING
		fighter.position = Vector3(across * side, 0, SPAWN_DISTANCE * side)
		if entry.has("minion") and entry.team == 0:
			var at := _ally_spot(allies)
			allies += 1
			fighter.position = Vector3(at.x, 0, at.y)
		elif entry.has("minion") and not entry.has("group"):  # rows of six in front of their side
			var at := _minion_spot(minions)
			minions += 1
			fighter.position = Vector3(at.x, 0, at.y)
		fighter.position.y = Arena.height_at(fighter.position.x, fighter.position.z)
		fighter.facing_yaw = 0.0 if entry.team == 0 else PI
		if entry.peer == local_peer:
			fighter.armour_colour = LOCAL_COLOUR
		else:
			fighter.armour_colour = ALLY_COLOUR if entry.team == local_team else ENEMY_COLOUR
		fighters.append(fighter)
		add_child(fighter)

		if not fighter.puppet:
			fighter.struck.connect(show_struck.bind(fighter))
			fighter.died.connect(_on_died.bind(fighter))


## Minions stand in rows of six in front of their side.
func _minion_spot(number: int) -> Vector2:
	return Vector2((number % 6 - 2.5) * 2.4, -11.0 + 2.5 * floorf(number / 6.0))


## The player's minions stand in rows of ten just ahead of her.
func _ally_spot(number: int) -> Vector2:
	return Vector2((number % 10 - 4.5) * 1.8, 11.0 - 2.2 * floorf(number / 10.0))


## Where cover must not be generated. Hero spawns are always kept clear.
func _spots_to_keep_clear() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	if training:
		spots.append_array(SCARECROW_SPOTS)
	var allies := 0
	for entry: Dictionary in config.fighters:
		if entry.has("minion") and entry.team == 0:
			spots.append(_ally_spot(allies))
			allies += 1
	if config.get("kind", "") == "defense":
		spots.append_array(Defense.gates())
		return spots  # waves come through the gates, not the starting rows
	var minions := 0
	for entry: Dictionary in config.fighters:
		if entry.has("minion") and entry.team != 0:
			spots.append(_minion_spot(minions))
			minions += 1
	return spots


func _exit_tree() -> void:
	Engine.time_scale = GAME_SPEED


func _intro() -> void:
	for fighter in fighters:
		fighter.controls_enabled = false
	_hud.announce("Level %d" % run.level if run else "Engage!", INTRO_TIME + 0.5)
	Sound.play_local("start")
	await _wait(INTRO_TIME)
	for fighter in fighters:
		fighter.controls_enabled = true


## A timer that stops with the pause menu and dies with the match.
func _wait(seconds: float) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.start(seconds)
	await timer.timeout
	timer.queue_free()


## The tiers of all beaten minions added up: Common 1 to Legendary 5.
func defeated_tiers() -> int:
	var total := 0
	for fighter in fighters:
		if fighter is Minion and fighter.down and fighter.team != player.team:
			total += fighter.tier + 1
	return total


## The kills of everyone on this computer's side in this match: heroes, then
## minions, always in the same order.
func ally_kills() -> Array:
	var rows := []
	for minions: bool in [false, true]:
		for fighter in fighters:
			if fighter.team != player.team or fighter.is_minion != minions:
				continue
			var title := ""
			var colour := Color.WHITE
			if fighter is Minion:
				title = fighter.record.get("name", "Minion")
				colour = Loot.RARITIES[fighter.tier].colour
			else:
				title = fighter.stats.hero.capitalize()
				if fighter == player:
					title += " (you)"
				elif fighter.peer >= 0:
					title += " (friend)"
				else:
					title += " (computer)"
			rows.append({"name": title, "colour": colour,
					"kills": fighter.hero_kills + fighter.minion_kills})
	return rows


func _show_results(title: String, buttons: Array) -> void:
	_hud.hide_banner()
	_results = ResultsScreen.new()
	_results.title = title
	_results.rewards = rewards
	_results.allies = rewards.allies if run else ally_kills()
	add_child(_results)
	_results.set_buttons(buttons)


## Into the red portal. The level is frozen until the next one replaces it.
func enter_portal() -> void:
	if over:
		return
	over = true
	for fighter in fighters:
		fighter.end_fight()
	portal_entered.emit()


## The Fortress Portal finished channelling: the run ends with everything kept.
func return_home() -> void:
	if over:
		return
	over = true
	for fighter in fighters:
		fighter.end_fight()
	_pause.close()
	_pause.allowed = false
	_hud.show_fight = false
	Sound.play_local("victory")
	ended.emit()
	finished.emit()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_results("Home safe", [["Continue", func() -> void: left.emit()]])


## Effects, shake and freeze for a hit. The sound is made only where the game
## runs; guests are sent it.
func show_struck(result: Combat.Result, target: Node3D) -> void:
	var contact: Dictionary = target.contact
	if target is Fighter:  # scarecrows are not in the list, nor ever online
		Replicator.record(["struck", fighters.find(target), result, contact])
	var melee: bool = contact.get("melee", false)
	var heavy: bool = contact.get("heavy", false) and result == Combat.Result.HIT
	var away: Vector3 = contact.get("away", Vector3.ZERO)
	var colour := Combat.ORANGE
	var sound := "slash" if melee else "hit"
	if result == Combat.Result.BLOCKED:
		colour = Combat.BLUE
		sound = "block"
	elif result == Combat.Result.PARRIED:
		colour = Combat.WHITE
		sound = "parry"
	# On the side of the body the blow came from.
	var at: Vector3 = target.global_position \
			+ Vector3.UP * target.body_height * 0.65 - away * target.body_radius
	Feedback.impact(self, at, away, colour, melee, heavy)
	Feedback.sparks(self, at, colour)
	if result == Combat.Result.HIT:
		target.flash()
	if session == null or session.is_host:
		Sound.play(sound)
		if heavy:
			Sound.play("heavy")

	# The full weight is kept for blows this computer's player gives or takes.
	var taken := target == player
	if taken or contact.get("by", -1) == player.index:
		var force := 1.0 if melee else 0.6
		if heavy or result == Combat.Result.PARRIED:
			force *= 1.4
		_camera_rig.shake(force * (1.2 if taken else 1.0))
		_camera_rig.kick(minf(force * (0.8 if melee else 0.5), 1.0))
		# Freezing would stall the game for everyone else, so only offline.
		if session == null:
			var stop := 0.04
			if result == Combat.Result.PARRIED:
				stop = 0.14
			elif melee:
				stop = 0.13 if heavy else 0.085
			_freeze(stop)
	# Blows on the player's own minions would keep the camera shaking.
	elif not (target is Minion and target.team == player.team):
		_camera_rig.shake(0.25)


## Slows the game almost to a stop for a few real milliseconds. A shorter freeze
## never cuts a longer one off.
func _freeze(seconds: float) -> void:
	_freeze_id += 1
	var id := _freeze_id
	var now := Time.get_ticks_msec()
	_freeze_until = maxi(_freeze_until, now + int(seconds * 1000.0))
	Engine.time_scale = 0.05
	await get_tree().create_timer((_freeze_until - now) / 1000.0, true, false, true).timeout
	if is_inside_tree() and id == _freeze_id:
		Engine.time_scale = GAME_SPEED


func _on_died(fallen: Fighter) -> void:
	if over:
		return
	fallen.fall()
	Replicator.record(["down", fallen.index])
	_count_kill(fallen)
	# In a world map battle the player's minions do not fight on without her.
	if not (config.mode == "battle" and fallen == player):
		for fighter in fighters:
			if fighter.team == fallen.team and not fighter.down:
				return  # her side fights on
	var winning_team := 1 - fallen.team
	if run and winning_team == player.team:
		_reward_level()
		level_cleared.emit()
		if run.level < Run.MAX_LEVEL:  # the run goes on: she chooses when to leave
			announce("Level cleared", 2.0)
			Sound.play_local("victory")
			return
	var tally := fighters.map(func(f: Fighter) -> Array: return [f.hero_kills, f.minion_kills])
	Replicator.record(["end", winning_team, fallen.index, tally])
	end(winning_team, fallen)


## Credits the last hit to whoever dealt it, and lets a beaten enemy minion leave
## a Common item behind.
func _count_kill(fallen: Fighter) -> void:
	var slayer := fallen.killer as Fighter
	if slayer and slayer.team != fallen.team:
		if fallen is Minion:
			slayer.minion_kills += 1
		else:
			slayer.hero_kills += 1
		if slayer is Minion and slayer.team == player.team and not slayer.record.is_empty():
			slayer.record.kills += 1
	if fallen.team == player.team:
		return
	if config.mode == "battle" and fallen is Minion and randf() < Loot.COMMON_PER_MINION:
		var item := Loot.roll(0)
		spoils.items.append(item)
		notice("Dropped: %s" % Loot.title(item), Loot.colour(item))


## Clearing an exploration level pays what winning a battle does.
func _reward_level() -> void:
	for i in Loot.drop_count(defeated_tiers()):
		spoils.items.append(Loot.roll())
	for i in Loot.EXTRA_COMMONS:
		spoils.items.append(Loot.roll(0))
	spoils.crystals += Run.LEVEL_CRYSTALS


## The last of one side has fallen.
func end(winning_team: int, loser: Fighter) -> void:
	if over:
		return
	over = true
	ended.emit()
	if config.mode == "battle":
		finished.emit()
	var victory := player.team == winning_team
	if victory and config.mode != "versus":
		won.emit()

	# The camera shows you if you are standing and won, else whoever did.
	var winner: Fighter = player if victory and not player.down else null
	for fighter in fighters:
		if winner == null and fighter.team == winning_team and not fighter.down \
				and not fighter.dormant and not fighter.unaware:
			winner = fighter
	for fighter in fighters:
		fighter.end_fight()
	loser.fall()
	# Nobody may be left to bow: an arrow can land after its archer has fallen.
	if winner:
		winner.bow_to(loser)
		loser.face(winner.global_position)
	_pause.close()
	_pause.allowed = false
	_hud.show_fight = false
	_hud.announce("Victory" if victory else "Defeat", 0.0)
	Sound.play_local("victory" if victory else "defeat")

	await _wait(0.6)
	if winner:
		_camera_rig.watch(winner, loser)
	await _wait(1.4)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if sync == null and session != null:
		return  # the friend left meanwhile, and that screen is already up
	var buttons: Array
	if session == null:
		buttons = [["Continue", func() -> void: left.emit()]]
	elif session.is_host:
		buttons = [["Rematch", func() -> void: rematch_requested.emit()],
				["Leave", func() -> void: left.emit()]]
	else:
		buttons = [["Leave (or wait for a rematch)", func() -> void: left.emit()]]
	_show_results("Victory" if victory else "Defeat", buttons)


## A friend has gone, so there is nothing more to do here.
func connection_lost(reason: String) -> void:
	if sync:
		sync.queue_free()
		sync = null
	if over:  # the fight was already decided: keep its results
		if _results:
			_results.set_note(reason)
			_results.set_buttons([["Return to fortress", func() -> void: left.emit()]])
		return
	over = true
	for fighter in fighters:
		fighter.end_fight()
	_pause.close()
	_pause.allowed = false
	_hud.show_fight = false
	_hud.announce(reason, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud.set_buttons([["Return to fortress", func() -> void: left.emit()]])
