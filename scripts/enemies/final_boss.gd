class_name FinalBoss
extends DamageableEntity
## The final boss on the last floor. It combines two attacks the knight already knows: the
## Warden's arc slam and the ranged unit's lane shot. It never leaves the beacon room and
## never stands on the beacon cell.
##
## Each turn it does one thing, in this order: resolve its warning, slam a knight in its
## front arc, shoot a knight in a clear lane 2 to 5 cells away, turn to face an adjacent
## knight, or step toward the knight. A step that puts the knight in its arc or lane also
## starts that warning in the same turn (#240).

signal woke_up(boss: FinalBoss)
signal surrender_offered(boss: FinalBoss)
signal lane_hazard_spawned(cells: Array[Vector2i])

var passive := false
var offer_on_sight := false
var facing := Facing.Dir.SOUTH
var awake := false
var attack: TelegraphedAttack

var _grid: GridMapData
var _player: PlayerState
var _room: Rect2i
var _beacon: Vector2i
var _turns_ref: WeakRef
var _lane_warning := false


func _init(
	start: Vector2i,
	grid: GridMapData,
	player: PlayerState,
	board: TelegraphBoard,
	room: Rect2i,
	beacon: Vector2i
) -> void:
	super(start, CombatConfig.BOSS_HP)
	shove_immune = true
	_grid = grid
	_player = player
	_room = room
	_beacon = beacon
	attack = TelegraphedAttack.new(board, self)
	died.connect(_on_died)


func register_with(turns: TurnManager) -> bool:
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


func blocks_cell(target: Vector2i) -> bool:
	return is_alive() and cell == target


## True while the active (or just-resolving) warning is a lane shot rather than an arc slam.
func is_lane_warning() -> bool:
	return _lane_warning


## NoiseBus hook: turn to face the noise. The boss never leaves the beacon room to
## investigate, and an attack it has already warned for keeps its cells.
func on_noise(source_cell: Vector2i, _loudness: int) -> void:
	if passive or not is_alive() or attack.is_active():
		return
	facing = Facing.toward(source_cell - cell, facing)


func take_turn(turn: int) -> void:
	if passive or not is_alive():
		return
	if attack.is_active():
		var lane_cells: Array[Vector2i] = []
		if _lane_warning:
			lane_cells = attack.lane_cells()
		if attack.advance(turn, _player.cell):
			_lane_warning = false
			var strip: Array[Vector2i] = []
			for tile in lane_cells:
				if _grid.is_walkable(tile):
					strip.append(tile)
			if not strip.is_empty():
				lane_hazard_spawned.emit(strip)
		return
	if not awake:
		if not BasicDemon.has_line_of_sight(_grid, cell, _player.cell):
			return
		if offer_on_sight:
			if _room.has_point(_player.cell):
				surrender_offered.emit(self)
			return
		awake = true
		woke_up.emit(self)

	if _try_begin_warning(turn):
		return
	if _face(_player.cell - cell):
		return

	# Chase only (#272): bash a crate on the straight line to the knight instead of moving.
	var crate := CrateBashing.crate_toward(_grid, cell, _player.cell)
	if crate != cell and _room.has_point(crate):
		_face(crate - cell)
		CrateBashing.bash(_grid, crate, CombatConfig.BOSS_ARC_DAMAGE_HALF_HEARTS)
		return

	var next := _next_step()
	if next != cell:
		_face(next - cell)
		if DoorBreaking.try_break(_grid, next):
			return
		cell = next
		# Move, then act (#240): warn now if the knight is in the arc or lane from the new tile.
		_try_begin_warning(turn)


## Starts an arc slam or lane shot warning if the knight is in either. Returns true if it did.
func _try_begin_warning(turn: int) -> bool:
	var arc := PlayerAttacks.melee_cells_for(cell, facing)
	if arc.has(_player.cell):
		_lane_warning = false
		attack.begin(cell, arc, CombatConfig.BOSS_ARC_DAMAGE_HALF_HEARTS, turn)
		return true
	var lane := lane_toward(_player.cell)
	if not lane.is_empty():
		_face((_player.cell - cell).sign())
		_lane_warning = true
		attack.begin(cell, lane, CombatConfig.BOSS_LANE_DAMAGE_HALF_HEARTS, turn)
		return true
	return false


## The cells it would warn for a lane shot at target, or none if target isn't in a clear
## straight lane between BOSS_LANE_MIN_RANGE and BOSS_LANE_RANGE cells away.
func lane_toward(target: Vector2i) -> Array[Vector2i]:
	var lane: Array[Vector2i] = []
	var delta := target - cell
	var distance := absi(delta.x) + absi(delta.y)
	if (delta.x != 0 and delta.y != 0) or distance < CombatConfig.BOSS_LANE_MIN_RANGE \
			or distance > CombatConfig.BOSS_LANE_RANGE:
		return lane
	for i in range(1, CombatConfig.BOSS_LANE_RANGE + 1):
		var lane_cell := cell + delta.sign() * i
		if not _grid.is_open(lane_cell):
			break
		lane.append(lane_cell)
	if not lane.has(target):
		lane.clear()
	return lane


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
		return tile == _beacon or _is_occupied(tile)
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
		if actor != self and actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target):
			return true
	return false


func _get_turn_manager() -> TurnManager:
	return null if _turns_ref == null else _turns_ref.get_ref() as TurnManager


func _on_died() -> void:
	_lane_warning = false
	var turns := _get_turn_manager()
	if turns != null:
		turns.unregister_actor(self)


func to_dict() -> Dictionary:
	return {
		"kind": "boss", "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"awake": awake, "warning": attack.to_dict(),
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
	attack.restore_warning(data.warning, _turn)
	_lane_warning = _is_lane_warning_data(cell, data.warning)


static func _is_lane_warning_data(origin: Vector2i, warning: Dictionary) -> bool:
	if warning.is_empty():
		return false
	var cells: Array = warning.cells
	if cells.size() < CombatConfig.BOSS_LANE_MIN_RANGE:
		return false
	for pair: Array in cells:
		var delta := Vector2i(int(pair[0]), int(pair[1])) - origin
		if delta.x != 0 and delta.y != 0:
			return false
	return true
