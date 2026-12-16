class_name CorruptionView
extends TileMapLayer
## Draws biomechanical wall corruption driven solely by the run's streak difficulty.
##
## Floor depth never changes corruption, and walkable floor, doors, hazards, enemies and
## the knight stay unobstructed so portrait readability is preserved at every level.

const _SOURCE_ID := 0
const STAGE_COUNT := 3

## Per-difficulty [light_or_more, medium_or_more, heavy] wall coverage thresholds.
## Indexed by capped streak difficulty (0..CombatConfig.MAX_STREAK_DIFFICULTY).
const STAGE_THRESHOLDS: Array[Array] = [
	[0.00, 0.00, 0.00], # 0: intact station
	[0.18, 0.00, 0.00], # 1: sparse light tendrils
	[0.32, 0.08, 0.00], # 2: spreading light and early medium growth
	[0.46, 0.20, 0.04], # 3: noticeable biomechanical overgrowth
	[0.60, 0.36, 0.14], # 4: widespread medium and heavy pockets
	[0.74, 0.54, 0.32], # 5: heavy biomechanical spread
	[0.88, 0.72, 0.56], # 6: near-total wall corruption
	[1.00, 1.00, 0.85], # 7: heavily corrupted station
]

## Capped streak difficulty (0..7) currently drawn.
var difficulty: int = 0


func _ready() -> void:
	var source := TileSetAtlasSource.new()
	source.texture = load(WorldConfig.CORRUPTION_TEXTURE)
	source.texture_region_size = Vector2i.ONE * WorldConfig.TILE_SIZE
	for stage in STAGE_COUNT:
		source.create_tile(Vector2i(stage, 0))
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i.ONE * WorldConfig.TILE_SIZE
	tiles.add_source(source, _SOURCE_ID)
	tile_set = tiles


## Redraws wall corruption for `grid` at `streak_difficulty`. Never draws on walkable
## floor or doors and never depends on floor depth.
func show_corruption(grid: GridMapData, streak_difficulty: int) -> void:
	difficulty = CombatConfig.difficulty_for_streak(streak_difficulty)
	clear()
	if difficulty <= 0 or grid == null:
		return
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			if grid.get_cell(cell) != GridMapData.Cell.WALL:
				continue
			var stage := stage_for_cell(cell, difficulty)
			if stage >= 0:
				set_cell(cell, _SOURCE_ID, Vector2i(stage, 0))


## Returns the corruption stage (-1 none, 0 light, 1 medium, 2 heavy) for a wall cell
## at `level`, deterministically from cell coordinates and difficulty alone.
static func stage_for_cell(cell: Vector2i, level: int) -> int:
	var capped := CombatConfig.difficulty_for_streak(level)
	if capped <= 0:
		return -1
	var thresholds: Array = STAGE_THRESHOLDS[capped]
	var roll := _cell_roll(cell)
	if roll < float(thresholds[2]):
		return 2
	if roll < float(thresholds[1]):
		return 1
	if roll < float(thresholds[0]):
		return 0
	return -1


## Configured fraction of wall cells showing corruption at `level`.
static func coverage_for_difficulty(level: int) -> float:
	var capped := CombatConfig.difficulty_for_streak(level)
	return float(STAGE_THRESHOLDS[capped][0])


## Number of wall tiles currently showing any corruption overlay.
func corrupted_cell_count() -> int:
	return get_used_cells().size()


## Number of wall tiles currently showing heavy (stage 2) corruption.
func heavy_cell_count() -> int:
	var count := 0
	for cell in get_used_cells():
		if get_cell_atlas_coords(cell).x == 2:
			count += 1
	return count


## Stage drawn at `cell` (-1 if none, else 0..2).
func stage_at(cell: Vector2i) -> int:
	if get_cell_source_id(cell) == -1:
		return -1
	return get_cell_atlas_coords(cell).x


## Share of wall cells in `grid` currently corrupted (0.0 when no walls exist).
func corruption_ratio(grid: GridMapData) -> float:
	if grid == null:
		return 0.0
	var walls := 0
	for y in grid.size.y:
		for x in grid.size.x:
			if grid.get_cell(Vector2i(x, y)) == GridMapData.Cell.WALL:
				walls += 1
	if walls == 0:
		return 0.0
	return float(corrupted_cell_count()) / float(walls)


## Pure 32-bit hash in [0.0, 1.0) so corruption never perturbs RngService streams
## and never drifts with floor number.
static func _cell_roll(cell: Vector2i) -> float:
	var h: int = ((cell.x * 374761393) + (cell.y * 668265263)) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	h = (h ^ (h >> 16)) & 0xffffffff
	return float(h & 0xffff) / 65536.0
