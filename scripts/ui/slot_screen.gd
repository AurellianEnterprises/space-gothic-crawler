class_name SlotScreen
extends Node
## Saved cards resume without removing the save. Empty or unreadable cards start a
## fresh run. Only a confirmed trash button press deletes a save from this screen.

const MAIN_SCENE := "res://scenes/main.tscn"
const RUN_ICON := "res://assets/placeholder/slot_saved_floppy_placeholder.svg"
const EMPTY_ICON := "res://assets/placeholder/button_plus_placeholder.svg"
const DELETE_ICON := "res://assets/placeholder/button_delete_placeholder.svg"
const CHALLENGE_ICON := "res://assets/placeholder/button_restart_placeholder.svg"
const STREAK_ICON := "res://assets/placeholder/slot_streak_placeholder.svg"
const SHIELD_ICON := "res://assets/placeholder/slot_shield_wings_placeholder.svg"
const _BACKGROUND := Color(0.05, 0.02, 0.04)
const _SPACING := 60
const _CARD_SIZE := Vector2(540, 260)
const _NUMBER_COLOR := Color(1, 0.84, 0.54, 1)
const _STREAK_ICON_SIZE := 40
const _STREAK_ZERO_MODULATE := Color(0.55, 0.52, 0.58, 0.7)

## Where the slot files live. Tests point this at a temp folder before adding the node.
var save_dir := SaveSlots.DEFAULT_DIR
var slots: SaveSlots
## The running Main, or null while the cards are shown.
var main: Node

var _delete_popup := ConfirmPopup.new("Delete")
var _pending_slot := 0
var _delete_buttons: Array[TextureButton] = []
var _cards_root: ColorRect
var _cards: Array[Button] = []
var _gallery: PlaceholderGallery


func _ready() -> void:
	slots = SaveSlots.new(save_dir)
	_build_cards()
	if OS.has_feature("web") and PlaceholderGallery.requested(JavaScriptBridge.eval("window.location.search")):
		_open_gallery()
		return
	refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		if not OS.has_feature("web") and main == null and not _delete_popup.visible:
			_open_gallery()
			get_viewport().set_input_as_handled()


func _open_gallery() -> void:
	if _gallery != null:
		return
	_cards_root.hide()
	_gallery = PlaceholderGallery.new()
	_gallery.back_requested.connect(_close_gallery)
	add_child(_gallery)


func _close_gallery() -> void:
	_gallery.queue_free()
	_gallery = null
	refresh()
	_cards_root.show()


## Redraws every card from the slot files on disk.
func refresh() -> void:
	for i in _cards.size():
		# A valid wrapper can still contain an unreadable snapshot.
		var result := slots.read(i + 1)
		_show_card(i, result)


func _request_delete(index: int) -> void:
	if main == null and not _delete_popup.visible:
		_pending_slot = index
		_delete_popup.show()


func _confirm_delete() -> void:
	if slots.delete(_pending_slot):
		_show_card(_pending_slot - 1, slots.read(_pending_slot))


## Opens slot `index`: resumes its suspended run, or starts a new run there.
func open_slot(index: int, challenge := false) -> void:
	if main != null or _delete_popup.visible or not SaveSlots.is_valid_index(index):
		return
	var next: Node = load(MAIN_SCENE).instantiate()
	next.active_slot = index
	var storage := SaveSlots.new(save_dir, true) if challenge else slots
	next.save_slots = storage
	var saved := storage.read(index)
	if saved["error"] == OK:
		next.resume_from(saved["snapshot"])
	next.exit_requested.connect(_on_main_exit_requested)
	_cards_root.hide()
	main = next
	add_child(next)


## Card `index` (1..3) as a button, for tests.
func card(index: int) -> Button:
	return _cards[index - 1]


func _on_main_exit_requested() -> void:
	if main == null:
		return
	var old := main
	main = null
	remove_child(old)
	old.queue_free()
	refresh()
	_cards_root.show()


func _build_cards() -> void:
	_cards_root = ColorRect.new()
	_cards_root.name = "Cards"
	_cards_root.color = _BACKGROUND
	_cards_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cards_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_cards_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards_root.add_child(center)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", _SPACING)
	center.add_child(column)

	for index in range(1, SaveSlots.SLOT_COUNT + 1):
		var button := Button.new()
		button.name = "Slot%d" % index
		button.custom_minimum_size = Vector2(
			_CARD_SIZE.x, maxf(_CARD_SIZE.y, InputConfig.BUTTON_SIZE)
		)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(open_slot.bind(index))
		button.button_down.connect(button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
		button.button_up.connect(button.set_modulate.bind(Color.WHITE))

		var row := HBoxContainer.new()
		row.name = "Row"
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", 40)
		button.add_child(row)

		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * InputConfig.BUTTON_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)

		var number := Label.new()
		number.name = "Number"
		number.add_theme_color_override(&"font_color", _NUMBER_COLOR)
		number.add_theme_constant_override(&"outline_size", 12)
		number.add_theme_font_size_override(&"font_size", 80)
		number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(number)

		var streak_box := MarginContainer.new()
		streak_box.name = "StreakBox"
		streak_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		streak_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		streak_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		streak_box.add_theme_constant_override(&"margin_top", 14)
		streak_box.add_theme_constant_override(&"margin_right", 20)
		button.add_child(streak_box)

		var streak_row := HBoxContainer.new()
		streak_row.name = "StreakRow"
		streak_row.alignment = BoxContainer.ALIGNMENT_END
		streak_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		streak_row.add_theme_constant_override(&"separation", 8)
		streak_box.add_child(streak_row)

		var streak_icon := TextureRect.new()
		streak_icon.name = "StreakIcon"
		streak_icon.texture = load(STREAK_ICON)
		streak_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		streak_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		streak_icon.custom_minimum_size = Vector2.ONE * _STREAK_ICON_SIZE
		streak_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		streak_row.add_child(streak_icon)

		var streak_label := Label.new()
		streak_label.name = "Streak"
		streak_label.add_theme_color_override(&"font_color", _NUMBER_COLOR)
		streak_label.add_theme_constant_override(&"outline_size", 8)
		streak_label.add_theme_font_size_override(&"font_size", 40)
		streak_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		streak_row.add_child(streak_label)

		# Stored Shepherd shield: angel wings in the bottom-right corner, under the streak crown.
		var shield_box := MarginContainer.new()
		shield_box.name = "ShieldBox"
		shield_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		shield_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		shield_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		shield_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shield_box.add_theme_constant_override(&"margin_bottom", 14)
		shield_box.add_theme_constant_override(&"margin_right", 20)
		shield_box.hide()
		button.add_child(shield_box)

		var shield_icon := TextureRect.new()
		shield_icon.name = "ShieldIcon"
		shield_icon.texture = load(SHIELD_ICON)
		shield_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shield_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shield_icon.custom_minimum_size = Vector2.ONE * _STREAK_ICON_SIZE
		shield_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shield_box.add_child(shield_icon)

		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
		column.add_child(line)
		line.add_child(button)
		var replay := ConfirmPopup.add_icon(
			line, "Challenge%d" % index, CHALLENGE_ICON, open_slot.bind(index, true)
		)
		replay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var trash := ConfirmPopup.add_icon(
			line, "Delete%d" % index, DELETE_ICON, _request_delete.bind(index)
		)
		trash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_delete_buttons.append(trash)
		_cards.append(button)

	_cards_root.add_child(_delete_popup)
	_delete_popup.confirmed.connect(_confirm_delete)


func _show_card(i: int, result: Dictionary) -> void:
	var button := _cards[i]
	_delete_buttons[i].visible = result["error"] == OK
	var icon: TextureRect = button.get_node("Row/Icon")
	var number: Label = button.get_node("Row/Number")
	if result["error"] != OK:
		icon.texture = load(EMPTY_ICON)
		number.text = ""
		number.hide()
	else:
		icon.texture = load(RUN_ICON)
		number.text = str(result["floor_index"])
		number.show()
	var streak := slots.win_streak(i + 1)
	var streak_box: MarginContainer = button.get_node("StreakBox")
	var streak_label: Label = button.get_node("StreakBox/StreakRow/Streak")
	streak_label.text = str(streak)
	streak_box.modulate = Color.WHITE if streak > 0 else _STREAK_ZERO_MODULATE
	streak_box.show()
	var shield_box: MarginContainer = button.get_node("ShieldBox")
	shield_box.visible = slots.has_shield(i + 1)
