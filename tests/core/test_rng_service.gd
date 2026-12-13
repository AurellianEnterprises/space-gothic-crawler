extends GutTest

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const STREAMS: Array[StringName] = [&"dungeon", &"enemies", &"skill_tree"]
const DRAWS := 50


func _make_service(run_seed: int) -> Node:
	var service: Node = autofree(RngServiceScript.new())
	service.start_run(run_seed)
	return service


func _draw(service: Node, stream_name: StringName, count: int = DRAWS) -> Array[int]:
	var values: Array[int] = []
	for i in count:
		values.append(service.stream(stream_name).randi())
	return values


func test_is_registered_as_autoload() -> void:
	var service := get_node_or_null("/root/RngService")
	assert_not_null(service)
	if service != null:
		assert_eq(service.get_script(), RngServiceScript)


func test_same_seed_gives_same_sequence() -> void:
	for run_seed: int in [0, 1, -1, 12345, 9223372036854775807]:
		var a := _make_service(run_seed)
		var b := _make_service(run_seed)
		assert_eq(a.get_run_seed(), run_seed)
		for stream_name in STREAMS:
			assert_eq(_draw(a, stream_name), _draw(b, stream_name),
					"seed %d, stream %s" % [run_seed, stream_name])


func test_different_seeds_differ() -> void:
	var a := _make_service(1)
	var b := _make_service(2)
	for stream_name in STREAMS:
		assert_ne(_draw(a, stream_name), _draw(b, stream_name), stream_name)


func test_streams_have_different_sequences() -> void:
	var service := _make_service(7)
	var dungeon := _draw(service, &"dungeon")
	var enemies := _draw(service, &"enemies")
	var skill_tree := _draw(service, &"skill_tree")
	assert_ne(dungeon, enemies)
	assert_ne(dungeon, skill_tree)
	assert_ne(enemies, skill_tree)


func test_streams_do_not_affect_each_other() -> void:
	var expected := _draw(_make_service(42), &"enemies")

	# Same seed, but other streams are created first and drawn from in between.
	var service := _make_service(42)
	var actual: Array[int] = []
	for i in DRAWS:
		_draw(service, &"dungeon", 3)
		_draw(service, &"skill_tree", i % 4)
		actual.append(service.stream(&"enemies").randi())
	assert_eq(actual, expected)


func test_start_run_restarts_streams() -> void:
	var service := _make_service(42)
	var first := _draw(service, &"dungeon")
	assert_ne(_draw(service, &"dungeon"), first, "a stream should keep advancing")
	service.start_run(42)
	assert_eq(_draw(service, &"dungeon"), first)


# Pins the seed derivation. If this fails, every seed players have shared now
# produces a different run. Expected: the first 8 bytes of SHA-256("42:dungeon"),
# computed independently with sha256sum.
func test_seed_derivation_is_stable() -> void:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_s64(0, _make_service(42).stream(&"dungeon").seed)
	assert_eq(bytes.hex_encode(), "c1d0c3d7505fd2b0")
