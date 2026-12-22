class_name DustEffect
extends Sprite2D
## A brief puff of dust where a purified enemy stood. Frees itself when it has faded.
##
## Used for enemies removed by sanctifying (never for ordinary kills) and as the
## placeholder debris puff when a crate breaks.

const _SECONDS := 0.5
const _START_SCALE := 0.5


func _init(cell: Vector2i) -> void:
	position = WorldConfig.cell_center(cell)
	scale = Vector2.ONE * _START_SCALE
	texture = load(WorldConfig.DUST_TEXTURE)


func _ready() -> void:
	var tween := create_tween()
	tween.tween_property(self, ^"scale", Vector2.ONE, _SECONDS)
	tween.parallel().tween_property(self, ^"modulate:a", 0.0, _SECONDS)
	tween.tween_callback(queue_free)
