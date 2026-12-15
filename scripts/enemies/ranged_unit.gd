class_name RangedUnit
extends DamageableEntity

var facing := Facing.Dir.SOUTH
var _interrupted := false
var awake := false
var attack: TelegraphedAttack
var _grid: GridMapData
var _player: PlayerState
var _turns_ref: WeakRef


func _init(start: Vector2i, grid: GridMapData, player: PlayerState, board: TelegraphBoard) -> void:
	super(start, CombatConfig.RANGED_UNIT_HP)
	_grid = grid
	_player = player
	attack = TelegraphedAttack.new(board, self)
	died.connect(_on_died)


func register_with(turns: TurnManager) -> bool:
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


func _on_died() -> void:
	if _turns_ref != null:
		var turns := _turns_ref.get_ref() as TurnManager
		if turns != null:
			turns.unregister_actor(self)


func blocks_cell(target: Vector2i) -> bool:
	return is_alive() and cell == target


func on_shoved() -> void:
	_interrupted = not awake
	if CombatConfig.SHOVE_CANCELS_WARNING and attack.is_active():
		attack.cancel()
		_interrupted = true


func take_turn(turn: int) -> void:
	if _interrupted:
		_interrupted = false
		return
	if not is_alive():
		return
	if attack.is_active():
		attack.advance(turn, _player.cell)
		return
	if not awake:
		awake = BasicDemon.has_line_of_sight(_grid, cell, _player.cell)
		if not awake:
			return

	var delta := _player.cell - cell
	var distance := absi(delta.x) + absi(delta.y)
	if distance <= CombatConfig.RANGED_UNIT_RANGE and (delta.x == 0 or delta.y == 0):
		var lane: Array[Vector2i] = []
		for i in range(1, CombatConfig.RANGED_UNIT_RANGE + 1):
			var target := cell + delta.sign() * i
			if not _grid.is_open(target):
				break
			lane.append(target)
		if lane.has(_player.cell):
			_face(delta.sign())
			attack.begin(cell, lane, CombatConfig.RANGED_UNIT_DAMAGE_HALF_HEARTS, turn)
			return

	var next := _choose_step(distance)
	if next != cell:
		_face(next - cell)
		cell = next


func _face(step: Vector2i) -> void:
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == step:
			facing = dir
			return


func _choose_step(distance: int) -> Vector2i:
	var actors: Array[Object] = []
	if _turns_ref != null:
		var turns := _turns_ref.get_ref() as TurnManager
		if turns != null:
			actors = turns.get_actors()
	var queue: Array[Vector2i] = [cell]
	var first: Dictionary[Vector2i, Vector2i] = {cell: cell}
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		for neighbor in _grid.get_walkable_neighbors(current):
			if neighbor == _player.cell:
				var step := first[current]
				var gap := step - _player.cell
				if absi(gap.x) + absi(gap.y) < CombatConfig.RANGED_UNIT_MIN_DISTANCE:
					return cell
				return step
			if first.has(neighbor) or _occupied(neighbor, actors):
				continue
			var diff := neighbor - _player.cell
			var remaining := absi(diff.x) + absi(diff.y)
			if distance < CombatConfig.RANGED_UNIT_MIN_DISTANCE:
				# Every cardinal step away increases distance by exactly one.
				if remaining > distance:
					return neighbor
				continue
			first[neighbor] = neighbor if current == cell else first[current]
			queue.append(neighbor)
	return cell


func _occupied(target: Vector2i, actors: Array[Object]) -> bool:
	for actor in actors:
		if actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target):
			return true
	return false


func to_dict() -> Dictionary:
	return {
		"kind": "ranged", "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"awake": awake, "warning": attack.to_dict(),
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
	attack.restore_warning(data.warning, _turn)
