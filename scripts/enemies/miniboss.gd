class_name Miniboss
extends DamageableEntity
## The Warden: a slow guard that never leaves its room or steps on the upgrade table.
##
## Each turn it does one thing: resolve its slam, warn of a new one, turn to face an
## adjacent knight, or move. Its slam covers the same three-cell arc as the knight's melee.

var facing := Facing.Dir.SOUTH
var awake := false
var attack: TelegraphedAttack

var _grid: GridMapData
var _player: PlayerState
var _room: Rect2i
var _turns_ref: WeakRef
var _next_move_turn := 0


func _init(
	start: Vector2i, grid: GridMapData, player: PlayerState, board: TelegraphBoard, room: Rect2i
) -> void:
	super(start, CombatConfig.MINIBOSS_HP)
	shove_immune = true
	_grid = grid
	_player = player
	_room = room
	attack = TelegraphedAttack.new(board, self)
	died.connect(_on_died)


func register_with(turns: TurnManager) -> bool:
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


func blocks_cell(target: Vector2i) -> bool:
	return is_alive() and cell == target


func take_turn(turn: int) -> void:
	if not is_alive():
		return
	if attack.is_active():
		attack.advance(turn, _player.cell)
		return
	if not awake:
		awake = BasicDemon.has_line_of_sight(_grid, cell, _player.cell)
		if not awake:
			return

	var arc := PlayerAttacks.melee_cells_for(cell, facing)
	if arc.has(_player.cell):
		attack.begin(cell, arc, CombatConfig.ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS, turn)
		return
	if _face(_player.cell - cell) or turn < _next_move_turn:
		return

	var next := _next_step()
	if next != cell:
		_face(next - cell)
		cell = next
		_next_move_turn = turn + CombatConfig.MINIBOSS_MOVE_EVERY_N_TURNS


## Returns false, changing nothing, unless step is one cardinal cell.
func _face(step: Vector2i) -> bool:
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == step:
			facing = dir
			return true
	return false


## First cell of a shortest path to the knight, or the current cell if there is none or
## it would leave the room. While the knight is in the room, only paths inside it count.
func _next_step() -> Vector2i:
	var knight_in_room := _room.has_point(_player.cell)
	var queue: Array[Vector2i] = [cell]
	var first: Dictionary[Vector2i, Vector2i] = {cell: cell}
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		for neighbor in _grid.get_walkable_neighbors(current):
			if neighbor == _player.cell:
				return first[current] if _room.has_point(first[current]) else cell
			if first.has(neighbor) or neighbor == _room.get_center():
				continue
			if _room.has_point(neighbor):
				if _is_occupied(neighbor):
					continue
			elif knight_in_room:
				continue
			first[neighbor] = neighbor if current == cell else first[current]
			queue.append(neighbor)
	return cell


func _is_occupied(target: Vector2i) -> bool:
	var turns := _get_turn_manager()
	if turns == null:
		return false
	for actor in turns.get_actors():
		if actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target):
			return true
	return false


func _get_turn_manager() -> TurnManager:
	return null if _turns_ref == null else _turns_ref.get_ref() as TurnManager


func _on_died() -> void:
	var turns := _get_turn_manager()
	if turns != null:
		turns.unregister_actor(self)


func to_dict() -> Dictionary:
	return {
		"kind": "miniboss", "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"awake": awake, "warning": attack.to_dict(),
		"next_move_turn": _next_move_turn,
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
	_next_move_turn = int(data.next_move_turn)
	attack.restore_warning(data.warning, _turn)
