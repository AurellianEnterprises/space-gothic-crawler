class_name ControlHints
extends Control
## Wordless first-floor hints. With an input node watched, a ghost hand first taps a
## highlighted move tile until the knight first moves by tapping one; it hides while no
## move tiles are highlighted (aim mode).
## Then it loops a swipe until the knight first moves by swipe or key, then a tap until
## the knight first turns. The melee button pulses the first time an awake enemy stands
## next to the knight, until the player attacks. The action point row pulses once, the
## first time action points run out. The ranged button pulses while an enemy is in the
## ranged cone, until aim mode is first opened.
##
## Driven by the turn manager's player_acted signal and calls from Main; nothing polls
## game state. Never catches touches and never covers the action buttons.

enum Hint { NONE, SWIPE, TAP, TAP_MOVE }

const MOVE := &"move"
const TURN := &"turn"
const MELEE := &"melee"
const TAP_MOVE := &"tap_move"
const AP_OUT := &"ap_out"
const AIM := &"aim"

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
var _enemy_in_cone := false
var _turns: TurnManager
var _input: PlayerInput
var _melee_button: CanvasItem
var _ranged_button: CanvasItem
var _ap_indicator: CanvasItem
var _ranged_tween: Tween
var _ap_tween: Tween
var _hand: TextureRect
var _hand_tween: Tween
var _pulse_tween: Tween
var _hint := Hint.NONE
var _has_tap_target := false
## Screen offset of the tap-move target tile's center from the knight (the screen center).
var _tap_offset := Vector2.ZERO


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


func is_ranged_pulsing() -> bool:
	return _ranged_tween != null


func is_ap_pulsing() -> bool:
	return _ap_tween != null and _ap_tween.is_valid() and _ap_tween.is_running()


## The button to pulse while an enemy is in the ranged cone.
func set_ranged_button(button: CanvasItem) -> void:
	_stop_ranged_pulse()
	_ranged_button = button
	_update()


## The action point row to pulse the first time action points run out.
func set_ap_indicator(indicator: CanvasItem) -> void:
	_ap_indicator = indicator


## Listens to the input node, to tell tile-tap moves from other moves and to see aim mode open.
func watch_input(input: PlayerInput) -> void:
	if _input != null and _input.ranged_aiming_toggled.is_connected(_on_aiming_toggled):
		_input.ranged_aiming_toggled.disconnect(_on_aiming_toggled)
	_input = input
	_input.ranged_aiming_toggled.connect(_on_aiming_toggled)
	_update()


## Points the tap-move hand at a highlighted move tile, given as the tile center's
## screen offset from the knight. Call whenever the movement highlights change.
func show_tap_target(offset: Vector2) -> void:
	var moved := not _has_tap_target or offset != _tap_offset
	_has_tap_target = true
	_tap_offset = offset
	if moved and _hint == Hint.TAP_MOVE:
		_show_hand(Hint.TAP_MOVE, true)
	_update()


## No move tiles are highlighted (aim mode, or nowhere to go): the tap-move hand hides.
func clear_tap_target() -> void:
	_has_tap_target = false
	_update()


## Whether an enemy stands in the knight's ranged cone right now.
func set_enemy_in_cone(in_cone: bool) -> void:
	_enemy_in_cone = in_cone
	_update()


## Call when action points change. Pulses the row once, the first time they hit zero.
func set_action_points(points: int) -> void:
	if points > 0 or not _is_active() or has_learned(AP_OUT):
		return
	_learned[AP_OUT] = true
	if _ap_indicator == null or not is_inside_tree():
		return
	_ap_tween = create_tween().set_loops(HintConfig.AP_PULSE_COUNT)
	_ap_tween.tween_property(_ap_indicator, ^"modulate", HintConfig.PULSE_TINT, HintConfig.PULSE_SECONDS)
	_ap_tween.tween_property(_ap_indicator, ^"modulate", Color.WHITE, HintConfig.PULSE_SECONDS)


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
	_enemy_in_cone = false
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
			_learned[TAP_MOVE if _input != null and _input.is_tap_moving() else MOVE] = true
		TurnAction.Type.TURN:
			_learned[TURN] = true
		TurnAction.Type.MELEE:
			_learned[MELEE] = true
		_:
			return
	_update()


func _on_aiming_toggled(active: bool) -> void:
	if not active:
		return
	_learned[AIM] = true
	_update()


func _is_active() -> bool:
	return enabled and _floor_index == HintConfig.FLOOR


func _update() -> void:
	var active := _is_active()
	var hint := Hint.NONE
	if active and _input != null and not has_learned(TAP_MOVE):
		# Only over a tile that is highlighted right now; hidden while aiming.
		hint = Hint.TAP_MOVE if _has_tap_target else Hint.NONE
	elif active and not has_learned(MOVE):
		hint = Hint.SWIPE
	elif active and not has_learned(TURN):
		hint = Hint.TAP
	_show_hand(hint)
	if active and _enemy_adjacent and not has_learned(MELEE):
		_start_pulse()
	else:
		_stop_pulse()
	if active and _enemy_in_cone and not has_learned(AIM):
		_start_ranged_pulse()
	else:
		_stop_ranged_pulse()


func _show_hand(hint: Hint, replace := false) -> void:
	if (hint == _hint and not replace) or _hand == null:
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


## Centers the hand a little above the middle of the screen, at rest. The tap-move
## hand sits on its target tile instead.
func _place_hand() -> void:
	var half := HintConfig.HAND_SIZE / 2.0
	var center := Vector2(0.0, -HintConfig.HAND_RAISE)
	if _hint == Hint.SWIPE:
		center.x = -HintConfig.SWIPE_DISTANCE / 2.0
	elif _hint == Hint.TAP_MOVE:
		center = _tap_offset
	_hand.set_anchors_preset(Control.PRESET_CENTER)
	_hand.offset_left = center.x - half
	_hand.offset_right = center.x + half
	_hand.offset_top = center.y - half
	_hand.offset_bottom = center.y + half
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


func _start_ranged_pulse() -> void:
	if _ranged_tween != null or _ranged_button == null or not is_inside_tree():
		return
	# modulate, not self_modulate: ActionButtons tints self_modulate while aiming.
	_ranged_tween = create_tween().set_loops()
	_ranged_tween.tween_property(
		_ranged_button, ^"modulate", HintConfig.PULSE_TINT, HintConfig.PULSE_SECONDS
	)
	_ranged_tween.tween_property(_ranged_button, ^"modulate", Color.WHITE, HintConfig.PULSE_SECONDS)


func _stop_ranged_pulse() -> void:
	if _ranged_tween == null:
		return
	_ranged_tween.kill()
	_ranged_tween = null
	if is_instance_valid(_ranged_button):
		_ranged_button.modulate = Color.WHITE
