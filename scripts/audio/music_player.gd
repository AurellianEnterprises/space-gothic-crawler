class_name MusicPlayer
extends Node
## Phase-aligned placeholder loops. Only mix changes create tweens.

enum Layer { DRONE, PERCUSSION, CHOIR }

static var _loops: Array[AudioStreamWAV] = []
var _players: Array[AudioStreamPlayer] = []
var _fades: Dictionary[int, Tween] = {}
var _targets := [0.0, 0.0, 0.0]
var _swell := Timer.new()
var _combat := false
var _choir := false
var _enabled := false


func _ready() -> void:
	_swell.one_shot = true
	_swell.timeout.connect(_mix)
	add_child(_swell)
	for layer in Layer.values():
		var player := AudioStreamPlayer.new()
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)


func set_enabled(enabled: bool) -> void:
	if enabled == _enabled:
		return
	_enabled = enabled
	if not enabled:
		reset_swell()
		for fade: Tween in _fades.values():
			fade.kill()
		_fades.clear()
		for i in _players.size():
			_players[i].stop()
			_players[i].volume_db = -80.0
			_targets[i] = 0.0
		return
	if _loops.is_empty():
		for layer in Layer.values():
			_loops.append(_make_loop(layer))
	for i in _players.size():
		_players[i].stream = _loops[i]
		_players[i].play()
	_mix()


func update_layers(combat: bool, choir: bool) -> void:
	_combat = combat
	_choir = choir
	_mix()


func sanctify() -> void:
	if _enabled:
		_swell.start(1.4)
		_mix()


func reset_swell() -> void:
	_swell.stop()
	_mix()


func _mix() -> void:
	if not _enabled:
		return
	_fade(Layer.DRONE, 0.18)
	_fade(Layer.PERCUSSION, 0.22 if _combat else 0.0)
	var choir_gain := 0.14 if _choir else 0.0
	_fade(Layer.CHOIR, choir_gain if _swell.is_stopped() else 0.32)


func _fade(layer: int, gain: float) -> void:
	if _targets[layer] == gain:
		return
	_targets[layer] = gain
	if _fades.has(layer):
		_fades[layer].kill()
	var player := _players[layer]
	var fade := create_tween()
	_fades[layer] = fade
	fade.tween_property(player, "volume_linear", gain, 1.0)


static func _make_loop(layer: int) -> AudioStreamWAV:
	# Four seconds at 60 bpm. Whole cycles keep the sustained voices seamless.
	var rate := SoundConfig.MIX_RATE
	var frames := 4 * rate
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t := float(i) / rate
		var phase := TAU * t
		var sample := 0.0
		match layer:
			Layer.DRONE:
				sample = 0.42 * sin(55 * phase) + 0.23 * sin(82.5 * phase)
			Layer.PERCUSSION:
				var beat := fmod(t, 1.0)
				var accent := 0.65 if t < 1.0 or t >= 3.0 else 0.35
				sample = accent * exp(-10 * beat) * sin(TAU * (65 * beat + 1 - exp(-35 * beat)))
			Layer.CHOIR:
				var chord := sin(220 * phase) + sin(261.5 * phase) + sin(330 * phase)
				sample = chord * (0.18 + 0.05 * sin(phase / 4))
		data.encode_s16(2 * i, int(sample * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	stream.loop_end = frames
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream
