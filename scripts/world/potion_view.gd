class_name PotionView
extends Node2D
## Draws uncollected healing potions on the floor. Holds no game state.


func show_potions(potions: Array[HealingPotion]) -> void:
	for child in get_children():
		child.free()
	var texture: Texture2D = load(WorldConfig.POTION_TEXTURE)
	for potion in potions:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.position = WorldConfig.cell_center(potion.cell)
		add_child(sprite)
