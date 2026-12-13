extends Node
## Seeded randomness for a run. Autoloaded as `RngService`.
##
## Every gameplay system draws from its own named stream, so extra rolls in one
## system never change the results of another. Never use the global randi()/randf().
##
## Usage:
##   RngService.start_run(run_seed)
##   var roll := RngService.stream(&"dungeon").randi_range(1, 6)

var _run_seed: int = 0
var _streams: Dictionary[StringName, RandomNumberGenerator] = {}


## The seed of the current run. It is 0 until start_run() is called.
func get_run_seed() -> int:
	return _run_seed


## Starts a run: every stream restarts from the beginning of its sequence.
## Generators returned by stream() before this call belong to the old run.
func start_run(run_seed: int) -> void:
	_run_seed = run_seed
	_streams.clear()


## Returns the generator for a named stream, creating it on first use.
## The order in which streams are first used does not matter.
func stream(stream_name: StringName) -> RandomNumberGenerator:
	if not _streams.has(stream_name):
		var rng := RandomNumberGenerator.new()
		rng.seed = _derive_seed(stream_name)
		_streams[stream_name] = rng
	return _streams[stream_name]


# SHA-256 rather than hash(): its output is fixed by a standard, so shared seeds
# can't change meaning if Godot changes its internal hash function.
func _derive_seed(stream_name: StringName) -> int:
	return ("%d:%s" % [_run_seed, stream_name]).sha256_buffer().decode_s64(0)
