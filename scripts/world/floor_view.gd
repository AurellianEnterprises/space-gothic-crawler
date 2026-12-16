class_name FloorView
extends TileMapLayer
## Draws the cells of a GridMapData. Holds no game state.

const _SOURCE_ID := 0
var _cover: Dictionary[Vector2i, GridMapData.Cover] = {}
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
			_overlay.draw_rect(Rect2(center - Vector2(10, 10), Vector2(20, 20)), Color("be8950"))
			_overlay.draw_rect(Rect2(center - Vector2(8, 8), Vector2(16, 16)), Color("563327"))
			for offset in [Vector2(8, 8), Vector2(8, -8)]:
				_overlay.draw_line(center - offset, center + offset, Color("e7ad65"), 2)
		else:
			_overlay.draw_rect(Rect2(center - Vector2(7, 9), Vector2(14, 18)), Color("63667e"))
			for x in [-5, 0, 5]:
				_overlay.draw_line(center + Vector2(x, -8), center + Vector2(x, 8), Color("a9b7ce"), 2)
			for y in [-10, 7]:
				_overlay.draw_rect(Rect2(center + Vector2(-10, y), Vector2(20, 3)), Color("d3d8e6"))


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
