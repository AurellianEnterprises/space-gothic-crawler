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


## Replaces whatever was drawn before.
func show_grid(grid: GridMapData) -> void:
	clear()
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			set_cell(cell, _SOURCE_ID, _atlas_coords(grid.get_cell(cell)))


func _atlas_coords(type: GridMapData.Cell) -> Vector2i:
	return Vector2i(type, 0)
