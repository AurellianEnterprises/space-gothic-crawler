class_name ControlHints
extends Control
## Wordless first-floor hints. A ghost hand loops a swipe until the knight first moves,
## then a tap until the knight first turns. The melee button pulses the first time an
## awake enemy stands next to the knight, until the player attacks.
##
## Driven by the turn manager's player_acted signal and calls from Main; nothing polls
## game state. Never catches touches and never covers the action buttons.

enum Hint { NONE, SWIPE, TAP }

const MOVE := &"move"
const TURN := &"turn"
const MELEE := &"melee"

## What the player has already done this session. Shared by every run, so a restart
## doesn't show a learned hint again. Not saved between sessions.
static var _learned := {}

## When false, nothing shows.
var enabled := HintConfig.ENABLED:
	set(value):
		enabled = value
		_update()

var _floor_index := 0
var _enemy_adjacent := false
var _turns: TurnManager
var _melee_button: CanvasItem
var _hand: TextureRect
var _hand_tween: Tween
var _pulse_tween: Tween
var _hint := Hint.NONE


## Forgets what the player has learned, as at the start of a session. For tests.
static func forget_learned() -> void:
	_learned.clear()


static func has_learned(what: StringName) -> bool:
	return _learned.has(what)


## The hand hint on screen now.
func current_hint() -> Hint:
	return _hint


func is_melee_pulsing() -> bool:
	return _pulse_tween != null


## The button to pulse when an enemy is in reach.
func set_melee_button(button: CanvasItem) -> void:
	_stop_pulse()
	_melee_button = button
	_update()


## Listens to a run's turn manager. Call again with each new run's manager.
func watch(turns: TurnManager) -> void:
	if _turns != null and _turns.player_acted.is_connected(_on_player_acted):
		_turns.player_acted.disconnect(_on_player_acted)
	_turns = turns
	_turns.player_acted.connect(_on_player_acted)


func set_floor(floor_index: int) -> void:
	_floor_index = floor_index
	_enemy_adjacent = false
	_update()


## Whether an awake enemy is next to the knight right now.
func set_enemy_adjacent(adjacent: bool) -> void:
	_enemy_adjacent = adjacent
	_update()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand = TextureRect.new()
	_hand.name = "Hand"
	_hand.texture = load(HintConfig.HAND_ICON)
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hand.modulate.a = HintConfig.HAND_ALPHA
	_hand.visible = false
	add_child(_hand)
	_update()


func _on_player_acted(action: TurnAction) -> void:
	match action.type:
		TurnAction.Type.MOVE:
			_learned[MOVE] = true
		TurnAction.Type.TURN:
			_learned[TURN] = true
		TurnAction.Type.MELEE:
			_learned[MELEE] = true
		_:
			return
	_update()


func _update() -> void:
	var active := enabled and _floor_index == HintConfig.FLOOR
	var hint := Hint.NONE
	if active and not has_learned(MOVE):
		hint = Hint.SWIPE
	elif active and not has_learned(TURN):
		hint = Hint.TAP
	_show_hand(hint)
	if active and _enemy_adjacent and not has_learned(MELEE):
		_start_pulse()
	else:
		_stop_pulse()


func _show_hand(hint: Hint) -> void:
	if hint == _hint or _hand == null:
		return
	_hint = hint
	if _hand_tween != null:
		_hand_tween.kill()
		_hand_tween = null
	_place_hand()
	_hand.visible = hint != Hint.NONE
	if hint == Hint.NONE:
		return
	_hand_tween = create_tween().set_loops()
	if hint == Hint.SWIPE:
		var start := _hand.position
		_hand_tween.tween_property(_hand, ^"modulate:a", HintConfig.HAND_ALPHA, 0.0)
		_hand_tween.tween_property(
			_hand, ^"position:x", start.x + HintConfig.SWIPE_DISTANCE, HintConfig.SWIPE_SECONDS
		).set_trans(Tween.TRANS_SINE)
		_hand_tween.tween_property(_hand, ^"modulate:a", 0.0, HintConfig.SWIPE_PAUSE_SECONDS)
		_hand_tween.tween_property(_hand, ^"position:x", start.x, 0.0)
	else:
		_hand_tween.tween_property(
			_hand, ^"scale", Vector2.ONE * HintConfig.TAP_SCALE, HintConfig.TAP_SECONDS
		)
		_hand_tween.tween_property(_hand, ^"scale", Vector2.ONE, HintConfig.TAP_SECONDS)
		_hand_tween.tween_interval(HintConfig.TAP_PAUSE_SECONDS)


## Centers the hand a little above the middle of the screen, at rest.
func _place_hand() -> void:
	var half := HintConfig.HAND_SIZE / 2.0
	var shift := -HintConfig.SWIPE_DISTANCE / 2.0 if _hint == Hint.SWIPE else 0.0
	_hand.set_anchors_preset(Control.PRESET_CENTER)
	_hand.offset_left = shift - half
	_hand.offset_right = shift + half
	_hand.offset_top = -HintConfig.HAND_RAISE - half
	_hand.offset_bottom = -HintConfig.HAND_RAISE + half
	_hand.pivot_offset = Vector2.ONE * half
	_hand.scale = Vector2.ONE
	_hand.modulate.a = HintConfig.HAND_ALPHA


func _start_pulse() -> void:
	if _pulse_tween != null or _melee_button == null or not is_inside_tree():
		return
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(
		_melee_button, ^"self_modulate", HintConfig.PULSE_TINT, HintConfig.PULSE_SECONDS
	)
	_pulse_tween.tween_property(_melee_button, ^"self_modulate", Color.WHITE, HintConfig.PULSE_SECONDS)


func _stop_pulse() -> void:
	if _pulse_tween == null:
		return
	_pulse_tween.kill()
	_pulse_tween = null
	if is_instance_valid(_melee_button):
		_melee_button.self_modulate = Color.WHITE
