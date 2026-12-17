class_name SoundService
extends Node
## Single entry point for playing short game sound effects.
##
## Uses a small pool of AudioStreamPlayers so simultaneous cues do not cut each
## other off. Respects `muted` and `volume` (0..1, default 0.7), ignores unknown
## ids, records played ids in `last_played` for tests, and waits for the first
## user gesture on Web builds so browsers never log autoplay errors before a tap.

signal playback_unlocked

const DEFAULT_POOL_SIZE := 8
const _SILENT_DB := -80.0

@export_range(1, 32) var pool_size: int = DEFAULT_POOL_SIZE

## When true, play() does nothing and any active players stop immediately.
var muted: bool = false:
	set(value):
		muted = value
		if muted:
			stop_all()

## Linear volume in [0.0, 1.0]. Starts on at 70% per owner default.
var volume: float = SoundConfig.DEFAULT_VOLUME:
	set(value):
		volume = clampf(value, 0.0, 1.0)
		_apply_volume()

## When true, playback stays silent until the first user press gesture.
## Enabled automatically on Web exports where browsers block audio autoplay.
var require_gesture_unlock: bool = OS.has_feature("web"):
	set(value):
		require_gesture_unlock = value
		_unlocked = not require_gesture_unlock

## Ordered list of sound ids played (for tests).
var last_played: Array[StringName] = []

var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _unlocked: bool = not OS.has_feature("web")


func _ready() -> void:
	_unlocked = not require_gesture_unlock
	_build_pool()


func _input(event: InputEvent) -> void:
	if _unlocked:
		return
	if _is_unlock_gesture(event):
		_unlocked = true
		playback_unlocked.emit()


## True when playback is unlocked (always true off Web; on Web, after first tap/click/key).
func is_unlocked() -> bool:
	return _unlocked or not require_gesture_unlock


## Plays the sound mapped to `id`. Returns true when played, false if muted,
## waiting for a web unlock gesture, or `id` is unknown.
func play(id: StringName) -> bool:
	if muted or not is_unlocked():
		return false
	var stream := SoundConfig.stream_for(id)
	if stream == null:
		return false
	if _players.is_empty():
		_build_pool()
	var player := _acquire_player()
	player.stream = stream
	player.volume_db = _volume_db()
	if player.is_inside_tree():
		player.play()
	last_played.append(id)
	return true


## Stops every player in the pool.
func stop_all() -> void:
	for player in _players:
		if player.playing:
			player.stop()


## Clears `last_played` history (for tests).
func clear_history() -> void:
	last_played.clear()


## Returns the pooled AudioStreamPlayer nodes (for tests).
func get_players() -> Array[AudioStreamPlayer]:
	return _players.duplicate()


func _build_pool() -> void:
	if not _players.is_empty():
		return
	var count := maxi(pool_size, 1)
	var db := _volume_db()
	for i in count:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		player.volume_db = db
		add_child(player)
		_players.append(player)


func _acquire_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	var player := _players[_next_player % _players.size()]
	_next_player = (_next_player + 1) % _players.size()
	return player


func _apply_volume() -> void:
	var db := _volume_db()
	for player in _players:
		player.volume_db = db


func _volume_db() -> float:
	return _SILENT_DB if volume <= 0.0 else linear_to_db(volume)


static func _is_unlock_gesture(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo
	return false
