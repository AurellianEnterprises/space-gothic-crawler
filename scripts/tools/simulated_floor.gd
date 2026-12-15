class_name SimulatedFloor
extends RefCounted
## One floor played by a simple scripted knight, without a scene. Used by balance_sim.gd.
##
## Enemies are spawned in the same order as Main spawns them. The knight swings when an enemy
## is in its melee arc, shoots when one is straight ahead, and otherwise steps toward the
## nearest one. It never dodges, retreats, sanctifies or uses its utility ability, and the
## elevator is ordinary floor.

enum Result { CLEARED, DIED, TIMED_OUT }

var enemies: Array[DamageableEntity] = []

var _data: FloorData
var _player: PlayerState
var _health: PlayerHealth
var _currency: RunCurrency
var _turns := TurnManager.new()
var _board := TelegraphBoard.new()
var _attacks: PlayerAttacks
var _movement: PlayerMovement


func _init(
	run_seed: int,
	floor_index: int,
	health: PlayerHealth,
	upgrades: RunUpgrades,
	currency: RunCurrency
) -> void:
	_health = health
	_currency = currency
	_data = FloorGenerator.generate(run_seed, floor_index)
	_player = PlayerState.new(_data.start_cell)
	_attacks = PlayerAttacks.new(_data.grid, _player, _turns)
	_attacks.set_upgrades(upgrades)
	_movement = PlayerMovement.new(_data.grid, _player, _turns)
	_health.died.connect(_on_player_died)
	_spawn_enemies(run_seed, floor_index)
	DemonstrationDemon.place(_data, run_seed, floor_index, enemies)


## Plays until every enemy is dead, the knight dies, or max_turns have passed.
func play(max_turns: int) -> Result:
	while true:
		if not _health.is_alive():
			return Result.DIED
		if not enemies.any(_is_alive):
			return Result.CLEARED
		if _turns.get_turn() >= max_turns:
			return Result.TIMED_OUT
		_take_knight_turn()
	return Result.TIMED_OUT


func turns_taken() -> int:
	return _turns.get_turn()


## Same order as Main._spawn_enemies, because each spawner avoids the cells already taken.
func _spawn_enemies(run_seed: int, floor_index: int) -> void:
	var occupied: Array[Vector2i] = []
	for demon in EnemySpawner.spawn_basic_demons(_data, run_seed, floor_index, _player, _turns):
		occupied.append(demon.cell)
		_register(demon)
	for unit in SwarmSpawner.spawn_swarm_groups(
		_data, run_seed, floor_index, _player, _turns, occupied
	):
		occupied.append(unit.cell)
		_register(unit)
	for cell in RangedUnitSpawner.choose_spawn_cells(_data, run_seed, floor_index, occupied):
		occupied.append(cell)
		_register(RangedUnit.new(cell, _data.grid, _player, _board))
	var warden_cell := MinibossSpawner.choose_spawn_cell(_data, run_seed, floor_index, occupied)
	if warden_cell != MinibossSpawner.NO_CELL:
		occupied.append(warden_cell)
		_register(
			Miniboss.new(warden_cell, _data.grid, _player, _board, _data.upgrade_table_room),
			RewardConfig.Tier.MINIBOSS
		)
	for crawler in RushCrawlerSpawner.spawn_pack(
		_data, run_seed, floor_index, _player, _board, _turns, occupied
	):
		occupied.append(crawler.cell)
		_register(crawler)


func _register(
	enemy: DamageableEntity, tier: RewardConfig.Tier = RewardConfig.Tier.NORMAL
) -> void:
	enemies.append(enemy)
	enemy.call(&"register_with", _turns)
	_attacks.add_target(enemy)
	_currency.watch(enemy, tier)
	if enemy is RangedUnit or enemy is Miniboss:
		enemy.attack.hit_player.connect(_on_hit)
	else:
		enemy.connect(&"attacked_player", _on_enemy_attacked)


func _take_knight_turn() -> void:
	if _attacks.get_melee_cells().any(_has_living_enemy):
		_attacks.try_melee()
		return
	if _is_enemy_straight_ahead():
		_attacks.try_ranged()
		return
	var step := _step_toward_nearest_enemy()
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == step:
			# A move fails when the enemy is right there beside or behind the knight.
			if _movement.try_move(dir) or _movement.try_turn(dir):
				return
	_turns.submit_action(TurnAction.wait())


func _is_enemy_straight_ahead() -> bool:
	var probe := Facing.cell_front(_player.cell, _player.facing)
	while _data.grid.is_open(probe):
		if _has_living_enemy(probe):
			return true
		probe = Facing.cell_front(probe, _player.facing)
	return false


## First step of a shortest path to the nearest living enemy, or zero if none can be reached.
func _step_toward_nearest_enemy() -> Vector2i:
	var goals: Dictionary[Vector2i, bool] = {}
	for enemy in enemies:
		if enemy.is_alive():
			goals[enemy.cell] = true
	var origin := _player.cell
	var queue: Array[Vector2i] = [origin]
	var first: Dictionary[Vector2i, Vector2i] = {origin: origin}
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		for neighbor in _data.grid.get_walkable_neighbors(current):
			if first.has(neighbor):
				continue
			first[neighbor] = neighbor if current == origin else first[current]
			if goals.has(neighbor):
				return first[neighbor] - origin
			queue.append(neighbor)
	return Vector2i.ZERO


func _has_living_enemy(cell: Vector2i) -> bool:
	for enemy in enemies:
		if enemy.cell == cell and enemy.is_alive():
			return true
	return false


func _is_alive(enemy: DamageableEntity) -> bool:
	return enemy.is_alive()


func _on_enemy_attacked(
	_enemy: DamageableEntity, damage: int, from_cell: Vector2i, _from_direction: Facing.Dir
) -> void:
	_on_hit(damage, from_cell)


func _on_hit(damage: int, from_cell: Vector2i) -> void:
	_health.take_hit(damage, from_cell, _player)


## Like Main, stops the enemies that haven't acted yet this turn.
func _on_player_died() -> void:
	for enemy in enemies:
		_turns.unregister_actor(enemy)
