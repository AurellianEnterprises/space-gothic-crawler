class_name CurrencyPopup
extends Node2D
## A brief "+N" and skull token that rises above a cell and fades, showing currency gained.
## Holds no game state, ignores input and frees itself when it has faded.

const SECONDS := 0.9
const _RISE := 8.0
const _START_OFFSET := Vector2(0.0, -14.0)
const _FONT_SIZE := 8
const _ICON_SCALE := 0.45
const _TEXT_COLOR := Color(0.95, 0.9, 0.78)

var amount: int
var _label: Label
var _icon: Sprite2D


func _init(cell: Vector2i, gained: int) -> void:
	amount = gained
	name = "CurrencyPopup"
	z_index = 10
	position = WorldConfig.cell_center(cell) + _START_OFFSET
	_label = Label.new()
	_label.text = "+%d" % gained
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override(&"font_size", _FONT_SIZE)
	_label.add_theme_color_override(&"font_color", _TEXT_COLOR)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 2)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	_icon = Sprite2D.new()
	_icon.texture = load(WorldConfig.CURRENCY_ICON_TEXTURE)
	_icon.scale = Vector2.ONE * _ICON_SCALE
	add_child(_icon)


func _ready() -> void:
	# Center the "+N" and the skull together over the cell.
	var text_size := _label.get_minimum_size()
	var icon_width := WorldConfig.TILE_SIZE * _ICON_SCALE
	var total := text_size.x + icon_width
	_label.size = text_size
	_label.position = Vector2(-total * 0.5, -text_size.y * 0.5)
	_icon.position = Vector2(-total * 0.5 + text_size.x + icon_width * 0.5, 0.0)
	var tween := create_tween()
	tween.tween_property(self, ^"position:y", position.y - _RISE, SECONDS)
	tween.parallel().tween_property(self, ^"modulate:a", 0.0, SECONDS)
	tween.tween_callback(queue_free)


func get_text() -> String:
	return _label.text


func get_icon_texture() -> Texture2D:
	return _icon.texture
