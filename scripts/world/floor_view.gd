class_name FloorView
extends TileMapLayer
## Draws the cells of a GridMapData. Holds no game state.

const _SOURCE_ID := 0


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


## Replaces whatever was drawn before. With a SectorConfig entry, the floor and wall
## tiles take its tints; doors and everything drawn by other nodes keep their colors.
func show_grid(grid: GridMapData, sector: Dictionary = {}) -> void:
	_apply_sector(sector)
	clear()
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			set_cell(cell, _SOURCE_ID, _atlas_coords(grid.get_cell(cell)))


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
