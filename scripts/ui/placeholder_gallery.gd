class_name PlaceholderGallery
extends ColorRect
## Read-only art inspection. Only instantiated from the slot screen.

signal back_requested

const ROOT := "res://assets/placeholder/"
const TILE := WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE
const SHEETS := {
	WorldConfig.TILES_TEXTURE: ["Wall", "Floor", "Closed door", "Open door", "Broken door"],
	WorldConfig.CORRUPTION_TEXTURE: ["Light corruption", "Medium corruption", "Heavy corruption"],
	WorldConfig.STATION_EXPLOSION_TEXTURE: ["Hull breach", "Burst", "Wreckage"],
}

var _rows := VBoxContainer.new()


static func requested(search: String) -> bool:
	return "gallery=1" in search.trim_prefix("?").split("&")


func _ready() -> void:
	name = "PlaceholderGallery"
	color = Color("#14151c")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	var back := Button.new()
	back.name = "Back"
	back.text = "Back to slots"
	back.custom_minimum_size.y = TILE
	back.add_theme_font_size_override("font_size", 42)
	back.pressed.connect(back_requested.emit)
	column.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 24)
	scroll.add_child(_rows)
	_add_overlays()
	var groups := {"Warnings and hazards": [], "Characters": [], "World": [], "HUD and menus": []}
	# ResourceLoader resolves imported paths in the web export as well as the editor.
	var files := ResourceLoader.list_directory(ROOT)
	files.sort()
	for file in files:
		if file.ends_with("_placeholder.svg"):
			groups[_group(file.trim_suffix("_placeholder.svg"))].append(ROOT + file)
	for title: String in groups:
		var flow := _section(title)
		for path: String in groups[title]:
			_add_art(flow, path)


func _group(id: String) -> String:
	if id.begins_with("telegraph_") or id.begins_with("tile_") or id == "acid":
		return "Warnings and hazards"
	if id.begins_with("enemy_") or id in ["knight", "basic_demon", "carrier", "elite", "slow_swipe"]:
		return "Characters"
	for prefix in ["button_", "sector_", "heart_", "hud_", "slot_", "upgrade_"]:
		if id.begins_with(prefix) and not id.begins_with("upgrade_table"):
			return "HUD and menus"
	if id in ["action_point", "hint_hand", "game_over", "station_explosion"]:
		return "HUD and menus"
	return "World"


func _section(title: String) -> HFlowContainer:
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 44)
	heading.add_theme_color_override("font_color", Color("#b9a06a"))
	_rows.add_child(heading)
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("v_separation", 28)
	_rows.add_child(flow)
	return flow


func _card(flow: HFlowContainer, title: String, side: int) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = maxi(330, side)
	flow.add_child(box)
	var sample := Control.new()
	sample.custom_minimum_size = Vector2.ONE * side
	sample.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sample)
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 32)
	box.add_child(label)
	return sample


func _side(id: String) -> int:
	match id:
		"button_potion": return InputConfig.POTION_BUTTON_SIZE
		"slot_saved_floppy": return InputConfig.BUTTON_SIZE
		"slot_streak", "slot_shield_wings": return 40
		"action_point": return 64
		"hint_hand": return int(HintConfig.HAND_SIZE)
		"game_over", "station_explosion": return TILE * 3
	if id.begins_with("button_"):
		return InputConfig.BUTTON_SIZE
	if id.begins_with("sector_"):
		return 66
	return TILE


func _add_art(flow: HFlowContainer, path: String) -> void:
	var id := path.get_file().trim_suffix("_placeholder.svg")
	var titles: Array = SHEETS.get(path, [id.trim_prefix("enemy_").trim_prefix("tile_").capitalize()])
	var texture: Texture2D = load(path)
	for i in titles.size():
		var sample := _card(flow, titles[i], _side(id))
		if id.begins_with("telegraph_"):
			_add_floor(sample)
		var icon := TextureRect.new()
		icon.name = "Artwork"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if titles.size() > 1:
			var frame := AtlasTexture.new()
			frame.atlas = texture
			var size := WorldConfig.TILE_SIZE
			frame.region = Rect2(i * size, 0, size, size)
			icon.texture = frame
		else:
			icon.texture = texture
		sample.add_child(icon)


func _add_floor(sample: Control, cover := "") -> FloorView:
	var floor_view := FloorView.new()
	floor_view.scale = Vector2.ONE * WorldConfig.PIXEL_SCALE
	sample.add_child(floor_view)
	var grid := GridMapData.new(Vector2i.ONE, GridMapData.Cell.FLOOR)
	if not cover.is_empty():
		grid.cover[Vector2i.ZERO] = GridMapData.Cover[cover]
	floor_view.show_grid(grid)
	return floor_view


func _add_overlays() -> void:
	var flow := _section("Movement and cover")
	for title in ["Move", "Dash", "Aim", "Pillar", "Crate"]:
		var sample := _card(flow, title, TILE)
		if title in ["Pillar", "Crate"]:
			_add_floor(sample, title.to_upper())
			continue
		var floor_view := _add_floor(sample)
		var overlay := MovementRangeView.new()
		floor_view.add_child(overlay)
		match title:
			"Move": overlay.show_ranges([Vector2i.ZERO], [])
			"Dash": overlay.show_ranges([], [Vector2i.ZERO])
			"Aim": overlay.show_aim_cone([Vector2i.ZERO])
