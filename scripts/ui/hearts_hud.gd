class_name HeartsHud
extends MarginContainer
## The row of hearts in the top right corner. Holds no game state.
##
## The debug overlay uses the top left corner.

## Keeps the hearts clear of a phone's notch and rounded corners.
const _TOP_MARGIN := 120
const _SIDE_MARGIN := 40

var _row := HBoxContainer.new()
var _full: Texture2D = load(WorldConfig.HEART_FULL_TEXTURE)
var _half: Texture2D = load(WorldConfig.HEART_HALF_TEXTURE)
var _empty: Texture2D = load(WorldConfig.HEART_EMPTY_TEXTURE)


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
	_row.add_theme_constant_override(&"separation", 0)
	add_child(_row)


func show_health(half_hearts: int, max_half_hearts: int) -> void:
	var hearts := ceili(float(max_half_hearts) / CombatConfig.HALF_HEARTS_PER_HEART)
	while _row.get_child_count() < hearts:
		_row.add_child(_make_heart())
	for i in _row.get_child_count():
		var heart: TextureRect = _row.get_child(i)
		heart.visible = i < hearts
		var filled := half_hearts - i * CombatConfig.HALF_HEARTS_PER_HEART
		if filled >= CombatConfig.HALF_HEARTS_PER_HEART:
			heart.texture = _full
		elif filled > 0:
			heart.texture = _half
		else:
			heart.texture = _empty


func _make_heart() -> TextureRect:
	var heart := TextureRect.new()
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.custom_minimum_size = Vector2.ONE * WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE
	return heart
