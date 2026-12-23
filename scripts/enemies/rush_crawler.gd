class_name RushCrawler
extends DamageableEntity
## Low-health pack enemy that lines up at a 2-tile gap, pauses to telegraph, then jumps.
##
## Starts asleep and wakes on clear line of sight (reusing BasicDemon's rule).
## Once awake, takes one action per turn:
## 1. Cardinally adjacent to the knight: attack normally (cancelling any pause).
## 2. Paused from last turn: jump to the 2nd gap tile and hit if the knight is still on
##    the remembered tile; if another enemy occupies the landing tile, stay paused.
## 3. Lined up with exactly RUSH_JUMP_GAP empty walkable tiles between it and the knight:
##    stop, pause for one turn, and mark those tiles plus the knight's tile red.
## 4. Otherwise: step one cell along a shortest path toward a rule-1 or rule-3 tile, then
##    apply rule 1 or rule 3 from the new tile in the same turn (#240).

signal woke_up(crawler: RushCrawler)
signal moved(crawler: RushCrawler, from_cell: Vector2i, to_cell: Vector2i)
signal attacked_player(
	crawler: RushCrawler,
	damage_half_hearts: int,
	from_cell: Vector2i,
	from_direction: Facing.Dir
)

const _NO_CELL := Vector2i(-1, -1)

var facing: Facing.Dir = Facing.Dir.SOUTH
var awake: bool = false
var paused: bool = false

var _grid: GridMapData
var _player: PlayerState
var _board: TelegraphBoard
var _turns_ref: WeakRef
var _interrupted: bool = false

var _pause_origin: Vector2i = _NO_CELL
var _jump_dir: Facing.Dir = Facing.Dir.SOUTH
var _jump_landing_cell: Vector2i = _NO_CELL
var _jump_target_cell: Vector2i = _NO_CELL


func _init(
	start_cell: Vector2i,
	grid: GridMapData,
	player: PlayerState,
	board: TelegraphBoard,
	turns: TurnManager = null,
	starting_hp: int = CombatConfig.RUSH_CRAWLER_HP,
	start_facing: Facing.Dir = Facing.Dir.SOUTH
) -> void:
	super(start_cell, starting_hp)
	_grid = grid
	_player = player
	_board = board
	facing = start_facing
	if turns != null:
		_turns_ref = weakref(turns)
	died.connect(_on_died)


func register_with(turns: TurnManager) -> bool:
	if turns == null:
		return false
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


func blocks_cell(target_cell: Vector2i) -> bool:
	return is_alive() and cell == target_cell


## AggroSpread hook: an ally that sees the knight alerted us; pursue as if we saw it.
func alert_from_ally() -> void:
	if is_alive() and not awake:
		awake = true
		woke_up.emit(self)


func on_shoved() -> void:
	_interrupted = not awake
	if paused:
		cancel_pause()
		if CombatConfig.SHOVE_CANCELS_WARNING:
			_interrupted = true


func cancel_pause() -> void:
	paused = false
	_pause_origin = _NO_CELL
	_jump_landing_cell = _NO_CELL
	_jump_target_cell = _NO_CELL
	if _board != null:
		_board.remove(get_instance_id())


func jump_landing_cell() -> Vector2i:
	return _jump_landing_cell


func jump_target_cell() -> Vector2i:
	return _jump_target_cell


func take_turn(_turn: int) -> void:
	if _interrupted:
		_interrupted = false
		return
	if not is_alive() or _grid == null or _player == null:
		return

	# Any external movement before the jump cancels the remembered line.
	if paused and cell != _pause_origin:
		cancel_pause()

	if not awake:
		if not BasicDemon.has_line_of_sight(_grid, cell, _player.cell):
			return
		awake = true
		woke_up.emit(self)

	# 1. Cardinally adjacent at start of turn: attack normally, no jump.
	if _try_attack():
		return

	# 2. If paused last turn, execute the remembered jump.
	if paused:
		_resolve_jump()
		return

	# 3. Jump setup: straight line with exactly RUSH_JUMP_GAP empty walkable tiles between.
	if _try_begin_pause():
		return

	# 4. A crate on the straight line to the knight is bashed instead (#272).
	var crate := CrateBashing.crate_toward(_grid, cell, _player.cell)
	if crate != cell:
		facing = _dir_from_offset(crate - cell)
		CrateBashing.bash(_grid, crate, CombatConfig.RUSH_CRAWLER_DAMAGE_HALF_HEARTS)
		return

	# 5. Otherwise step one cell toward a tile where rule 1 or rule 3 can apply.
	var next_cell := _find_next_step()
	if next_cell == cell:
		return
	var from_cell := cell
	facing = _dir_from_offset(next_cell - from_cell)
	if DoorBreaking.try_break(_grid, next_cell):
		return
	cell = next_cell
	moved.emit(self, from_cell, cell)
	# Move, then act (#240): from the new tile, attack or start the jump setup.
	if is_alive() and not _try_attack():
		_try_begin_pause()


## Attacks the knight if it is cardinally adjacent (cancelling any pause).
## Returns true if it attacked.
func _try_attack() -> bool:
	for dir: Facing.Dir in Facing.Dir.values():
		if cell + Facing.offset(dir) == _player.cell:
			if paused:
				cancel_pause()
			facing = dir
			attacked_player.emit(
				self,
				CombatConfig.RUSH_CRAWLER_DAMAGE_HALF_HEARTS,
				cell,
				Facing.opposite(dir)
			)
			return true
	return false


## Starts the crouch and jump warning when lined up. Returns true if it did.
func _try_begin_pause() -> bool:
	var setup_dir := _find_jump_setup_dir()
	if setup_dir == -1:
		return false
	_begin_pause(setup_dir as Facing.Dir)
	return true


func _resolve_jump() -> void:
	# If another enemy occupies the landing tile, stay paused and keep the red telegraph.
	if _is_occupied_by_other_actor(_jump_landing_cell):
		return
	# Never enter the knight's cell or a non-walkable tile.
	if _jump_landing_cell == _player.cell or not _grid.is_walkable(_jump_landing_cell):
		cancel_pause()
		return

	var from_cell := cell
	var landing := _jump_landing_cell
	var target := _jump_target_cell
	var dir := _jump_dir
	cancel_pause()
	facing = dir
	cell = landing
	moved.emit(self, from_cell, cell)
	if _player.cell == target:
		attacked_player.emit(
			self,
			CombatConfig.RUSH_CRAWLER_DAMAGE_HALF_HEARTS,
			cell,
			Facing.opposite(dir)
		)


func _find_jump_setup_dir() -> int:
	var delta := _player.cell - cell
	if delta.x != 0 and delta.y != 0:
		return -1
	var distance := absi(delta.x) + absi(delta.y)
	if distance != CombatConfig.RUSH_JUMP_GAP + 1:
		return -1
	var step := delta.sign()
	for i in range(1, CombatConfig.RUSH_JUMP_GAP + 1):
		var tile := cell + step * i
		if not _grid.is_walkable(tile) or _is_occupied_by_other_actor(tile):
			return -1
	return _dir_from_offset(step)


func _begin_pause(dir: Facing.Dir) -> void:
	var step := Facing.offset(dir)
	var cells: Array[Vector2i] = []
	for i in range(1, CombatConfig.RUSH_JUMP_GAP + 2):
		cells.append(cell + step * i)
	facing = dir
	paused = true
	_pause_origin = cell
	_jump_dir = dir
	_jump_landing_cell = cell + step * CombatConfig.RUSH_JUMP_GAP
	_jump_target_cell = cell + step * (CombatConfig.RUSH_JUMP_GAP + 1)
	if _board != null:
		_board.add(get_instance_id(), cells)


func _setup_goals(check_actors: bool) -> Dictionary[Vector2i, bool]:
	var goals: Dictionary[Vector2i, bool] = {}
	for dir: Facing.Dir in Facing.Dir.values():
		var step := Facing.offset(dir)
		var adj := _player.cell + step
		if DoorBreaking.can_enter(_grid, adj) and (not check_actors or not _is_occupied_by_other_actor(adj)):
			goals[adj] = true
		var gap_clear := true
		for i in range(1, CombatConfig.RUSH_JUMP_GAP + 1):
			var mid := _player.cell + step * i
			if not _grid.is_walkable(mid) or (check_actors and _is_occupied_by_other_actor(mid)):
				gap_clear = false
				break
		if gap_clear:
			var setup := _player.cell + step * (CombatConfig.RUSH_JUMP_GAP + 1)
			if _grid.is_walkable(setup) and (not check_actors or not _is_occupied_by_other_actor(setup)):
				goals[setup] = true
	goals.erase(cell)
	return goals


func _find_next_step() -> Vector2i:
	var step := _bfs_next_step(_setup_goals(true), true, true)
	if step == cell:
		step = _bfs_next_step(_setup_goals(false), false, true)
	if step == cell:
		step = _bfs_next_step(_setup_goals(true), true, false)
	if step == cell:
		step = _bfs_next_step(_setup_goals(false), false, false)
	if step == cell or step == _player.cell:
		return cell
	if _is_occupied_by_other_actor(step):
		return cell
	return step


func _bfs_next_step(
	goals: Dictionary[Vector2i, bool], avoid_actors: bool, avoid_boss_hazards: bool = true
) -> Vector2i:
	var blocked := func(tile: Vector2i) -> bool:
		var hazard := (
			_grid.is_hazard_blocked_for_enemy(tile)
			if avoid_boss_hazards
			else _grid.is_hard_hazard_blocked_for_enemy(tile)
		)
		if tile == _player.cell or hazard:
			return true
		return avoid_actors and _is_occupied_by_other_actor(tile)
	var route := DoorBreaking.path(_grid, cell, goals, blocked)
	return cell if route.is_empty() else route[0]


static func _dir_from_offset(delta: Vector2i) -> Facing.Dir:
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == delta:
			return dir
	return Facing.Dir.SOUTH


func _is_occupied_by_other_actor(target_cell: Vector2i) -> bool:
	var turns := _get_turn_manager()
	if turns == null:
		return false
	for actor in turns.get_actors():
		if actor != self and actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target_cell):
			return true
	return false


func _get_turn_manager() -> TurnManager:
	if _turns_ref == null:
		return null
	return _turns_ref.get_ref() as TurnManager


func _on_died() -> void:
	cancel_pause()
	var turns := _get_turn_manager()
	if turns != null:
		turns.unregister_actor(self)


func to_dict() -> Dictionary:
	var jump := {}
	if paused:
		jump = {
			"dir": _jump_dir,
			"landing": [_jump_landing_cell.x, _jump_landing_cell.y],
			"target": [_jump_target_cell.x, _jump_target_cell.y],
		}
	return {
		"kind": "rush",
		"cell": [cell.x, cell.y],
		"hp": hp,
		"facing": facing,
		"interrupted": _interrupted,
		"awake": awake,
		"paused": paused,
		"jump": jump,
		"warning": {},
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
	_interrupted = data.get("interrupted", false)
	cancel_pause()
	if data.paused:
		_begin_pause(int(data.jump.dir) as Facing.Dir)
