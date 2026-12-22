class_name EndingScreen
extends ColorRect

signal restart_requested
signal share_requested

const ANTICHRIST_FRAMES := 3
const ANTICHRIST_HOLD_SECONDS := 0.5
const ANTICHRIST_SHIFT_SECONDS := 1.0
const _DEFAULT_BG := Color(0.04, 0.05, 0.09, 0.95)
const _HELLSCAPE_BG := Color(0.11, 0.03, 0.06, 0.96)

var _emblem := TextureRect.new()
var _pips := HBoxContainer.new()
var _antichrist_atlas: AtlasTexture
var _sequence_tween: Tween
var _ending_kind := EndingRules.Kind.CALL_OF_AID


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	color = _DEFAULT_BG

	_antichrist_atlas = AtlasTexture.new()
	_antichrist_atlas.atlas = load(WorldConfig.ANTICHRIST_TEXTURE)
	_set_antichrist_frame(0.0)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	center.add_child(column)
	column.add_theme_constant_override(&"separation", 96)

	_emblem.name = "Emblem"
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_emblem.custom_minimum_size = Vector2.ONE * WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE * 3
	column.add_child(_emblem)

	_pips.name = "Floors"
	_pips.alignment = BoxContainer.ALIGNMENT_CENTER
	_pips.add_theme_constant_override(&"separation", 16)
	column.add_child(_pips)
	for i in CombatConfig.BOSS_FLOOR:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2.ONE * 36
		pip.color = Color("#d9cfc1")
		_pips.add_child(pip)
		var hole := ColorRect.new()
		hole.color = Color("#14151c")
		pip.add_child(hole)
		hole.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	column.add_child(buttons)

	ConfirmPopup.add_icon(
		buttons, "ShareButton", WorldConfig.BUTTON_SHARE_TEXTURE, share_requested.emit
	)
	ConfirmPopup.add_icon(
		buttons, "RestartButton", WorldConfig.RESTART_TEXTURE, restart_requested.emit
	)


func open(kind: EndingRules.Kind, floors: Sanctification) -> void:
	if _sequence_tween != null:
		_sequence_tween.kill()
		_sequence_tween = null
	_ending_kind = kind
	color = _DEFAULT_BG
	_emblem.modulate = Color.WHITE
	if kind == EndingRules.Kind.ANTICHRIST:
		_set_antichrist_frame(0.0)
		_emblem.texture = _antichrist_atlas
		_sequence_tween = create_tween()
		_sequence_tween.tween_interval(ANTICHRIST_HOLD_SECONDS)
		_sequence_tween.tween_method(
			_set_antichrist_frame, 0.0, float(ANTICHRIST_FRAMES - 1), ANTICHRIST_SHIFT_SECONDS
		)
		_sequence_tween.parallel().tween_property(
			self, ^"color", _HELLSCAPE_BG, ANTICHRIST_SHIFT_SECONDS
		)
	else:
		var shepherd := kind == EndingRules.Kind.SHEPHERD
		_emblem.texture = load(WorldConfig.SHEPHERD_TEXTURE if shepherd else WorldConfig.AID_TEXTURE)
	for pip in _pips.get_children():
		pip.get_child(0).visible = not floors.is_sanctified(pip.get_index() + 1)
	show()


func ending_kind() -> EndingRules.Kind:
	return _ending_kind


## Index of the Antichrist sequence frame on screen (0 false all-clear, 1 corrupting, 2 hellscape).
func antichrist_frame() -> int:
	if _antichrist_atlas == null:
		return 0
	return int(_antichrist_atlas.region.position.x) / WorldConfig.TILE_SIZE


func _set_antichrist_frame(progress: float) -> void:
	var frame := clampi(roundi(progress), 0, ANTICHRIST_FRAMES - 1)
	_antichrist_atlas.region = Rect2(
		frame * WorldConfig.TILE_SIZE, 0, WorldConfig.TILE_SIZE, WorldConfig.TILE_SIZE
	)
