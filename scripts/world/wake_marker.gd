class_name WakeMarker
extends Node2D
## Small bone-colored "!" drawn above an enemy for the single turn it wakes.
##
## Updates only on wake, death, and turn boundaries — never in _process.
## Transient visual state only; never persisted in saves.

const OUTLINE_COLOR := Color("#14151c") # Void
const MARK_COLOR := Color("#d9cfc1") # Bone

const STEM_WIDTH := 2
const STEM_HEIGHT := 4
const DOT_GAP := 1
const DOT_HEIGHT := 2
const OUTLINE_PX := 1
## Gap above the top edge of the 24x24 enemy sprite, in art pixels.
const GAP_ABOVE_SPRITE := 1

var _entity: DamageableEntity
var _turns: TurnManager
var _extra_gap: int = 0
var _show_until_turn: int = -1


func _ready() -> void:
	z_index = 2
	sync_orientation()
	_update_visibility()


## Attaches to an enemy and TurnManager so the marker appears for the turn the enemy wakes.
func bind(entity: DamageableEntity, turns: TurnManager, extra_gap: int = 0) -> void:
	_disconnect()
	_entity = entity
	_turns = turns
	_extra_gap = maxi(extra_gap, 0)
	_show_until_turn = -1
	if _entity != null:
		if _entity.has_signal(&"woke_up"):
			_entity.connect(&"woke_up", _on_woke_up)
		_entity.died.connect(_on_died)
	if _turns != null:
		_turns.turn_started.connect(_on_turn_changed)
		_turns.turn_ended.connect(_on_turn_changed)
	_update_visibility()
	queue_redraw()


## Counter-rotates against the parent sprite so the "!" stays upright above it.
func sync_orientation() -> void:
	var parent_2d := get_parent() as Node2D
	if parent_2d != null:
		rotation = -parent_2d.rotation


func _exit_tree() -> void:
	_disconnect()


func _disconnect() -> void:
	if _entity != null:
		if _entity.has_signal(&"woke_up") and _entity.is_connected(&"woke_up", _on_woke_up):
			_entity.disconnect(&"woke_up", _on_woke_up)
		if _entity.died.is_connected(_on_died):
			_entity.died.disconnect(_on_died)
	if _turns != null:
		if _turns.turn_started.is_connected(_on_turn_changed):
			_turns.turn_started.disconnect(_on_turn_changed)
		if _turns.turn_ended.is_connected(_on_turn_changed):
			_turns.turn_ended.disconnect(_on_turn_changed)


func _on_woke_up(_source: Variant = null) -> void:
	if _entity == null or not _entity.is_alive():
		return
	if _turns == null:
		_show_until_turn = 0
	else:
		# Pre-turn wakes (e.g. ranged shot noise or door toggle before submit_action finishes)
		# belong to the turn about to resolve, so keep the marker through that turn.
		_show_until_turn = _turns.get_turn() + (1 if _turns.is_waiting_for_player() else 0)
	sync_orientation()
	_update_visibility()
	queue_redraw()


func _on_turn_changed(_turn: int) -> void:
	_update_visibility()
	queue_redraw()


func _on_died() -> void:
	_show_until_turn = -1
	_update_visibility()
	queue_redraw()


func _update_visibility() -> void:
	if _entity == null or not _entity.is_alive() or _show_until_turn < 0:
		visible = false
		return
	var current_turn := _turns.get_turn() if _turns != null else 0
	visible = current_turn <= _show_until_turn


func _draw() -> void:
	if not visible:
		return
	var outer_width := STEM_WIDTH + OUTLINE_PX * 2
	var outer_height := STEM_HEIGHT + DOT_GAP + DOT_HEIGHT + OUTLINE_PX * 2
	@warning_ignore("integer_division")
	var left := -(outer_width / 2)
	@warning_ignore("integer_division")
	var top := -(WorldConfig.TILE_SIZE / 2) - GAP_ABOVE_SPRITE - _extra_gap - outer_height
	draw_rect(Rect2(left, top, outer_width, outer_height), OUTLINE_COLOR, true)
	draw_rect(Rect2(left + OUTLINE_PX, top + OUTLINE_PX, STEM_WIDTH, STEM_HEIGHT), MARK_COLOR, true)
	draw_rect(
		Rect2(
			left + OUTLINE_PX,
			top + OUTLINE_PX + STEM_HEIGHT + DOT_GAP,
			STEM_WIDTH,
			DOT_HEIGHT
		),
		MARK_COLOR,
		true
	)
