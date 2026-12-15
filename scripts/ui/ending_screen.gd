class_name EndingScreen
extends ColorRect

signal restart_requested

var _emblem := TextureRect.new()
var _pips := HBoxContainer.new()


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	color = Color(0.04, 0.05, 0.09, 0.95)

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
	var button := TextureButton.new()
	button.name = "RestartButton"
	button.texture_normal = load(WorldConfig.RESTART_TEXTURE)
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2.ONE * InputConfig.BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Without this, Space and the arrow keys could also operate the button.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(restart_requested.emit)
	button.button_down.connect(button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	button.button_up.connect(button.set_modulate.bind(Color.WHITE))
	column.add_child(button)


func open(kind: EndingRules.Kind, floors: Sanctification) -> void:
	var shepherd := kind == EndingRules.Kind.SHEPHERD
	_emblem.texture = load(WorldConfig.SHEPHERD_TEXTURE if shepherd else WorldConfig.AID_TEXTURE)
	for pip in _pips.get_children():
		pip.get_child(0).visible = not floors.is_sanctified(pip.get_index() + 1)
	show()
