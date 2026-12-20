class_name TouchGestures
extends Node
## Turns touches on the play field into InputMap actions.
##
## Follows one finger at a time and decides when it lifts. Touches on the
## on-screen buttons never get here, because the GUI handles them first.

## Emitted for dungeon grid taps that aren't handled as turns.
signal tile_tapped(cell: Vector2i)

const _NO_FINGER := -1

## The node taps are measured from. Without one, the screen center is used.
var player_node: CanvasItem
## The world node whose canvas transform maps screen taps to grid cells.
var world_node: CanvasItem
## Let an interaction on the occupied tile take priority over tap-to-turn.
var tap_own_tile := false

var _finger: int = _NO_FINGER
var _start: Vector2
var _mouse_down := false
var _mouse_start: Vector2


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if touch.pressed:
			if _finger == _NO_FINGER:
				_finger = touch.index
				_start = touch.position
		elif touch.index == _finger:
			_finger = _NO_FINGER
			if touch.canceled:
				return
			_finish_pointer(_start, touch.position)
		return
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT:
		if mouse.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mouse.pressed:
			_mouse_down = true
			_mouse_start = mouse.position
		elif _mouse_down:
			_mouse_down = false
			_finish_pointer(_mouse_start, mouse.position)


func _finish_pointer(start: Vector2, end: Vector2) -> void:
	var player_pos := _player_position()
	var tile_px := _tile_size_px()
	if (tap_own_tile and GestureClassifier.is_tap(start, end)
			and GestureClassifier.is_on_knight_tile(start, player_pos, tile_px)):
		tile_tapped.emit(GestureClassifier.screen_to_cell(
			player_pos, world_node.get_global_transform_with_canvas()
		))
		return
	var action := GestureClassifier.classify(start, end, player_pos, tile_px)
	if action != &"":
		GameActions.fire(action)
	elif (
		GestureClassifier.is_tap(start, end)
		and is_instance_valid(world_node)
		and not GestureClassifier.is_on_knight_tile(start, player_pos, tile_px)
	):
		tile_tapped.emit(
			GestureClassifier.screen_to_cell(
				start, world_node.get_global_transform_with_canvas()
			)
		)


func _notification(what: int) -> void:
	# The finger may lift while another app is in front, and we'd never hear of it.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_finger = _NO_FINGER
		_mouse_down = false


func _player_position() -> Vector2:
	if is_instance_valid(player_node):
		return player_node.get_global_transform_with_canvas().origin
	return get_viewport().get_visible_rect().get_center()


func _tile_size_px() -> float:
	if is_instance_valid(world_node):
		var scale_x := world_node.get_global_transform_with_canvas().get_scale().x
		if scale_x > 0.0:
			return scale_x * WorldConfig.TILE_SIZE
	return GestureClassifier.DEFAULT_TILE_PX
