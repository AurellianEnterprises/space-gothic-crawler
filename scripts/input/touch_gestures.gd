class_name TouchGestures
extends Node
## Turns touches on the play field into InputMap actions.
##
## Follows one finger at a time and decides when it lifts. Touches on the
## on-screen buttons never get here, because the GUI handles them first.

const _NO_FINGER := -1

## The node taps are measured from. Without one, the screen center is used.
var player_node: CanvasItem

var _finger: int = _NO_FINGER
var _start: Vector2


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.pressed:
		if _finger == _NO_FINGER:
			_finger = touch.index
			_start = touch.position
	elif touch.index == _finger:
		_finger = _NO_FINGER
		if touch.canceled:
			return
		var action := GestureClassifier.classify(_start, touch.position, _player_position())
		if action != &"":
			GameActions.fire(action)


func _notification(what: int) -> void:
	# The finger may lift while another app is in front, and we'd never hear of it.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_finger = _NO_FINGER


func _player_position() -> Vector2:
	if is_instance_valid(player_node):
		return player_node.get_global_transform_with_canvas().origin
	return get_viewport().get_visible_rect().get_center()
