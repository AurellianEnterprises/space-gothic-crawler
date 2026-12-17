class_name GrenadierView
extends Sprite2D
## Draws a Grenadier's hazard type, cell and facing. Holds no game state.

const _HIT_TINT := Color(2.5, 2.2, 1.8)
const _HIT_FLASH_SECONDS := 0.25

var _flash: Tween


func show_unit(unit: Grenadier) -> void:
	visible = unit.is_alive()
	if not visible:
		return
	texture = _texture_for(unit.grenade_type)
	position = WorldConfig.cell_center(unit.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * unit.facing


func flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	modulate = _HIT_TINT
	_flash = create_tween()
	_flash.tween_property(self, ^"modulate", Color.WHITE, _HIT_FLASH_SECONDS)


static func _texture_for(grenade_type: Grenadier.Type) -> Texture2D:
	match grenade_type:
		Grenadier.Type.ELECTRIC:
			return load(WorldConfig.GRENADIER_ELECTRIC_TEXTURE)
		Grenadier.Type.FIRE:
			return load(WorldConfig.GRENADIER_FIRE_TEXTURE)
		Grenadier.Type.VACUUM:
			return load(WorldConfig.GRENADIER_VACUUM_TEXTURE)
		Grenadier.Type.ACID:
			return load(WorldConfig.GRENADIER_ACID_TEXTURE)
	return load(WorldConfig.GRENADIER_ELECTRIC_TEXTURE)
