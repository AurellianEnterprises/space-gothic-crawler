class_name UpgradeTableView
extends Sprite2D
## Draws the floor's upgrade table in its locked, open or used state. Holds no game state.


func show_table(cell: Vector2i, state: UpgradeTable.State) -> void:
	position = WorldConfig.cell_center(cell)
	match state:
		UpgradeTable.State.OPEN:
			texture = load(WorldConfig.UPGRADE_TABLE_OPEN_TEXTURE)
		UpgradeTable.State.USED:
			texture = load(WorldConfig.UPGRADE_TABLE_USED_TEXTURE)
		_:
			texture = load(WorldConfig.UPGRADE_TABLE_LOCKED_TEXTURE)
