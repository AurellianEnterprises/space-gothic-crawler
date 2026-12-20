class_name ElevatorConfirmPopup
extends ConfirmPopup

var _current := Label.new()
var _next := Label.new()


func _init() -> void:
	var row := HBoxContainer.new()
	super("Elevator", row)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	var arrow := Control.new()
	arrow.name = "Down"
	arrow.custom_minimum_size = Vector2(64, 64)
	arrow.draw.connect(_draw_arrow.bind(arrow))
	_current.name = "CurrentFloor"
	_next.name = "NextFloor"
	row.add_child(_current)
	row.add_child(arrow)
	row.add_child(_next)
	for number: Label in [_current, _next]:
		number.add_theme_color_override(&"font_color", Color(1, 0.84, 0.54))
		number.add_theme_color_override(&"font_outline_color", Color.BLACK)
		number.add_theme_constant_override(&"outline_size", 12)
		number.add_theme_font_size_override(&"font_size", 56)


func open(floor_number: int) -> void:
	_current.text = str(floor_number)
	_next.text = str(floor_number + 1)
	show()


func _draw_arrow(arrow: Control) -> void:
	var center := arrow.size / 2.0
	for offset in [-20, 0]:
		var top := center + Vector2(0, offset)
		arrow.draw_polyline(PackedVector2Array([
			top + Vector2(-24, 0), top + Vector2(0, 18), top + Vector2(24, 0)
		]), Color("ffda87"), 8.0, true)
