class_name Miniboss
extends DamageableEntity
## The Warden: a slow guard that never leaves its room or steps on the upgrade table.
##
## Each turn it does one thing: resolve its slam, warn of a new one, turn to face an
## adjacent knight, or move (and, if that move puts the knight in its arc, warn too, #240).
## Its slam covers the same three-cell arc as the knight's melee.

signal woke_up(miniboss: Miniboss)
signal vent_triggered(cells: Array[Vector2i])

var facing := Facing.Dir.SOUTH
var awake := false
var guards_currency := false
var guards_secret := false
var attack: TelegraphedAttack

var _grid: GridMapData
var _player: PlayerState
var _room: Rect2i
var _turns_ref: WeakRef
var _next_move_turn := 0
var _next_vent_turn := -1
var _vent_warning := false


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


## NoiseBus hook: turn to face the noise. The Warden never leaves its room to investigate,
## and a slam it has already warned for keeps its arc.
func on_noise(source_cell: Vector2i, _loudness: int) -> void:
	if not is_alive() or attack.is_active():
		return
	facing = Facing.toward(source_cell - cell, facing)


func take_turn(turn: int) -> void:
	if not is_alive():
		return
	if attack.is_active():
		if _vent_warning:
			if attack.is_due(turn):
				var cells: Array[Vector2i] = []
				for tile in attack.lane_cells():
					if _grid.is_walkable(tile):
						cells.append(tile)
				_vent_warning = false
				attack.cancel()
				if not cells.is_empty():
					vent_triggered.emit(cells)
		else:
			attack.advance(turn, _player.cell)
		return
	if not awake:
		if not BasicDemon.has_line_of_sight(_grid, cell, _player.cell):
			return
		awake = true
		woke_up.emit(self)

	if not is_optional():
		if _next_vent_turn < 0:
			_next_vent_turn = turn + CombatConfig.MINIBOSS_VENT_EVERY_N_TURNS
		if _try_begin_vent(turn):
			return

	if _try_begin_slam(turn):
		return
	if _face(_player.cell - cell) or turn < _next_move_turn:
		return

	# Chase only (#272): bash a crate on the straight line to the knight instead of moving.
	var crate := CrateBashing.crate_toward(_grid, cell, _player.cell)
	if crate != cell and _room.has_point(crate):
		_face(crate - cell)
		CrateBashing.bash(_grid, crate, CombatConfig.ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS)
		return

	var next := _next_step()
	if next != cell:
		_face(next - cell)
		if DoorBreaking.try_break(_grid, next):
			return
		cell = next
		_next_move_turn = turn + CombatConfig.MINIBOSS_MOVE_EVERY_N_TURNS
		# Move, then act (#240): warn now if the knight is in the arc from the new tile.
		_try_begin_slam(turn)


## Walkable cells surrounding the Warden that its vent covers.
func vent_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var tile := cell + Vector2i(dx, dy)
			if _grid.is_walkable(tile):
				cells.append(tile)
	return cells


## Starts the telegraphed vent warning around the Warden when its vent timer is ready.
func _try_begin_vent(turn: int) -> bool:
	if turn < _next_vent_turn:
		return false
	var cells := vent_cells()
	if cells.is_empty():
		return false
	if not attack.begin(cell, cells, CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, turn):
		return false
	_vent_warning = true
	_next_vent_turn = turn + CombatConfig.MINIBOSS_VENT_EVERY_N_TURNS
	return true


## Starts the slam warning when the knight is in the current arc. Returns true if it did.
func _try_begin_slam(turn: int) -> bool:
	var arc := PlayerAttacks.melee_cells_for(cell, facing)
	if not arc.has(_player.cell):
		return false
	_vent_warning = false
	attack.begin(cell, arc, CombatConfig.ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS, turn)
	return true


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
	var blocked := func(tile: Vector2i) -> bool:
		if tile == _player.cell:
			return false
		if not _room.has_point(tile):
			return knight_in_room
		return tile == _room.get_center() or _is_occupied(tile)
	var route := DoorBreaking.path(_grid, cell, {_player.cell: true}, blocked)
	if route.is_empty() or route[0] == _player.cell:
		return cell
	var step := route[0]
	if _room.has_point(step) or _grid.get_cell(step) == GridMapData.Cell.DOOR_CLOSED:
		return step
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
	_vent_warning = false
	var turns := _get_turn_manager()
	if turns != null:
		turns.unregister_actor(self)


func is_optional() -> bool:
	return guards_currency or guards_secret


func to_dict() -> Dictionary:
	var kind := "currency_miniboss" if guards_currency else "miniboss"
	if guards_secret:
		kind = "secret_miniboss"
	var data := {
		"kind": kind, "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"awake": awake, "warning": attack.to_dict(),
		"next_move_turn": _next_move_turn,
	}
	if not is_optional():
		if _next_vent_turn >= 0:
			data["next_vent_turn"] = _next_vent_turn
		if _vent_warning and attack.is_active():
			data["vent_warning"] = true
	return data


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
	_next_move_turn = int(data.next_move_turn)
	_next_vent_turn = int(data.get("next_vent_turn", -1))
	attack.restore_warning(data.warning, _turn)
	_vent_warning = bool(data.get("vent_warning", false)) and attack.is_active()
