extends Node
## Runs an exploration battle. Bands of enemies wait at camps or walk patrols
## across open country, and notice the player only when she comes near, is seen
## or attacks them. Others lie in ambush, out of sight until she walks into them.
## A red portal leads to the next level, and the player can channel a Fortress
## Portal to end the run.

const Arena := preload("res://scripts/arena.gd")
const Fighter := preload("res://scripts/fighter.gd")
const Player := preload("res://scripts/player.gd")
const Intent := preload("res://scripts/intent.gd")
const Combat := preload("res://scripts/combat.gd")
const Sound := preload("res://scripts/sound.gd")
const Chest := preload("res://scripts/chest.gd")
const Loot := preload("res://scripts/fortress/loot.gd")
const Effects := preload("res://scripts/ability_effects.gd")
const Portal := preload("res://scripts/portal.gd")
const Run := preload("res://scripts/run.gd")

const SIGHT := 18.0        # noticed from here with a clear view
const HEARING := 6.0       # noticed from here regardless
const HINT_AFTER := 30.0   # seconds without a foe before a direction is given
const CHEST_REACH := 1.8   # walking this close opens a chest
const PATROL_SPEED := 1.8  # how fast a patrol moves along its loop
const AMBUSH_TRIGGER := 7.0  # walking this near the middle springs it
const AMBUSH_SPRING := 9.0   # they appear this far out, in front of the rocks
const PORTAL_REACH := 1.4    # walking this close takes the red portal
const CHANNEL_TIME := 5.0    # seconds of standing still to get home

var match_node: Node3D  # match.gd
var channel := -1.0     # how much of the Fortress Portal is channelled, -1 if none

var _bands: Array = []        # of Array[Fighter]
var _kinds: Array = []        # "camp", "patrol" or "ambush", one per band
var _alerted: Array[bool] = []
var _patrols := {}  # band -> {"route", "at": where it has got to, "next": corner}
var _ambushes := {}  # band -> which of the arena's ambushes it lies in
var _quiet := 0.0
var _chests: Array[Chest] = []
var _portal: Portal  # null on the last level
var _presses := []   # the player's button counts when channelling began


## Puts the player at the way in and each band at its fire, trail or ambush.
func setup() -> void:
	var wilds: Node3D = match_node.arena
	var player: Fighter = match_node.player
	_move(player, wilds.start)
	player.facing_yaw = atan2(wilds.start.x, wilds.start.y)  # towards the middle

	var entries: Array = match_node.config.fighters
	# The player's minions start in rows behind her.
	var inward: Vector2 = -wilds.start.normalized()
	var allies := 0
	for i in entries.size():
		if not entries[i].has("minion") or entries[i].team != 0:
			continue
		var minion: Fighter = match_node.fighters[i]
		_move(minion, wilds.start - inward * (2.0 + 1.5 * floorf(allies / 5.0))
				+ inward.orthogonal() * (allies % 5 - 2) * 1.5)
		minion.facing_yaw = player.facing_yaw
		allies += 1

	_kinds = match_node.config.bands
	var places: Array[Vector2] = []  # where each band begins
	var used := {"camp": 0, "patrol": 0, "ambush": 0}
	for band in _kinds.size():
		var kind: String = _kinds[band]
		var number: int = used[kind]
		used[kind] += 1
		_bands.append([])
		_alerted.append(false)
		match kind:
			"patrol":
				var route: PackedVector2Array = wilds.routes[number]
				_patrols[band] = {"route": route, "at": route[0], "next": 1}
				places.append(route[0])
			"ambush":
				_ambushes[band] = number
				places.append(wilds.ambushes[number])
			_:
				places.append(wilds.camps[number])

	for i in entries.size():
		if not entries[i].has("group"):
			continue
		var band: int = entries[i].group
		var fighter: Fighter = match_node.fighters[i]
		var number: int = _bands[band].size()
		var offset := _offset(number) if _kinds[band] == "patrol" \
				else Vector2.from_angle(number * 2.4) * (1.8 + 0.35 * number)
		_move(fighter, places[band] + offset)
		fighter.home = fighter.position
		fighter.facing_yaw = randf() * TAU
		fighter.unaware = true
		fighter.marching = _kinds[band] == "patrol"
		if _kinds[band] == "ambush":
			fighter.set_dormant(true)
		_bands[band].append(fighter)

	for spot: Vector2 in wilds.chest_spots:
		var chest := Chest.new()
		chest.position = Vector3(spot.x, Arena.height_at(spot.x, spot.y), spot.y)
		chest.rotation.y = atan2(wilds.start.x - spot.x, wilds.start.y - spot.y)
		match_node.add_child(chest)
		_chests.append(chest)

	if match_node.run.level < Run.MAX_LEVEL:
		var at: Vector2 = wilds.portal_spot
		_portal = Portal.new()
		_portal.next_level = match_node.run.level + 1
		_portal.position = Vector3(at.x, Arena.height_at(at.x, at.y), at.y)
		_portal.rotation.y = atan2(wilds.start.x - at.x, wilds.start.y - at.y)
		match_node.add_child(_portal)

	# Any blow that reaches her, blocked or not, breaks the channelling.
	player.struck.connect(func(_result: int) -> void: _interrupt())


func status() -> String:
	var run: Run = match_node.run
	var spoils: Dictionary = match_node.spoils
	var text := "Level %d of %d\n" % [run.level, Run.MAX_LEVEL]
	text += "Loot: %d items, %d ingots, %d Crystals\n" % [run.items.size() + spoils.items.size(),
			run.ingots.size() + spoils.ingots.size(), run.crystals + spoils.crystals]
	text += "Camps cleared: %d of %d" % [_beaten("camp"), _kinds.count("camp")]
	var patrols := _kinds.count("patrol")
	if patrols > 0:
		text += "\nPatrols beaten: %d of %d" % [_beaten("patrol"), patrols]
	# Ambushes are not counted out loud until they are all that is left.
	if _beaten("camp") + _beaten("patrol") == _kinds.count("camp") + patrols \
			and _beaten("ambush") < _kinds.count("ambush"):
		text += "\nSomething still lurks out there"
	if _portal and _all_beaten():
		text += "\nThe red portal is %s" % _direction(_portal.position - match_node.player.position)
	elif _quiet >= HINT_AFTER:
		text += "\nTracks lead %s" % _direction_to_nearest()
	return text


func _physics_process(delta: float) -> void:
	if match_node.over:
		return
	if _check_portal():
		return
	_update_channel(delta)
	if match_node.over:
		return
	_check_chests()
	var fighting := false
	for i in _bands.size():
		if not _alerted[i]:
			match _kinds[i]:
				"ambush":
					if _walked_into(i):
						_spring(i)
				_:
					if _bands[i].any(_notices):
						_alert(i)
					elif _kinds[i] == "patrol":
						_march(i, delta)
		if _alerted[i] and _bands[i].any(func(f: Fighter) -> bool: return not f.down):
			fighting = true
	_quiet = 0.0 if fighting else _quiet + delta


## The red portal is always open: walking into it leaves this level behind.
func _check_portal() -> bool:
	var player: Fighter = match_node.player
	if not _portal or player.down:
		return false
	var offset := _portal.position - player.position
	if Vector2(offset.x, offset.z).length() > PORTAL_REACH or absf(offset.y) > 2.0:
		return false
	match_node.enter_portal()
	return true


## B begins or drops the Fortress Portal. It completes only if she does nothing
## else and nothing hits her.
func _update_channel(delta: float) -> void:
	var player: Player = match_node.player
	if Input.is_action_just_pressed("portal") and not player.menu_open \
			and player.controls_enabled and not player.down:
		if channel >= 0.0:
			_interrupt()
			return
		_presses = _button_counts()
		if _is_busy():
			match_node.notice("Stand still to open a Fortress Portal", Combat.YELLOW)
			return
		channel = 0.0
		Sound.play_local("portal")
	if channel < 0.0:
		return
	if _is_busy():
		_interrupt()
		return
	# A ring pulses round her once a second.
	if floorf(channel * CHANNEL_TIME) != floorf((channel * CHANNEL_TIME) - delta):
		Effects.show_ring(match_node, player.position, 2.0, Color(0.35, 0.7, 1.0))
	channel += delta / CHANNEL_TIME
	if channel >= 1.0:
		channel = -1.0
		match_node.return_home()


func _interrupt() -> void:
	if channel < 0.0:
		return
	channel = -1.0
	match_node.notice("Fortress Portal interrupted", Combat.YELLOW)


## Whether she is moving, acting or unable to act.
func _is_busy() -> bool:
	var player: Player = match_node.player
	var intent := player.intent
	return player.down or player.stealthed or player.is_stunned() or not player.is_on_floor() or player.is_casting() \
			or intent.move != Vector2.ZERO or intent.jump_held or intent.block or intent.attack \
			or _button_counts() != _presses


func _button_counts() -> Array:
	var intent: Intent = match_node.player.intent
	return [intent.jumps, intent.dashes, intent.swaps, intent.heals,
			intent.ability_presses.duplicate()]


func _all_beaten() -> bool:
	return _bands.all(func(band: Array) -> bool:
		return band.all(func(f: Fighter) -> bool: return f.down))


## How many bands of one kind have fallen to the last.
func _beaten(kind: String) -> int:
	var count := 0
	for i in _bands.size():
		if _kinds[i] == kind and _bands[i].all(func(f: Fighter) -> bool: return f.down):
			count += 1
	return count


## Where each of a patrol walks, relative to the point it is following.
func _offset(number: int) -> Vector2:
	return Vector2.from_angle(number * 2.4) * (0.8 + 0.3 * number)


## Moves a patrol's point along its loop; its members walk after it.
func _march(band: int, delta: float) -> void:
	var patrol: Dictionary = _patrols[band]
	var corner: Vector2 = patrol.route[patrol.next]
	patrol.at = patrol.at.move_toward(corner, PATROL_SPEED * delta)
	if patrol.at == corner:
		patrol.next = (patrol.next + 1) % patrol.route.size()
	for i in _bands[band].size():
		var at: Vector2 = patrol.at + _offset(i)
		_bands[band][i].home = Vector3(at.x, Arena.height_at(at.x, at.y), at.y)


func _walked_into(band: int) -> bool:
	var player: Fighter = match_node.player
	var spot: Vector2 = match_node.arena.ambushes[_ambushes[band]]
	return not player.down and not player.stealthed \
			and spot.distance_to(Vector2(player.position.x, player.position.z)) < AMBUSH_TRIGGER


## The hidden band steps out from the rocks, all round the player.
func _spring(band: int) -> void:
	_alerted[band] = true
	var player: Fighter = match_node.player
	var player_at := Vector2(player.position.x, player.position.z)
	var spot: Vector2 = match_node.arena.ambushes[_ambushes[band]]
	var places := []
	for rock: Vector2 in match_node.arena.ambush_rocks[_ambushes[band]]:
		var at := spot.move_toward(rock, AMBUSH_SPRING)
		if at.distance_to(player_at) > 4.0:  # never right on top of her
			places.append(at)
	places.shuffle()
	for i in _bands[band].size():
		var fighter: Fighter = _bands[band][i]
		var at: Vector2 = places[i % places.size()]
		_move(fighter, at)
		fighter.face(player.position)
		fighter.unaware = false
		fighter.set_dormant(false)
		Effects.show_ring(match_node, fighter.position, 1.5, Color(0.8, 0.15, 0.15))
	match_node.announce("Ambush!", 1.5)
	Sound.play_local("ambush")


func _check_chests() -> void:
	var player: Fighter = match_node.player
	if player.down:
		return
	for chest in _chests:
		var offset := chest.position - player.position
		if chest.empty or Vector2(offset.x, offset.z).length() > CHEST_REACH \
				or absf(offset.y) > 2.0:
			continue
		_loot(chest, player)


## Ingots and items are set aside in the match and kept only if it is won.
func _loot(chest: Chest, player: Fighter) -> void:
	var first := not chest.opened
	chest.open()
	match chest.contents:
		Chest.Contents.INGOTS:
			var rarity: int = Loot.roll().rarity  # as rare as a dropped item
			var number := randi_range(1, Chest.MAX_INGOTS)
			for i in number:
				match_node.spoils.ingots.append(rarity)
			match_node.notice("Chest: %d %s ingot%s" % [number, Loot.RARITIES[rarity].name,
					"" if number == 1 else "s"], Loot.RARITIES[rarity].colour)
			chest.clear()
		Chest.Contents.ITEM:
			var item := Loot.roll()
			match_node.spoils.items.append(item)
			match_node.notice("Chest: %s" % Loot.title(item), Loot.colour(item))
			chest.clear()
		Chest.Contents.RUNE:
			if player.restore_healing_charge():
				match_node.notice("Chest: Healing Rune", Color(0.4, 1.0, 0.5))
				chest.clear()
			elif first:
				match_node.notice("Healing Rune: your charges are full, so it stays here",
						Color(0.4, 1.0, 0.5))
	if first:
		Sound.play_local("chest")


func _notices(fighter: Fighter) -> bool:
	# Hurt or beaten: an attack from any range gives the player away.
	if fighter.down or fighter.health < fighter.stats.max_health:
		return true
	var player: Fighter = match_node.player
	if player.stealthed:
		return false
	var distance := fighter.position.distance_to(player.position)
	if distance < HEARING:
		return true
	if distance > SIGHT:
		return false
	var query := PhysicsRayQueryParameters3D.create(
			fighter.position + Vector3.UP, player.position + Vector3.UP, 1)
	return fighter.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The whole band wakes together.
func _alert(band: int) -> void:
	_alerted[band] = true
	for fighter: Fighter in _bands[band]:
		fighter.unaware = false
	match_node.announce("Patrol spotted you!" if _kinds[band] == "patrol"
			else "Enemies sighted!", 1.2)
	Sound.play_local("spotted")


## Which way the closest unbeaten band lies, as the player is facing.
func _direction_to_nearest() -> String:
	var player: Fighter = match_node.player
	var best := Vector3.ZERO
	var nearest := INF
	for band: Array in _bands:
		for fighter: Fighter in band:
			var offset := fighter.position - player.position
			if not fighter.down and offset.length() < nearest:
				nearest = offset.length()
				best = offset
	return _direction(best)


## Where an offset from the player points, as she is facing.
func _direction(offset: Vector3) -> String:
	var turn := wrapf(atan2(-offset.x, -offset.z) - match_node.player.facing_yaw, -PI, PI)
	if absf(turn) < PI / 4.0:
		return "ahead"
	if absf(turn) > PI * 3.0 / 4.0:
		return "behind you"
	return "to the left" if turn > 0.0 else "to the right"


func _move(fighter: Fighter, to: Vector2) -> void:
	fighter.position = Vector3(to.x, Arena.height_at(to.x, to.y), to.y)
	fighter.reset_physics_interpolation()
