extends GutTest
## F4 shows the balance table in debug builds only, and never takes a turn.

const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport
var main: Node2D
var panel: TunablesPanel


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	main = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(main)
	panel = main.get_node("Hud/TunablesPanel")


func _press_f4() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F4
		event.pressed = pressed
		viewport.push_input(event)


func test_f4_toggles_the_grouped_table_without_a_turn() -> void:
	assert_false(panel.visible, "starts hidden")
	_press_f4()
	await wait_process_frames(3)
	assert_true(panel.visible)

	var texts: Array[String] = []
	for label: Label in panel.find_children("*", "Label", true, false):
		texts.append(label.text)
		var rect := label.get_global_rect()
		assert_true(rect.position.x >= 0 and rect.end.x <= SCREEN.x, "%s fits" % label.text)
	for entry in Tunables.entries():
		for key: String in ["group", "name", "source"]:
			assert_has(texts, entry[key])
	assert_has(texts, "2, 2, 3, 3, 4, 4, 5, 5, 6, 6", "demon count per floor")

	var scroll: ScrollContainer = panel.find_child("Scroll", true, false)
	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.size.y, "the table scrolls")

	_press_f4()
	assert_false(panel.visible)
	assert_eq(main.turns.get_turn(), 0)


func test_f4_does_nothing_in_release() -> void:
	panel.enabled = false
	_press_f4()
	assert_false(panel.visible)
