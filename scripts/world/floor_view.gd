class_name FloorView
extends TileMapLayer
## Draws the cells of a GridMapData. Holds no game state.

const _SOURCE_ID := 0
var _cover: Dictionary[Vector2i, GridMapData.Cover] = {}
var _grid: GridMapData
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


## Placeholder look for sealed boss doors: dark iron rim, crimson crossbars and gold lock sigil.
func _draw_sealed_doors() -> void:
	if _grid == null:
		return
	for cell: Vector2i in _grid.sealed_doors:
		var center := WorldConfig.cell_center(cell)
		_overlay.draw_rect(Rect2(center - Vector2(11, 11), Vector2(22, 22)), Color("1a1523"), false, 2.0)
		_overlay.draw_line(center + Vector2(-9, -9), center + Vector2(9, 9), Color("c43b4b"), 2.0)
		_overlay.draw_line(center + Vector2(9, -9), center + Vector2(-9, 9), Color("c43b4b"), 2.0)
		_overlay.draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), Color("e5c158"))
		_overlay.draw_rect(Rect2(center - Vector2(1, 1), Vector2(2, 3)), Color("1a1523"))


## True when `cell` is drawn with the sealed boss-door lock overlay.
func is_door_sealed(cell: Vector2i) -> bool:
	return _grid != null and _grid.is_door_sealed(cell)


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
