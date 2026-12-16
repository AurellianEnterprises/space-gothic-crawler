class_name RangedUnitSpawner
extends RefCounted

const RngServiceScript := preload("res://scripts/core/rng_service.gd")


static func choose_spawn_cells(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int,
	occupied: Array[Vector2i],
	count_override: int = -1
) -> Array[Vector2i]:
	var count := CombatConfig.ranged_count_for_floor(floor_index) if count_override < 0 else count_override
	if count <= 0:
		return []
	# Share landmark and start-room exclusions without consuming the demon stream.
	var candidates := EnemySpawner._collect_candidates(floor_data)
	for taken in occupied:
		candidates.erase(taken)
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"ranged")
	service.free()
	var chosen: Array[Vector2i] = []
	for i in mini(count, candidates.size()):
		var pick := rng.randi_range(0, candidates.size() - 1)
		chosen.append(candidates[pick])
		candidates.remove_at(pick)
	return chosen
