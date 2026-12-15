class_name SlotScreen
extends Node
## The start screen: three save slot cards. Tapping a card with a suspended run takes the
## save (read and delete) and resumes it; tapping an empty or unreadable card starts a new
## run in that slot. Main runs as a child of this node and hands control back when its
## restart buttons are pressed.

const MAIN_SCENE := "res://scenes/main.tscn"
const RUN_ICON := "res://assets/placeholder/slot_saved_floppy_placeholder.svg"
const EMPTY_ICON := "res://assets/placeholder/button_plus_placeholder.svg"
const _BACKGROUND := Color(0.05, 0.02, 0.04)
const _SPACING := 60
const _CARD_SIZE := Vector2(600, 260)
const _NUMBER_COLOR := Color(1, 0.84, 0.54, 1)

## Where the slot files live. Tests point this at a temp folder before adding the node.
var save_dir := SaveSlots.DEFAULT_DIR
var slots: SaveSlots
## The running Main, or null while the cards are shown.
var main: Node

var _cards_root: ColorRect
var _cards: Array[Button] = []


func _ready() -> void:
	slots = SaveSlots.new(save_dir)
	_build_cards()
	refresh()


## Redraws every card from the slot files on disk.
func refresh() -> void:
	var summaries := slots.list()
	for i in _cards.size():
		_show_card(_cards[i], summaries[i])


## Opens slot `index`: resumes its suspended run, or starts a new run there.
func open_slot(index: int) -> void:
	if main != null or not SaveSlots.is_valid_index(index):
		return
	var next: Node = load(MAIN_SCENE).instantiate()
	next.active_slot = index
	next.save_slots = slots
	var taken := slots.take(index)
	if taken["error"] == OK:
		next.resume_from(taken["snapshot"])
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
		number.add_theme_font_size_override(&"font_size", 96)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(number)

		column.add_child(button)
		_cards.append(button)


func _show_card(button: Button, summary: Dictionary) -> void:
	var icon: TextureRect = button.get_node("Row/Icon")
	var number: Label = button.get_node("Row/Number")
	if summary["is_empty"]:
		icon.texture = load(EMPTY_ICON)
		number.text = ""
		number.hide()
	else:
		icon.texture = load(RUN_ICON)
		number.text = str(summary["floor_index"])
		number.show()
