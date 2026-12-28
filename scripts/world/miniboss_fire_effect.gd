class_name MinibossFireEffect
extends Node2D
## Brief placeholder fire telegraph played on a miniboss's spawn tile before it appears.
## Tween-based and self-freeing, like DustEffect.

const DURATION := 0.28

var cell: Vector2i
var _tween: Tween


func _init(spawn_cell: Vector2i) -> void:
	cell = spawn_cell
	position = WorldConfig.cell_center(spawn_cell)
	scale = Vector2.ONE * 0.65


func _ready() -> void:
	queue_redraw()
	_tween = create_tween()
	_tween.tween_property(self, ^"scale", Vector2.ONE * 1.15, DURATION * 0.65)
	_tween.parallel().tween_property(self, ^"modulate:a", 0.9, DURATION * 0.65)
	_tween.tween_property(self, ^"scale", Vector2.ONE * 0.85, DURATION * 0.35)
	_tween.parallel().tween_property(self, ^"modulate:a", 0.0, DURATION * 0.35)
	_tween.tween_callback(queue_free)


func _draw() -> void:
	# Outer crimson-orange flame tongue.
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0, -11),
			Vector2(6, -3),
			Vector2(9, 4),
			Vector2(5, 10),
			Vector2(-5, 10),
			Vector2(-9, 4),
			Vector2(-6, -3),
		]),
		Color("e6482e")
	)
	# Middle amber flame.
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0, -8),
			Vector2(5, 0),
			Vector2(6, 7),
			Vector2(0, 9),
			Vector2(-6, 7),
			Vector2(-5, 0),
		]),
		Color("f48c25")
	)
	# Bright yellow-white core.
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0, -4),
			Vector2(3, 3),
			Vector2(0, 7),
			Vector2(-3, 3),
		]),
		Color("ffe066")
	)
