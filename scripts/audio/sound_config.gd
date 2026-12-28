class_name SoundConfig
extends RefCounted
## Table mapping each game sound id to its AudioStream.
##
## Placeholder v1 synthesizes short deterministic AudioStreamWAV bleeps in code
## and caches them per id. Replacing a placeholder with a recorded asset later
## only requires changing its entry here to a resource path.

const MIX_RATE := 16000
const DEFAULT_VOLUME := 0.7

## Canonical list of sound ids.
const IDS: Array[StringName] = [
	&"melee",
	&"shot",
	&"shove",
	&"player_hit",
	&"enemy_hit",
	&"enemy_death",
	&"warning",
	&"sanctify",
	&"upgrade_bought",
	&"elevator",
	&"boss_defeated",
	&"victory",
	&"game_over",
	&"potion",
	&"door_open",
	&"door_close",
	&"door_break",
	&"grenade_blast",
	&"chest_open",
	&"hazard_hit",
	&"aim_toggle",
	&"enemy_wake",
	&"acid_place",
	&"acid_expire",
	&"sawblade_move",
	&"boss_door_seal",
	&"hazard_warn",
	&"hazard_on",
	&"crate_break",
	&"charge_release",
	&"crate_hit",
	&"miniboss_spawn",
]

## Tone specs for each placeholder sound.
## Each entry is either a resource path String or a Dictionary with:
## - "wave": &"sine", &"triangle", or &"square"
## - "gain": peak amplitude in (0.0, 1.0]
## - "notes": Array of [start_hz, end_hz, duration_sec] segments
const _DEFINITIONS: Dictionary[StringName, Variant] = {
	&"melee": {
		"wave": &"triangle",
		"gain": 0.42,
		"notes": [[340.0, 170.0, 0.08]],
	},
	&"shot": {
		"wave": &"square",
		"gain": 0.28,
		"notes": [[920.0, 260.0, 0.10]],
	},
	&"shove": {
		"wave": &"triangle",
		"gain": 0.48,
		"notes": [[180.0, 85.0, 0.10]],
	},
	&"player_hit": {
		"wave": &"square",
		"gain": 0.36,
		"notes": [[175.0, 95.0, 0.14]],
	},
	&"enemy_hit": {
		"wave": &"triangle",
		"gain": 0.38,
		"notes": [[460.0, 290.0, 0.07]],
	},
	&"enemy_death": {
		"wave": &"square",
		"gain": 0.32,
		"notes": [[340.0, 220.0, 0.07], [210.0, 110.0, 0.10]],
	},
	&"warning": {
		"wave": &"sine",
		"gain": 0.40,
		"notes": [[520.0, 780.0, 0.13]],
	},
	&"sanctify": {
		"wave": &"sine",
		"gain": 0.40,
		"notes": [[523.25, 523.25, 0.08], [659.25, 659.25, 0.08], [783.99, 783.99, 0.12]],
	},
	&"upgrade_bought": {
		"wave": &"triangle",
		"gain": 0.40,
		"notes": [[523.25, 523.25, 0.07], [783.99, 783.99, 0.11]],
	},
	&"elevator": {
		"wave": &"sine",
		"gain": 0.38,
		"notes": [[220.0, 220.0, 0.09], [329.63, 329.63, 0.14]],
	},
	&"boss_defeated": {
		"wave": &"triangle",
		"gain": 0.42,
		"notes": [
			[392.00, 392.00, 0.07],
			[523.25, 523.25, 0.07],
			[659.25, 659.25, 0.07],
			[783.99, 783.99, 0.14],
		],
	},
	&"victory": {
		"wave": &"sine",
		"gain": 0.42,
		"notes": [
			[523.25, 523.25, 0.08],
			[659.25, 659.25, 0.08],
			[783.99, 783.99, 0.08],
			[1046.50, 1046.50, 0.16],
		],
	},
	&"game_over": {
		"wave": &"triangle",
		"gain": 0.40,
		"notes": [
			[329.63, 329.63, 0.09],
			[293.66, 293.66, 0.09],
			[246.94, 246.94, 0.09],
			[196.00, 185.00, 0.16],
		],
	},
	&"potion": {
		"wave": &"sine",
		"gain": 0.38,
		"notes": [[330.0, 495.0, 0.06], [440.0, 660.0, 0.09]],
	},
	&"door_open": {
		"wave": &"triangle",
		"gain": 0.36,
		"notes": [[160.0, 280.0, 0.07], [310.0, 360.0, 0.05]],
	},
	&"door_close": {
		"wave": &"triangle",
		"gain": 0.36,
		"notes": [[300.0, 180.0, 0.07], [150.0, 110.0, 0.05]],
	},
	&"door_break": {
		"wave": &"square",
		"gain": 0.36,
		"notes": [[260.0, 120.0, 0.05], [190.0, 90.0, 0.06], [130.0, 65.0, 0.09]],
	},
	&"grenade_blast": {
		"wave": &"square",
		"gain": 0.42,
		"notes": [[480.0, 110.0, 0.06], [140.0, 55.0, 0.16]],
	},
	&"chest_open": {
		"wave": &"sine",
		"gain": 0.38,
		"notes": [[587.33, 587.33, 0.05], [880.0, 1174.66, 0.11]],
	},
	&"hazard_hit": {
		"wave": &"square",
		"gain": 0.34,
		"notes": [[620.0, 420.0, 0.04], [520.0, 260.0, 0.04], [380.0, 180.0, 0.06]],
	},
	&"aim_toggle": {
		"wave": &"sine",
		"gain": 0.28,
		"notes": [[740.0, 880.0, 0.04]],
	},
	&"enemy_wake": {
		"wave": &"triangle",
		"gain": 0.36,
		"notes": [[380.0, 680.0, 0.07]],
	},
	&"acid_place": {
		"wave": &"triangle",
		"gain": 0.36,
		"notes": [[1150.0, 190.0, 0.055], [320.0, 760.0, 0.035], [540.0, 150.0, 0.045]],
	},
	&"acid_expire": {
		"wave": &"square",
		"gain": 0.16,
		"notes": [[1700.0, 970.0, 0.03], [1430.0, 810.0, 0.025], [960.0, 430.0, 0.02]],
	},
	&"sawblade_move": {
		"wave": &"square",
		"gain": 0.18,
		"notes": [[135.0, 260.0, 0.03], [140.0, 270.0, 0.03], [145.0, 230.0, 0.03]],
	},
	&"boss_door_seal": {
		"wave": &"square",
		"gain": 0.38,
		"notes": [[330.0, 110.0, 0.055], [155.0, 52.0, 0.19]],
	},
	&"hazard_warn": {
		"wave": &"sine",
		"gain": 0.30,
		"notes": [[320.0, 440.0, 0.05], [440.0, 560.0, 0.05]],
	},
	&"hazard_on": {
		"wave": &"square",
		"gain": 0.32,
		"notes": [[540.0, 360.0, 0.05], [360.0, 240.0, 0.07]],
	},
	&"crate_break": {
		"wave": &"square",
		"gain": 0.34,
		"notes": [[720.0, 300.0, 0.03], [420.0, 160.0, 0.04], [240.0, 90.0, 0.07]],
	},
	&"charge_release": {
		"wave": &"square",
		"gain": 0.40,
		"notes": [[640.0, 180.0, 0.08], [180.0, 75.0, 0.10]],
	},
	## Short low wooden knock: lower and duller than enemy_hit, one segment unlike crate_break.
	&"crate_hit": {
		"wave": &"triangle",
		"gain": 0.44,
		"notes": [[210.0, 120.0, 0.06]],
	},
	## 8-bit crackling fire cue played when a locked room's miniboss appears.
	&"miniboss_spawn": {
		"wave": &"square",
		"gain": 0.36,
		"notes": [
			[190.0, 520.0, 0.05],
			[340.0, 140.0, 0.04],
			[480.0, 210.0, 0.05],
			[260.0, 95.0, 0.08],
		],
	},
}

static var _cache: Dictionary[StringName, AudioStream] = {}


static func ids() -> Array[StringName]:
	return IDS.duplicate()


static func has_sound(id: StringName) -> bool:
	return _DEFINITIONS.has(id)


## Returns the cached AudioStream for `id`, or null if `id` is unknown.
static func stream_for(id: StringName) -> AudioStream:
	if not _DEFINITIONS.has(id):
		return null
	if _cache.has(id):
		return _cache[id]
	var definition: Variant = _DEFINITIONS[id]
	var stream: AudioStream = null
	if definition is String:
		stream = load(definition) as AudioStream
	elif definition is Dictionary:
		stream = _synthesize_wav(definition)
	if stream != null:
		_cache[id] = stream
	return stream


static func _synthesize_wav(spec: Dictionary) -> AudioStreamWAV:
	var wave: StringName = spec.get("wave", &"sine")
	var gain: float = clampf(float(spec.get("gain", 0.35)), 0.0, 1.0)
	var notes: Array = spec.get("notes", [])

	var total_samples := 0
	for note: Array in notes:
		total_samples += maxi(1, int(round(float(note[2]) * float(MIX_RATE))))

	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var sample_index := 0
	var phase := 0.0
	var fade_in := maxi(1, int(round(0.005 * float(MIX_RATE))))
	var fade_out := maxi(1, int(round(0.015 * float(MIX_RATE))))

	for note: Array in notes:
		var start_hz := float(note[0])
		var end_hz := float(note[1])
		var count := maxi(1, int(round(float(note[2]) * float(MIX_RATE))))
		var denom := float(maxi(count - 1, 1))
		for i in count:
			var t := float(i) / denom
			var freq := lerpf(start_hz, end_hz, t)
			phase = fmod(phase + TAU * freq / float(MIX_RATE), TAU)
			var raw := _sample_wave(wave, phase)
			var env := 1.0
			if i < fade_in:
				env = minf(env, float(i) / float(fade_in))
			var remaining := count - 1 - i
			if remaining < fade_out:
				env = minf(env, float(remaining) / float(fade_out))
			var pcm := int(clampf(raw * env * gain * 32767.0, -32767.0, 32767.0))
			data.encode_s16(sample_index * 2, pcm)
			sample_index += 1

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream


static func _sample_wave(wave: StringName, phase: float) -> float:
	if wave == &"square":
		return 1.0 if phase < PI else -1.0
	if wave == &"triangle":
		var u := phase / TAU
		return 4.0 * absf(u - 0.5) - 1.0
	return sin(phase)
