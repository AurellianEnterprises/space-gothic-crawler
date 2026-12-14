class_name CurrencyCounter
extends MarginContainer
## Displays the run's kill currency as an icon and a plain number. Holds no game state.
##
## Placed in the top-right stack below the hearts and floor counter, clear of the
## debug overlay, the knight and the bottom action buttons.

## Keeps the counter below Hearts (y 120..240) and FloorCounter (y 250..~327).
const _TOP_MARGIN := 350
const _SIDE_MARGIN := 40
const _SEPARATION := 12
const _FONT_SIZE := 56
const _OUTLINE_SIZE := 12
const _NUMBER_COLOR := Color(0.85, 0.81, 0.76, 1.0)

var _row := HBoxContainer.new()
var _icon := TextureRect.new()
var _number := Label.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_constant_override(&"margin_top", _TOP_MARGIN)
	add_theme_constant_override(&"margin_right", _SIDE_MARGIN)

	_row.name = "Row"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_row.add_theme_constant_override(&"separation", _SEPARATION)
	add_child(_row)

	_icon.name = "Icon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.texture = load(WorldConfig.CURRENCY_ICON_TEXTURE)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.custom_minimum_size = Vector2.ONE * WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(_icon)

	_number.name = "Number"
	_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_number.add_theme_font_size_override(&"font_size", _FONT_SIZE)
	_number.add_theme_constant_override(&"outline_size", _OUTLINE_SIZE)
	_number.add_theme_color_override(&"font_color", _NUMBER_COLOR)
	_number.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_number.text = "0"
	_row.add_child(_number)


func show_total(total: int) -> void:
	_number.text = str(total)
