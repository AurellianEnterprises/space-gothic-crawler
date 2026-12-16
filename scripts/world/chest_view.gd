class_name ChestView
extends Node2D
## Draws the floor's treasure chests in their closed or open state. Holds no game state.


func show_chests(chests: Array[TreasureChest]) -> void:
	for child in get_children():
		child.free()
	var closed_texture: Texture2D = load(WorldConfig.CHEST_CLOSED_TEXTURE)
	var open_texture: Texture2D = load(WorldConfig.CHEST_OPEN_TEXTURE)
	for chest in chests:
		var sprite := Sprite2D.new()
		sprite.texture = open_texture if chest.opened else closed_texture
		sprite.position = WorldConfig.cell_center(chest.cell)
		add_child(sprite)
