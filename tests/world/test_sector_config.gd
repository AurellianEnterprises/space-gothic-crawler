extends GutTest

const ORDER: Array[StringName] = [
	&"docking", &"habitation", &"foundry", &"hydroponics", &"reliquary",
	&"security", &"research", &"reactor", &"command", &"cathedral",
]
const RESERVED: Array[Color] = [
	Color("#ff3b4e"), Color("#5aaeff"), Color("#5fe08a"), Color("#ffcf5a"),
]


func test_has_ten_sectors_in_the_design_order() -> void:
	assert_eq(SectorConfig.SECTORS.size(), 10)
	for floor_number in range(1, 11):
		assert_eq(SectorConfig.for_floor(floor_number)["id"], ORDER[floor_number - 1])


func test_every_icon_exists_and_is_22_pixels() -> void:
	for sector: Dictionary in SectorConfig.SECTORS:
		var path: String = sector["icon"]
		assert_true(path.begins_with("res://assets/placeholder/"), path)
		assert_true(path.get_file().contains("placeholder"), path)
		assert_true(ResourceLoader.exists(path), path)
		var icon: Texture2D = load(path)
		assert_eq(icon.get_size(), Vector2(22, 22), path)


func test_every_sector_has_its_own_floor_tint_and_icon() -> void:
	var tints := {}
	var icons := {}
	for sector: Dictionary in SectorConfig.SECTORS:
		tints[sector["floor_tint"]] = true
		icons[sector["icon"]] = true
	assert_eq(tints.size(), 10)
	assert_eq(icons.size(), 10)


func test_tints_are_muted_and_avoid_reserved_colors() -> void:
	for sector: Dictionary in SectorConfig.SECTORS:
		for key: String in ["floor_tint", "wall_tint"]:
			var tint: Color = sector[key]
			assert_true(tint.a == 1.0, "%s %s is opaque" % [sector["id"], key])
			# Every channel stays light, so the tint only shifts the hue of the dark tiles.
			assert_gte(minf(tint.r, minf(tint.g, tint.b)), 0.5, "%s %s" % [sector["id"], key])
			assert_lte(maxf(tint.r, maxf(tint.g, tint.b)), 1.0, "%s %s" % [sector["id"], key])
			for reserved: Color in RESERVED:
				assert_ne(tint, reserved)


func test_floors_out_of_range_clamp_to_the_ends() -> void:
	assert_eq(SectorConfig.for_floor(0), SectorConfig.SECTORS[0])
	assert_eq(SectorConfig.for_floor(11), SectorConfig.SECTORS[9])
