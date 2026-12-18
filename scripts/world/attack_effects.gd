class_name AttackEffects
extends Node2D
## Draws brief visual feedback for player melee and ranged attacks. Holds no game state.
## Main also adds DustEffects here, so clear() removes them too.

const _MELEE_COLOR := Color(1.0, 0.9, 0.6, 0.7)
const _MELEE_INSET := 2.0
const _MELEE_FLASH_SECONDS := 0.18

const _RANGED_FLASH_SECONDS := 0.2


## Flashes the cells struck by a melee swing.
func show_melee(cells: Array[Vector2i]) -> void:
	_flash_cells(cells, _MELEE_COLOR)


func show_shove(origin: Vector2i, destination: Vector2i) -> void:
	_flash_cells([origin, destination], Color(0.2, 0.55, 1.0, 0.8))


func show_grenade(grenade_type: Grenadier.Type, cells: Array[Vector2i]) -> void:
	var color := Color(0.3, 0.9, 1.0, 0.75)
	match grenade_type:
		Grenadier.Type.FIRE:
			color = Color(1.0, 0.45, 0.18, 0.75)
		Grenadier.Type.VACUUM:
			color = Color(0.7, 0.35, 1.0, 0.75)
		Grenadier.Type.ACID:
			color = Color(0.45, 0.9, 0.25, 0.7)
	_flash_cells(cells, color)


func _flash_cells(cells: Array[Vector2i], color: Color) -> void:
	if cells.is_empty():
		return
	var group := Node2D.new()
	var half := WorldConfig.TILE_SIZE * 0.5 - _MELEE_INSET
	var square := PackedVector2Array([
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(half, half),
		Vector2(-half, half),
	])
	for cell in cells:
		var tile := Polygon2D.new()
		tile.polygon = square
		tile.color = color
		tile.position = WorldConfig.cell_center(cell)
		group.add_child(tile)
	add_child(group)
	var tween := group.create_tween()
	tween.tween_property(group, ^"modulate:a", 0.0, _MELEE_FLASH_SECONDS)
	tween.tween_callback(group.queue_free)


## Fly through the first hit when Piercing Shot continues beyond it.
func show_ranged(
	origin_cell: Vector2i,
	facing: Facing.Dir,
	path: Array[Vector2i],
	stop_cell: Vector2i,
	stop_reason: PlayerAttacks.RangedStop,
	first_hit: DamageableEntity
) -> void:
	var end := _ranged_end_point(origin_cell, facing, path, stop_cell, stop_reason)
	var impacts: Array[Vector2] = []
	if first_hit != null:
		impacts.append(WorldConfig.cell_center(first_hit.cell))
	if stop_reason == PlayerAttacks.RangedStop.ENTITY and not impacts.has(end):
		impacts.append(end)
	add_child(PlasmaShot.new(WorldConfig.cell_center(origin_cell), end, impacts))


func show_dash(origin: Vector2i, destination: Vector2i) -> void:
	_streak(origin, WorldConfig.cell_center(destination), Color(0.2, 0.55, 1.0), 6.0)


## Floats "+amount" and the skull token above a cell, e.g. over a chest that was just opened.
func show_currency_gain(cell: Vector2i, amount: int) -> void:
	add_child(CurrencyPopup.new(cell, amount))


func _streak(origin: Vector2i, end: Vector2, color: Color, width: float) -> void:
	var line := Line2D.new()
	line.width = width
	line.default_color = color
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.points = PackedVector2Array([WorldConfig.cell_center(origin), end])
	add_child(line)
	var tween := line.create_tween()
	tween.tween_property(line, ^"modulate:a", 0.0, _RANGED_FLASH_SECONDS)
	tween.tween_callback(line.queue_free)


## Removes all active attack flashes immediately (used on floor change or restart).
func clear() -> void:
	for i in range(get_child_count() - 1, -1, -1):
		get_child(i).free()


static func _ranged_end_point(
	origin_cell: Vector2i,
	facing: Facing.Dir,
	path: Array[Vector2i],
	stop_cell: Vector2i,
	stop_reason: PlayerAttacks.RangedStop
) -> Vector2:
	if stop_reason == PlayerAttacks.RangedStop.ENTITY:
		return WorldConfig.cell_center(stop_cell)
	if stop_reason == PlayerAttacks.RangedStop.BLOCKING_CELL:
		var delta := Vector2(stop_cell - origin_cell)
		if delta == Vector2.ZERO:
			delta = Vector2(Facing.offset(facing))
		var max_axis := maxf(absf(delta.x), absf(delta.y))
		return WorldConfig.cell_center(stop_cell) - (delta / max_axis) * (WorldConfig.TILE_SIZE * 0.5)
	if not path.is_empty():
		return WorldConfig.cell_center(path[-1])
	return WorldConfig.cell_center(origin_cell) + Vector2(Facing.offset(facing)) * (WorldConfig.TILE_SIZE * 0.5)
