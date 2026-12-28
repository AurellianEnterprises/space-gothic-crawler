class_name FloorView
extends TileMapLayer
## Draws the cells of a GridMapData. Holds no game state.

const _SOURCE_ID := 0
var _cover: Dictionary[Vector2i, GridMapData.Cover] = {}
var _grid: GridMapData
var _lock_skulls: Dictionary[Vector2i, bool] = {}
var _overlay := Node2D.new()


func _ready() -> void:
	var source := TileSetAtlasSource.new()
	source.texture = load(WorldConfig.TILES_TEXTURE)
	source.texture_region_size = Vector2i.ONE * WorldConfig.TILE_SIZE
	for type: GridMapData.Cell in GridMapData.Cell.values():
		source.create_tile(_atlas_coords(type))
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i.ONE * WorldConfig.TILE_SIZE
	tiles.add_source(source, _SOURCE_ID)
	tile_set = tiles
	add_child(_overlay)
	_overlay.draw.connect(_draw_cover)


## Replaces whatever was drawn before. With a SectorConfig entry, the floor and wall
## tiles take its tints; doors and everything drawn by other nodes keep their colors.
func show_grid(grid: GridMapData, sector: Dictionary = {}) -> void:
	_apply_sector(sector)
	_grid = grid
	_cover = grid.cover
	_lock_skulls.clear()
	_overlay.queue_redraw()
	clear()
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			set_cell(cell, _SOURCE_ID, _atlas_coords(grid.get_cell(cell)))


## Placeholder art: a brass cross-braced crate or a fluted stone pillar.
func _draw_cover() -> void:
	for cell in _cover:
		var center := WorldConfig.cell_center(cell)
		var shadow := Color("171622")
		_overlay.draw_rect(Rect2(center - Vector2(12, 12), Vector2(24, 24)), shadow)
		if _cover[cell] == GridMapData.Cover.CRATE:
			var stage := crate_damage_stage(cell)
			var tint := Color.WHITE.darkened(0.15 * stage)
			_overlay.draw_rect(Rect2(center - Vector2(10, 10), Vector2(20, 20)), Color("be8950") * tint)
			_overlay.draw_rect(Rect2(center - Vector2(8, 8), Vector2(16, 16)), Color("563327") * tint)
			for offset in [Vector2(8, 8), Vector2(8, -8)]:
				_overlay.draw_line(center - offset, center + offset, Color("e7ad65") * tint, 2)
			_draw_crate_cracks(center, stage)
		else:
			_overlay.draw_rect(Rect2(center - Vector2(7, 9), Vector2(14, 18)), Color("63667e"))
			for x in [-5, 0, 5]:
				_overlay.draw_line(center + Vector2(x, -8), center + Vector2(x, 8), Color("a9b7ce"), 2)
			for y in [-10, 7]:
				_overlay.draw_rect(Rect2(center + Vector2(-10, y), Vector2(20, 3)), Color("d3d8e6"))
	_draw_sealed_doors()
	_draw_lock_skulls()


## Placeholder look for sealed doors: yellow/black diagonal caution tape for miniboss lock-ins,
## and dark iron rim / crimson crossbars / gold lock sigil for the floor 10 final boss.
func _draw_sealed_doors() -> void:
	if _grid == null:
		return
	for cell: Vector2i in _grid.sealed_doors:
		var center := WorldConfig.cell_center(cell)
		if _grid.is_miniboss_door_sealed(cell):
			_draw_caution_tape_door(center)
		else:
			_overlay.draw_rect(Rect2(center - Vector2(11, 11), Vector2(22, 22)), Color("1a1523"), false, 2.0)
			_overlay.draw_line(center + Vector2(-9, -9), center + Vector2(9, 9), Color("c43b4b"), 2.0)
			_overlay.draw_line(center + Vector2(9, -9), center + Vector2(-9, 9), Color("c43b4b"), 2.0)
			_overlay.draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), Color("e5c158"))
			_overlay.draw_rect(Rect2(center - Vector2(1, 1), Vector2(2, 3)), Color("1a1523"))


## Placeholder yellow/black diagonal caution-tape overlay for miniboss-locked doorways.
func _draw_caution_tape_door(center: Vector2) -> void:
	var band := Rect2(center - Vector2(10, 10), Vector2(20, 20))
	_overlay.draw_rect(Rect2(center - Vector2(11, 11), Vector2(22, 22)), Color("14131a"))
	_overlay.draw_rect(band, Color("f2c929"))
	var stripe := Color("14131a")
	for offset in [-10.0, -2.0, 6.0]:
		var p1 := Vector2(clampf(offset, -10.0, 10.0), clampf(-10.0 - (offset - clampf(offset, -10.0, 10.0)), -10.0, 10.0))
		var p2 := Vector2(clampf(offset + 20.0, -10.0, 10.0), clampf(10.0 - ((offset + 20.0) - clampf(offset + 20.0, -10.0, 10.0)), -10.0, 10.0))
		_overlay.draw_line(center + p1, center + p2, stripe, 3.0)
	_overlay.draw_rect(Rect2(center - Vector2(11, 11), Vector2(22, 22)), stripe, false, 2.0)


## Placeholder skull icon on hallway-side floor tiles immediately outside locked miniboss doors.
func _draw_lock_skulls() -> void:
	var outline := Color("1a1523")
	var bone := Color("e8e2d0")
	for cell: Vector2i in _lock_skulls:
		var center := WorldConfig.cell_center(cell)
		_overlay.draw_circle(center + Vector2(0, -2), 7.0, outline)
		_overlay.draw_rect(Rect2(center + Vector2(-4, 2), Vector2(8, 5)), outline)
		_overlay.draw_circle(center + Vector2(0, -2), 5.5, bone)
		_overlay.draw_rect(Rect2(center + Vector2(-3, 2), Vector2(6, 4)), bone)
		_overlay.draw_rect(Rect2(center + Vector2(-3.5, -3.5), Vector2(2.5, 2.5)), outline)
		_overlay.draw_rect(Rect2(center + Vector2(1.0, -3.5), Vector2(2.5, 2.5)), outline)
		_overlay.draw_rect(Rect2(center + Vector2(-1.0, 0.0), Vector2(2.0, 2.0)), outline)


## True when `cell` is drawn with any sealed-door overlay (boss or miniboss).
func is_door_sealed(cell: Vector2i) -> bool:
	return _grid != null and _grid.is_door_sealed(cell)


## True when `cell` is drawn with the miniboss caution-tape overlay.
func is_miniboss_door_sealed(cell: Vector2i) -> bool:
	return _grid != null and _grid.is_miniboss_door_sealed(cell)


## True when `cell` is drawn with the floor 10 final-boss lock overlay.
func is_boss_door_sealed(cell: Vector2i) -> bool:
	return _grid != null and _grid.is_boss_door_sealed(cell)


## Sets the hallway-side cells displaying the locked-room skull icon.
func set_lock_skulls(cells: Array[Vector2i]) -> void:
	_lock_skulls.clear()
	for cell: Vector2i in cells:
		_lock_skulls[cell] = true
	_overlay.queue_redraw()


## True when `cell` currently displays the hallway-side locked-room skull icon.
func has_lock_skull(cell: Vector2i) -> bool:
	return _lock_skulls.has(cell)


## Returns all cells currently showing a locked-room skull icon.
func lock_skull_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in _lock_skulls:
		cells.append(cell)
	cells.sort()
	return cells


## How battered a crate looks: 0 = full HP, 1 = damaged, 2 = below half HP.
## Returns 0 for cells without a crate.
func crate_damage_stage(cell: Vector2i) -> int:
	if _grid == null:
		return 0
	var hp := _grid.get_crate_hp(cell)
	var max_hp := CombatConfig.crate_max_half_points()
	if hp <= 0 or hp >= max_hp:
		return 0
	return 2 if hp * 2 < max_hp else 1


## Redraws crates and pillars after a crate is damaged or broken.
func refresh_cover() -> void:
	_overlay.queue_redraw()


## Placeholder cracks: two dark jagged lines when damaged, two more below half HP.
## The crate body is also tinted darker per stage.
func _draw_crate_cracks(center: Vector2, stage: int) -> void:
	if stage <= 0:
		return
	var crack := Color("1a0f0b")
	_overlay.draw_polyline(
		PackedVector2Array([center + Vector2(-9, -6), center + Vector2(-3, -1), center + Vector2(-6, 4), center + Vector2(1, 9)]),
		crack, 2
	)
	_overlay.draw_polyline(
		PackedVector2Array([center + Vector2(9, -9), center + Vector2(4, -4), center + Vector2(7, 1)]),
		crack, 2
	)
	if stage < 2:
		return
	_overlay.draw_polyline(
		PackedVector2Array([center + Vector2(-9, 8), center + Vector2(-2, 3), center + Vector2(3, 6), center + Vector2(9, 2)]),
		crack, 2
	)
	_overlay.draw_polyline(
		PackedVector2Array([center + Vector2(0, -9), center + Vector2(2, -3), center + Vector2(-1, 1)]),
		crack, 2
	)


## Redraws a single tile (for example when opening or closing a door).
func update_cell(cell: Vector2i, type: GridMapData.Cell) -> void:
	set_cell(cell, _SOURCE_ID, _atlas_coords(type))


## The tint a tile type is drawn with right now (white when untinted).
func tile_tint(type: GridMapData.Cell) -> Color:
	return _tile_data(type).modulate


func _apply_sector(sector: Dictionary) -> void:
	_tile_data(GridMapData.Cell.FLOOR).modulate = sector.get("floor_tint", Color.WHITE)
	_tile_data(GridMapData.Cell.WALL).modulate = sector.get("wall_tint", Color.WHITE)


func _tile_data(type: GridMapData.Cell) -> TileData:
	var source := tile_set.get_source(_SOURCE_ID) as TileSetAtlasSource
	return source.get_tile_data(_atlas_coords(type), 0)


func _atlas_coords(type: GridMapData.Cell) -> Vector2i:
	return Vector2i(type, 0)
