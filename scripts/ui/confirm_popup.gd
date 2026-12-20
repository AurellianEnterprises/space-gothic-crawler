class_name ConfirmPopup
extends ColorRect
## Shared modal for restart and slot deletion. Add last to intercept outside taps.

signal confirmed
signal cancelled


func _init(action: String, header: Control = null) -> void:
	name = action + "Popup"
	color = Color(0.0, 0.0, 0.0, 0.6)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	if header == null:
		center.add_child(row)
	else:
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
		center.add_child(column)
		column.add_child(header)
		column.add_child(row)
	add_icon(row, "Confirm" + action, WorldConfig.BUTTON_CONFIRM_TEXTURE, _confirm)
	add_icon(row, "Cancel" + action, WorldConfig.BUTTON_CLOSE_TEXTURE, _cancel)


func _cancel() -> void:
	if is_visible_in_tree():
		hide()
		cancelled.emit()


func _confirm() -> void:
	if is_visible_in_tree():
		hide()
		confirmed.emit()


static func add_icon(parent: Control, id: String, icon: String, callback: Callable) -> TextureButton:
	var button := TextureButton.new()
	button.name = id
	button.texture_normal = load(icon)
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2.ONE * InputConfig.BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	button.button_down.connect(button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	button.button_up.connect(button.set_modulate.bind(Color.WHITE))
	parent.add_child(button)
	return button
