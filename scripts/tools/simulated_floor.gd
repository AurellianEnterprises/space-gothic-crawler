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
var _hazards := HazardField.new()
var _board := TelegraphBoard.new()
var _attacks: PlayerAttacks
var _movement: PlayerMovement


func _init(
	run_seed: int,
	floor_index: int,
	health: PlayerHealth,
	upgrades: RunUpgrades,
	currency: RunCurrency,
	dash: DashAbility = DashAbility.new()
) -> void:
	_turns.dash = dash
	_health = health
	_currency = currency
	_data = FloorGenerator.generate(run_seed, floor_index)
	_player = PlayerState.new(_data.start_cell)
	_attacks = PlayerAttacks.new(_data.grid, _player, _turns)
	_attacks.set_upgrades(upgrades)
	_movement = PlayerMovement.new(_data.grid, _player, _turns)
	_health.died.connect(_on_player_died)
	_spawn_enemies(run_seed, floor_index)
	var demo := DemonstrationDemon.place(_data, run_seed, floor_index, enemies)
	var needs_diagonal := floor_index >= CombatConfig.DIAGONAL_SHOOTER_FIRST_FLOOR
	if _data.currency_room.has_area() or needs_diagonal:
		# Reserve the same cells as Main without changing simulated hazards.
		var occupied := HazardPlacer.floor_start_occupied(enemies, demo)
		var strips := HazardPlacer.place(_data, run_seed, floor_index, occupied)
		var vents := HazardPlacer.place_fire_vents(_data, run_seed, floor_index, occupied, strips)
		var breaches := HazardPlacer.place_breaches(_data, run_seed, floor_index, occupied, strips, vents)
		var reserved: Array = []
		reserved.append_array(strips)
		reserved.append_array(vents)
		reserved.append_array(breaches)
		reserved.append_array(HazardPlacer.place_spikes(
			_data, run_seed, floor_index, occupied, strips, vents, breaches
		))
		var guard := MinibossSpawner.currency_guard(_data, _player, _board, enemies, reserved)
		if guard != null:
			_register(guard, RewardConfig.Tier.MINIBOSS)
		if needs_diagonal:
			var chests := ChestPlacer.place(_data, run_seed, floor_index, enemies, demo, reserved)
			var potions := PotionPlacer.place(_data, run_seed, floor_index, enemies, demo, reserved, chests)
			var taken := DiagonalShooter.floor_start_taken(
				_player.cell, enemies, demo, reserved, chests, potions
			)
			var shooter := DiagonalShooter.spawn(_data, run_seed, floor_index, _player, _board, taken)
			if shooter != null:
				_register(shooter)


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


func _spawn_enemies(run_seed: int, floor_index: int) -> void:
	_turns.turn_ended.connect(_advance_hazards)
	for enemy in EnemySpawner.initial_roster(_data, run_seed, floor_index, _player, _board):
		if enemy is Miniboss:
			_register(enemy, RewardConfig.Tier.MINIBOSS)
		elif enemy is FinalBoss:
			_register(enemy, RewardConfig.Tier.BOSS)
		elif enemy is Elite:
			_register(enemy, RewardConfig.Tier.ELITE)
		else:
			_register(enemy)


func _advance_hazards(_turn: int) -> void:
	_hazards.advance(_player, enemies, _on_hit)


func _leave_acid(source: WeakRef) -> void:
	var carrier := source.get_ref() as Carrier
	_add_acid_pool(carrier.cell)


func _add_acid_pools(cells: Array[Vector2i]) -> void:
	for tile in cells:
		_add_acid_pool(tile)


func _add_acid_pool(tile: Vector2i) -> void:
	for hazard: Hazard in _hazards.hazards:
		if hazard is AcidPool and hazard.cells[0] == tile:
			hazard.remaining = maxi(hazard.remaining, CombatConfig.ACID_TURNS)
			return
	_hazards.add(AcidPool.new(tile))


func _register(
	enemy: DamageableEntity, tier: RewardConfig.Tier = RewardConfig.Tier.NORMAL
) -> void:
	enemies.append(enemy)
	enemy.call(&"register_with", _turns)
	_attacks.add_target(enemy)
	_currency.watch(enemy, tier)
	if enemy is Carrier:
		enemy.died.connect(_leave_acid.bind(weakref(enemy)))
	elif enemy is Grenadier:
		enemy.acid_spawned.connect(_add_acid_pools)
	if (
		enemy is Elite
		or enemy is Carrier
		or enemy is RangedUnit
		or enemy is Grenadier
		or enemy is Miniboss
		or enemy is FinalBoss
	):
		enemy.attack.hit_player.connect(_on_hit)
	else:
		enemy.connect(&"attacked_player", _on_enemy_attacked)


func _take_knight_turn() -> void:
	if not _turns.attacked_this_turn and _attacks.get_melee_cells().any(_has_living_enemy):
		_attacks.try_melee()
		return
	if not _turns.attacked_this_turn:
		var target := _first_enemy_in_cone()
		if target != null and _attacks.try_ranged_at(target.cell):
			return
	var path := _path_toward_nearest_enemy()
	if _turns.dash.ready(_turns.upgrades) and path.size() > CombatConfig.PLAYER_DASH_RANGE:
		var target := path[CombatConfig.PLAYER_DASH_RANGE - 1]
		if _movement.try_move_to(target):
			return
	var step := Vector2i.ZERO if path.is_empty() else path[0] - _player.cell
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == step:
			var next_cell := _player.cell + step
			if _data.grid.get_cell(next_cell) == GridMapData.Cell.DOOR_CLOSED:
				if _player.facing != dir:
					_movement.try_turn(dir)
					return
				if _turns.attacked_this_turn:
					break
				_data.grid.set_cell(next_cell, GridMapData.Cell.DOOR_OPEN)
				_turns.submit_action(TurnAction.interact({"door": next_cell, "open": true}))
			# A move fails when the enemy is right there beside or behind the knight.
			if _movement.try_move(dir) or _movement.try_turn(dir):
				return
	if _turns.attacked_this_turn:
		_movement.try_turn(Facing.turned_right(_player.facing))
	else:
		_turns.submit_action(TurnAction.wait())


func _first_enemy_in_cone() -> DamageableEntity:
	var cone := _attacks.get_ranged_cone_cells()
	if cone.is_empty():
		return null
	for cell in cone:
		for enemy in enemies:
			if enemy.is_alive() and enemy.cell == cell:
				return enemy
	return null


## Shortest route including the enemy cell, or empty if unreachable.
func _path_toward_nearest_enemy() -> Array[Vector2i]:
	var goals: Dictionary[Vector2i, bool] = {}
	for enemy in enemies:
		if enemy.is_alive():
			goals[enemy.cell] = true
	var origin := _player.cell
	var queue: Array[Vector2i] = [origin]
	var parent: Dictionary[Vector2i, Vector2i] = {origin: origin}
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		for neighbor in _data.grid.get_neighbors(current):
			var type := _data.grid.get_cell(neighbor)
			if type == GridMapData.Cell.WALL or neighbor == _data.grid.movement_blocker:
				continue
			if parent.has(neighbor):
				continue
			parent[neighbor] = current
			if goals.has(neighbor):
				var path: Array[Vector2i] = []
				var cursor := neighbor
				while cursor != origin:
					path.append(cursor)
					cursor = parent[cursor]
				path.reverse()
				return path
			queue.append(neighbor)
	return []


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
