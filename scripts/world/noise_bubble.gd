class_name NoiseBubble
extends Node2D
## Translucent circle showing a noise event's radius, fading out over ~0.4 s.
##
## Spawned only when noise happens (no _process) and frees itself when faded.
## Uses neutral pale grey-white (Plate #c9ccd6), never danger red or player blue.

const FADE_SECONDS := 0.4
const FILL_COLOR := Color(0.788, 0.800, 0.839, 0.16)
const OUTLINE_COLOR := Color(0.788, 0.800, 0.839, 0.55)
const OUTLINE_WIDTH := 1.5
const _ARC_SEGMENTS := 64

var source_cell: Vector2i
var loudness: int
var radius_px: float


func _init(cell: Vector2i = Vector2i.ZERO, noise_loudness: int = 0) -> void:
	source_cell = cell
	loudness = maxi(noise_loudness, 0)
	radius_px = float(loudness) * WorldConfig.TILE_SIZE
	position = WorldConfig.cell_center(cell)


func _ready() -> void:
	queue_redraw()
	var tween := create_tween()
	tween.tween_property(self, ^"modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(queue_free)


func _draw() -> void:
	if radius_px <= 0.0:
		return
	draw_circle(Vector2.ZERO, radius_px, FILL_COLOR)
	draw_arc(Vector2.ZERO, radius_px, 0.0, TAU, _ARC_SEGMENTS, OUTLINE_COLOR, OUTLINE_WIDTH)
