extends Node
## Runs an exploration battle: bands of enemies wait at camps across open country
## and notice the player only when she comes near, is seen or attacks them.

const Arena := preload("res://scripts/arena.gd")
const Fighter := preload("res://scripts/fighter.gd")
const Sound := preload("res://scripts/sound.gd")
const Chest := preload("res://scripts/chest.gd")
const Loot := preload("res://scripts/fortress/loot.gd")

const SIGHT := 18.0        # noticed from here with a clear view
const HEARING := 6.0       # noticed from here regardless
const HINT_AFTER := 30.0   # seconds without a foe before a direction is given
const CHEST_REACH := 1.8   # walking this close opens a chest

var match_node: Node3D  # match.gd

var _camps: Array = []        # of Array[Fighter]
var _alerted: Array[bool] = []
var _quiet := 0.0
var _chests: Array[Chest] = []


## Puts the player at the way in and each band around its fire.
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

	for i in entries.size():
		if not entries[i].has("group"):
			continue
		var group: int = entries[i].group
		while _camps.size() <= group:
			_camps.append([])
			_alerted.append(false)
		var fighter: Fighter = match_node.fighters[i]
		var number: int = _camps[group].size()
		var around: Vector2 = wilds.camps[group] \
				+ Vector2.from_angle(number * 2.4) * (1.8 + 0.35 * number)
		_move(fighter, around)
		fighter.home = fighter.position
		fighter.facing_yaw = randf() * TAU
		fighter.unaware = true
		_camps[group].append(fighter)

	for spot: Vector2 in wilds.chest_spots:
		var chest := Chest.new()
		chest.position = Vector3(spot.x, Arena.height_at(spot.x, spot.y), spot.y)
		chest.rotation.y = atan2(wilds.start.x - spot.x, wilds.start.y - spot.y)
		match_node.add_child(chest)
		_chests.append(chest)


func status() -> String:
	var cleared := _camps.filter(func(camp: Array) -> bool:
		return camp.all(func(f: Fighter) -> bool: return f.down)).size()
	var text := "Camps cleared: %d of %d" % [cleared, _camps.size()]
	if _quiet >= HINT_AFTER:
		text += "\nTracks lead %s" % _direction_to_nearest()
	return text


func _physics_process(delta: float) -> void:
	if match_node.over:
		return
	_check_chests()
	var fighting := false
	for i in _camps.size():
		if not _alerted[i] and _camps[i].any(_notices):
			_alert(i)
		if _alerted[i] and _camps[i].any(func(f: Fighter) -> bool: return not f.down):
			fighting = true
	_quiet = 0.0 if fighting else _quiet + delta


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
		Sound.play_local("horn", 2.0)


func _notices(fighter: Fighter) -> bool:
	# Hurt or beaten: an attack from any range gives the player away.
	if fighter.down or fighter.health < fighter.stats.max_health:
		return true
	var player: Fighter = match_node.player
	var distance := fighter.position.distance_to(player.position)
	if distance < HEARING:
		return true
	if distance > SIGHT:
		return false
	var query := PhysicsRayQueryParameters3D.create(
			fighter.position + Vector3.UP, player.position + Vector3.UP, 1)
	return fighter.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The whole band wakes together.
func _alert(camp: int) -> void:
	_alerted[camp] = true
	for fighter: Fighter in _camps[camp]:
		fighter.unaware = false
	match_node.announce("Enemies sighted!", 1.2)
	Sound.play_local("horn", 1.3)


## Which way the closest unbeaten camp lies, as the player is facing.
func _direction_to_nearest() -> String:
	var player: Fighter = match_node.player
	var best := Vector3.ZERO
	var nearest := INF
	for camp: Array in _camps:
		for fighter: Fighter in camp:
			var offset := fighter.position - player.position
			if not fighter.down and offset.length() < nearest:
				nearest = offset.length()
				best = offset
	var turn := wrapf(atan2(-best.x, -best.z) - player.facing_yaw, -PI, PI)
	if absf(turn) < PI / 4.0:
		return "ahead"
	if absf(turn) > PI * 3.0 / 4.0:
		return "behind you"
	return "to the left" if turn > 0.0 else "to the right"


func _move(fighter: Fighter, to: Vector2) -> void:
	fighter.position = Vector3(to.x, Arena.height_at(to.x, to.y), to.y)
	fighter.reset_physics_interpolation()
