class_name DemonstrationDemon
extends RefCounted
## A movement obstacle only. Never enters combat, turn order or currency tracking.

enum State { MENACING, FEARFUL, DUST }

const RngServiceScript := preload("res://scripts/core/rng_service.gd")

var cell: Vector2i
var state := State.MENACING


static func place(
	data: FloorData, run_seed: int, floor_index: int, enemies: Array[DamageableEntity]
) -> DemonstrationDemon:
	var a := data.altar_room.position
	var b := data.altar_room.end - Vector2i.ONE
	var corners: Array[Vector2i] = [a, Vector2i(b.x, a.y), b, Vector2i(a.x, b.y)]
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"tutorial")
	service.free()

	while not corners.is_empty():
		var candidate: Vector2i = corners.pop_at(rng.randi_range(0, corners.size() - 1))
		if enemies.any(func(enemy: DamageableEntity) -> bool: return enemy.cell == candidate):
			continue
		var demon := DemonstrationDemon.new()
		demon.cell = candidate
		data.grid.movement_blocker = candidate
		demon.update_fear(enemies.is_empty())
		return demon
	return null


func update_fear(cleared: bool) -> void:
	if state != State.DUST:
		state = State.FEARFUL if cleared else State.MENACING


func sanctify(grid: GridMapData) -> void:
	state = State.DUST
	grid.movement_blocker = Vector2i(-1, -1)
