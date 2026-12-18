class_name PlasmaShot
extends Node2D
## Snapshot the hit positions before the enemy turn moves or removes the targets.

const BLUE := Color("#248aff")
const CORE := Color("#b9faff")
const FLIGHT_SECONDS := 0.16

var destination: Vector2
var impacts: Array[Vector2]
var flight: Tween


func _init(start: Vector2, end: Vector2, hits: Array[Vector2]) -> void:
	position = start
	destination = end
	impacts = hits
	z_index = 8


func _ready() -> void:
	flight = create_tween()
	var previous := position
	var seconds_per_pixel := FLIGHT_SECONDS / maxf(position.distance_to(destination), 1.0)
	for hit in impacts:
		var duration := previous.distance_to(hit) * seconds_per_pixel
		flight.tween_property(self, ^"position", hit, duration)
		flight.tween_callback(_burst.bind(hit))
		previous = hit
	if previous != destination:
		var duration := previous.distance_to(destination) * seconds_per_pixel
		flight.tween_property(self, ^"position", destination, duration)
	flight.tween_callback(queue_free)


func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, Color(BLUE, 0.24))
	draw_circle(Vector2.ZERO, 4.0, BLUE)
	draw_circle(Vector2.ZERO, 2.0, CORE)


func _burst(hit: Vector2) -> void:
	var ring := Line2D.new()
	ring.position = hit
	ring.z_index = z_index
	ring.closed = true
	ring.width = 1.5
	ring.default_color = BLUE
	for i in 12:
		ring.add_point(Vector2.from_angle(i * TAU / 12.0) * 5.0)
	get_parent().add_child(ring)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, ^"scale", Vector2.ONE * 2.2, 0.12)
	tween.tween_property(ring, ^"modulate:a", 0.0, 0.12)
	tween.chain().tween_callback(ring.queue_free)
