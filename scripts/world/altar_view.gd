class_name AltarView
extends Sprite2D
## Draws the floor's altar, bare or with the cross planted. Holds no game state.


func show_altar(cell: Vector2i, sanctified: bool) -> void:
	position = WorldConfig.cell_center(cell)
	texture = load(
		WorldConfig.ALTAR_SANCTIFIED_TEXTURE if sanctified else WorldConfig.ALTAR_TEXTURE
	)
