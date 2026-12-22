class_name SimulatedFloor
extends RefCounted
## One floor played by a simple scripted knight, without a scene. Used by balance_sim.gd.
##
## Enemies, hazards, chests and potions spawn in the same order as Main. The knight spends
## action points through TurnManager (1-AP short moves, 2-AP free dashes, 1-AP discounted
## dashes when Dash is ready), swings when an enemy is in its melee arc, shoots in its cone
## (emitting noise with closed-door damping), opens chests it passes or faces, drinks held
## potions when hurt, and otherwise moves toward the nearest living enemy.

enum Result { CLEARED, DIED, TIMED_OUT }

const ENEMY_KINDS: Array[StringName] = [
	&"demon",
	&"swarm",
	&"ranged",
	&"diagonal",
	&"rush",
	&"elite",
	&"carrier",
	&"grenadier",
	&"slow_swipe",
	&"miniboss",
	&"currency_miniboss",
	&"boss",
]

const HAZARD_KINDS: Array[StringName] = [
	&"electric",
	&"fire",
	&"vacuum",
	&"spikes",
	&"acid",
]

var enemies: Array[DamageableEntity] = []
var chests: Array[TreasureChest] = []
var potions: Array[HealingPotion] = []
var has_potion := false
var potions_drunk := 0
var chests_opened := 0
var damage_taken := 0
var damage_by_enemy: Dictionary[StringName, int] = {}
var damage_by_hazard: Dictionary[StringName, int] = {}
var action_count := 0

var _data: FloorData
var _player: PlayerState
var _health: PlayerHealth
var _currency: RunCurrency
var _turns := TurnManager.new()
var _hazards := HazardField.new()
var _board := TelegraphBoard.new()
var _noise_bus := NoiseBus.new()
var _attacks: PlayerAttacks
var _movement: PlayerMovement
var _difficulty := 0


func _init(
	run_seed: int,
	floor_index: int,
	health: PlayerHealth,
	upgrades: RunUpgrades,
	currency: RunCurrency,
	dash: DashAbility = DashAbility.new(),
	difficulty: int = 0,
	starting_potion: bool = false
) -> void:
	for kind in ENEMY_KINDS:
		damage_by_enemy[kind] = 0
	for kind in HAZARD_KINDS:
		damage_by_hazard[kind] = 0
	_turns.dash = dash
	_health = health
	_currency = currency
	_difficulty = CombatConfig.difficulty_for_streak(difficulty)
	has_potion = starting_potion
	_data = FloorGenerator.generate(run_seed, floor_index)
	_noise_bus.grid = _data.grid
	_data.grid.door_broken.connect(_on_door_broken)
	_player = PlayerState.new(_data.start_cell)
	_attacks = PlayerAttacks.new(_data.grid, _player, _turns)
	_attacks.set_upgrades(upgrades)
	_attacks.noise_emitted.connect(_noise_bus.emit_noise)
	_movement = PlayerMovement.new(_data.grid, _player, _turns, _on_move_step)
	_turns.player_acted.connect(_on_player_acted)
	_turns.turn_ended.connect(_advance_hazards)
	_health.died.connect(_on_player_died)
	_spawn_enemies(run_seed, floor_index)
	var demo := DemonstrationDemon.place(_data, run_seed, floor_index, enemies)
	_place_floor_hazards(run_seed, floor_index, demo)
	var guard := MinibossSpawner.currency_guard(_data, _player, _board, enemies, _hazards.hazards)
	if guard != null:
		_register(guard, RewardConfig.Tier.MINIBOSS)
	chests = ChestPlacer.place(_data, run_seed, floor_index, enemies, demo, _hazards.hazards)
	potions = PotionPlacer.place(_data, run_seed, floor_index, enemies, demo, _hazards.hazards, chests)
	var taken := DiagonalShooter.floor_start_taken(
		_player.cell, enemies, demo, _hazards.hazards, chests, potions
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


## Runs a single knight action (spending 0, 1 or 2 AP). Exposed for targeted AP tests.
func step_action() -> void:
	if _health.is_alive() and enemies.any(_is_alive):
		_take_knight_turn()


func turns_taken() -> int:
	return _turns.get_turn()


func action_points() -> int:
	return _turns.action_points


func noise_bus() -> NoiseBus:
	return _noise_bus


func hazards() -> HazardField:
	return _hazards


static func enemy_kind(enemy: DamageableEntity) -> StringName:
	if enemy is SlowSwipe:
		return &"slow_swipe"
	if enemy is Elite:
		return &"elite"
	if enemy is Carrier:
		return &"carrier"
	if enemy is BasicDemon:
		return &"demon"
	if enemy is SwarmUnit:
		return &"swarm"
	if enemy is RushCrawler:
		return &"rush"
	if enemy is DiagonalShooter:
		return &"diagonal"
	if enemy is RangedUnit:
		return &"ranged"
	if enemy is Grenadier:
		return &"grenadier"
	if enemy is Miniboss:
		return &"currency_miniboss" if enemy.guards_currency else &"miniboss"
	if enemy is FinalBoss:
		return &"boss"
	return &"demon"


static func hazard_kind(hazard: Hazard) -> StringName:
	if hazard is ElectricFloor:
		return &"electric"
	if hazard is FireVent:
		return &"fire"
	if hazard is VacuumBreach:
		return &"vacuum"
	if hazard is SpikeTrap:
		return &"spikes"
	if hazard is AcidPool:
		return &"acid"
	if hazard is BossHazard:
		return &"fire"
	return &"electric"


func _spawn_enemies(run_seed: int, floor_index: int) -> void:
	for enemy in EnemySpawner.initial_roster(
		_data, run_seed, floor_index, _player, _board, _difficulty
	):
		if enemy is Miniboss:
			_register(enemy, RewardConfig.Tier.MINIBOSS)
		elif enemy is FinalBoss:
			_register(enemy, RewardConfig.Tier.BOSS)
		elif enemy is Elite:
			_register(enemy, RewardConfig.Tier.ELITE)
		else:
			_register(enemy)


func _place_floor_hazards(
	run_seed: int, floor_index: int, demo: DemonstrationDemon
) -> void:
	var occupied := HazardPlacer.floor_start_occupied(enemies, demo)
	var strips := HazardPlacer.place(_data, run_seed, floor_index, occupied)
	var vents := HazardPlacer.place_fire_vents(_data, run_seed, floor_index, occupied, strips)
	var breaches := HazardPlacer.place_breaches(_data, run_seed, floor_index, occupied, strips, vents)
	var spikes := HazardPlacer.place_spikes(
		_data, run_seed, floor_index, occupied, strips, vents, breaches
	)
	for strip in strips:
		_hazards.add(strip)
	for vent in vents:
		_hazards.add(vent)
	for breach in breaches:
		_hazards.add(breach)
	for spike in spikes:
		spike.update_occupant(_player, enemies)
		_hazards.add(spike)


func _on_door_broken(target: Vector2i) -> void:
	_noise_bus.emit_noise(target, CombatConfig.DOOR_BREAK_NOISE)


func _on_move_step(entered_cell: Vector2i) -> bool:
	_try_pickup_potion()
	_hazards.resolve_player_step(_player, enemies, _on_hazard_hit, _health.is_alive)
	if not _health.is_alive():
		return false
	if _player.cell != entered_cell:
		_try_pickup_potion()
		return false
	return true


func _on_player_acted(action: TurnAction) -> void:
	action_count += 1
	if action.type == TurnAction.Type.MOVE:
		_try_pickup_potion()
	if _turns.action_points == 0:
		AggroSpread.spread(enemies, _data.grid, _player.cell)


func _advance_hazards(_turn: int) -> void:
	var before := _player.cell
	_hazards.advance(_player, enemies, _on_hazard_hit)
	if _health.is_alive() and _player.cell != before:
		_try_pickup_potion()


func _leave_acid(source: WeakRef) -> void:
	var carrier := source.get_ref() as Carrier
	if carrier != null:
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


func _on_boss_lane_hazard(cells: Array[Vector2i], hit_player: bool) -> void:
	_add_boss_hazard(cells, BossHazard.Kind.BOSS_LANE, hit_player)


func _on_warden_vent(cells: Array[Vector2i]) -> void:
	_add_boss_hazard(cells, BossHazard.Kind.WARDEN_VENT, false)


func _add_boss_hazard(
	cells: Array[Vector2i], kind: BossHazard.Kind, skip_player_hit_this_turn: bool
) -> void:
	if cells.is_empty():
		return
	for existing: Hazard in _hazards.hazards.duplicate():
		if existing is BossHazard and existing.kind == kind:
			for tile in cells:
				existing.cells.erase(tile)
			if existing.cells.is_empty():
				_hazards.hazards.erase(existing)
	var hazard := BossHazard.new(cells, kind, -1, true)
	_hazards.add(hazard)
	if skip_player_hit_this_turn and cells.has(_player.cell):
		_hazards.mark_step_hit(hazard, _player.cell)


func _register(
	enemy: DamageableEntity, tier: RewardConfig.Tier = RewardConfig.Tier.NORMAL
) -> void:
	enemies.append(enemy)
	enemy.call(&"register_with", _turns)
	_attacks.add_target(enemy)
	_noise_bus.register_listener(enemy)
	_currency.watch(enemy, tier)
	enemy.died.connect(_on_enemy_died.bind(enemy))
	if enemy is Carrier:
		enemy.died.connect(_leave_acid.bind(weakref(enemy)))
	elif enemy is Grenadier:
		enemy.acid_spawned.connect(_add_acid_pools)
	elif enemy is FinalBoss:
		enemy.lane_hazard_spawned.connect(_on_boss_lane_hazard)
	elif enemy is Miniboss and not enemy.guards_currency:
		enemy.vent_triggered.connect(_on_warden_vent)
	if (
		enemy is Elite
		or enemy is Carrier
		or enemy is RangedUnit
		or enemy is Grenadier
		or enemy is Miniboss
		or enemy is FinalBoss
	):
		enemy.attack.hit_player.connect(_on_enemy_telegraph_hit.bind(enemy))
	else:
		enemy.connect(&"attacked_player", _on_enemy_attacked)


func _on_enemy_died(enemy: DamageableEntity) -> void:
	_attacks.remove_target(enemy)
	_noise_bus.unregister_listener(enemy)


func _try_pickup_potion() -> bool:
	if has_potion or not _health.is_alive():
		return false
	for index in potions.size():
		if potions[index].cell == _player.cell:
			potions.remove_at(index)
			has_potion = true
			return true
	return false


func _take_knight_turn() -> void:
	if (
		has_potion
		and not _turns.attacked_this_turn
		and _health.half_hearts <= _health.max_half_hearts - CombatConfig.POTION_HEAL_HALF_HEARTS
	):
		has_potion = false
		_health.heal(CombatConfig.POTION_HEAL_HALF_HEARTS)
		potions_drunk += 1
		_turns.submit_action(TurnAction.interact({"potion": true}))
		return
	if not _turns.attacked_this_turn:
		for chest in chests:
			if chest.can_open(_player.cell, _player.facing) and chest.open():
				_currency.add(RewardConfig.CHEST_KILL_CURRENCY)
				chests_opened += 1
				_turns.submit_action(TurnAction.interact({"chest": chest.cell}))
				return
	if not _turns.attacked_this_turn and _attacks.get_melee_cells().any(_has_living_enemy):
		_attacks.try_melee()
		return
	if not _turns.attacked_this_turn:
		var target := _first_enemy_in_cone()
		if target != null and _attacks.try_ranged_at(target.cell):
			return
	var path := _path_toward_nearest_enemy()
	var dash_steps := mini(path.size() - 1, CombatConfig.PLAYER_DASH_RANGE)
	if (
		dash_steps > CombatConfig.PLAYER_SHORT_MOVE_RANGE
		and (_turns.action_points >= CombatConfig.PLAYER_ACTION_POINTS or _turns.dash.ready(_turns.upgrades))
	):
		if _movement.try_move_to(path[dash_steps - 1]):
			return
	if path.size() > CombatConfig.PLAYER_SHORT_MOVE_RANGE:
		if _movement.try_move_to(path[CombatConfig.PLAYER_SHORT_MOVE_RANGE - 1]):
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
				_noise_bus.emit_noise(next_cell, CombatConfig.DOOR_TOGGLE_NOISE)
				_turns.submit_action(TurnAction.interact({"door": next_cell, "open": true}))
				return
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
	enemy: DamageableEntity, damage: int, from_cell: Vector2i, _from_direction: Facing.Dir
) -> void:
	_record_enemy_hit(enemy, damage, from_cell)


func _on_enemy_telegraph_hit(
	damage: int, from_cell: Vector2i, enemy: DamageableEntity
) -> void:
	_record_enemy_hit(enemy, damage, from_cell)


func _record_enemy_hit(enemy: DamageableEntity, damage: int, from_cell: Vector2i) -> void:
	var lost := _health.take_hit(damage, from_cell, _player)
	if lost <= 0:
		return
	damage_taken += lost
	var kind := enemy_kind(enemy)
	damage_by_enemy[kind] = int(damage_by_enemy.get(kind, 0)) + lost


func _on_hazard_hit(damage: int, from_cell: Vector2i) -> void:
	var hazard := _hazards.active_hazard
	var lost := _health.take_hit(damage, from_cell, _player)
	if lost <= 0:
		return
	damage_taken += lost
	var kind := hazard_kind(hazard)
	damage_by_hazard[kind] = int(damage_by_hazard.get(kind, 0)) + lost


## Like Main, stops the enemies that haven't acted yet this turn.
func _on_player_died() -> void:
	for enemy in enemies:
		_turns.unregister_actor(enemy)
