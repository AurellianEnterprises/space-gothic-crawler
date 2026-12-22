class_name ShareCard
extends RefCounted
## Renders an in-universe space-gothic mission debrief PNG and exports it.
##
## Uses pure CPU Image drawing (`fill_rect`) so it works identically on Web,
## mobile, desktop, and headless tests without GPU readback.

const CARD_WIDTH := 720
const CARD_HEIGHT := 960
const DEFAULT_EXPORT_DIR := "user://share_cards"
const OUTCOME_DEATH := -1

# Keep each bridge callback alive until its own share promise settles.
static var _pending_shares: Dictionary = {}
static var _share_id := 0

const _INSTALL_SHARE := """
window.shareDebriefPng = async (encoded, name, finish) => {
    let data;
    try {
        const bytes = Uint8Array.from(atob(encoded), c => c.charCodeAt(0));
        data = { files: [new File([bytes], name, {type: "image/png"})] };
        if (!navigator.share || !navigator.canShare?.(data)) {
            return finish("unsupported");
        }
    } catch {
        return finish("unsupported");
    }
    try {
        await navigator.share(data);
    } catch (error) {
        return finish(error?.name || "failed");
    }
    finish("shared");
};
"""

const _FONT_W := 5
const _FONT_H := 7
const _FONT: Dictionary[String, Array] = {
	" ": [0, 0, 0, 0, 0, 0, 0],
	"0": [14, 17, 19, 21, 25, 17, 14],
	"1": [4, 12, 4, 4, 4, 4, 14],
	"2": [14, 17, 1, 6, 8, 16, 31],
	"3": [30, 1, 1, 14, 1, 1, 30],
	"4": [2, 6, 10, 18, 31, 2, 2],
	"5": [31, 16, 30, 1, 1, 17, 14],
	"6": [14, 16, 30, 17, 17, 17, 14],
	"7": [31, 1, 2, 4, 8, 8, 8],
	"8": [14, 17, 17, 14, 17, 17, 14],
	"9": [14, 17, 17, 15, 1, 1, 14],
	"A": [14, 17, 17, 31, 17, 17, 17],
	"B": [30, 17, 17, 30, 17, 17, 30],
	"C": [14, 17, 16, 16, 16, 17, 14],
	"D": [28, 18, 17, 17, 17, 18, 28],
	"E": [31, 16, 16, 30, 16, 16, 31],
	"F": [31, 16, 16, 30, 16, 16, 16],
	"G": [14, 17, 16, 23, 17, 17, 14],
	"H": [17, 17, 17, 31, 17, 17, 17],
	"I": [14, 4, 4, 4, 4, 4, 14],
	"J": [7, 2, 2, 2, 18, 18, 12],
	"K": [17, 18, 20, 24, 20, 18, 17],
	"L": [16, 16, 16, 16, 16, 16, 31],
	"M": [17, 27, 21, 21, 17, 17, 17],
	"N": [17, 25, 21, 19, 17, 17, 17],
	"O": [14, 17, 17, 17, 17, 17, 14],
	"P": [30, 17, 17, 30, 16, 16, 16],
	"Q": [14, 17, 17, 17, 21, 18, 13],
	"R": [30, 17, 17, 30, 20, 18, 17],
	"S": [15, 16, 16, 14, 1, 1, 30],
	"T": [31, 4, 4, 4, 4, 4, 4],
	"U": [17, 17, 17, 17, 17, 17, 14],
	"V": [17, 17, 17, 17, 17, 10, 4],
	"W": [17, 17, 17, 21, 21, 27, 17],
	"X": [17, 17, 10, 4, 10, 17, 17],
	"Y": [17, 17, 10, 4, 4, 4, 4],
	"Z": [31, 1, 2, 4, 8, 16, 31],
	":": [0, 4, 4, 0, 4, 4, 0],
	"/": [1, 2, 2, 4, 8, 8, 16],
	"-": [0, 0, 0, 31, 0, 0, 0],
	".": [0, 0, 0, 0, 0, 12, 12],
	"#": [10, 31, 10, 10, 31, 10, 0],
}

const _EMBLEM_AID := [
	".....11.....",
	"....1221....",
	"...123321...",
	"....1221....",
	".....11.....",
	"..1..11..1..",
	".121.11.121.",
	"..1.1221.1..",
	"...122221...",
	"..11222211..",
	".1111111111.",
	"111111111111",
]

const _EMBLEM_SHEPHERD := [
	"....1111....",
	"..11222211..",
	".121.11.121.",
	".11..22..11.",
	"12.113311.21",
	"11.133331.11",
	".11..22..11.",
	"..11.22.11..",
	"....1221....",
	"....1221....",
	"...112211...",
	"..11111111..",
]

const _EMBLEM_DEATH := [
	"...111111...",
	"..12222221..",
	".1222222221.",
	".1200220021.",
	".1200220021.",
	".1222002221.",
	"..12222221..",
	"...120201...",
	"...122221...",
	"....1111....",
	"..11....11..",
	".1........1.",
]

const _EMBLEM_ANTICHRIST := [
	"1..........1",
	"12........21",
	".12..11..21.",
	"..12122121..",
	"..12233221..",
	".1223003221.",
	".1223003221.",
	"..12233221..",
	"...122221...",
	"....1221....",
	"...11..11...",
	"..1......1..",
]


static func record_from_main(main: Node) -> Dictionary:
	var sanctified_list: Array[int] = []
	var sanctified_count := 0
	if main.sanctification != null:
		for depth: int in main.sanctification.sanctified_floors():
			sanctified_list.append(depth)
		sanctified_count = main.sanctification.sanctified_count()
	var won := bool(main.is_run_won)
	var offer_accepted := bool(main.get("offer_accepted"))
	var ending: int = (
		int(EndingRules.kind_for(sanctified_count, offer_accepted)) if won else OUTCOME_DEATH
	)
	return normalize_record({
		"seed": int(main.run_seed),
		"difficulty": CombatConfig.difficulty_for_streak(int(main.streak_difficulty)),
		"enemies_killed": int(main.enemies_killed),
		"floors_sanctified": sanctified_count,
		"total_floors": CombatConfig.BOSS_FLOOR,
		"sanctified_floors": sanctified_list,
		"damage_taken": int(main.damage_taken),
		"play_time_seconds": float(main.play_time_seconds),
		"won": won,
		"ending": ending,
		"tuned": Tunables.is_tuned(),
	})


static func normalize_record(raw: Dictionary) -> Dictionary:
	var total_floors := maxi(1, int(raw.get("total_floors", CombatConfig.BOSS_FLOOR)))
	var floors_sanctified := clampi(int(raw.get("floors_sanctified", 0)), 0, total_floors)
	var sanctified_floors: Array[int] = []
	var raw_floors: Variant = raw.get("sanctified_floors", [])
	if raw_floors is Array:
		for entry: Variant in raw_floors:
			var depth := int(entry)
			if depth >= 1 and depth <= total_floors and not sanctified_floors.has(depth):
				sanctified_floors.append(depth)
		sanctified_floors.sort()
	if sanctified_floors.is_empty() and floors_sanctified > 0:
		for depth in range(1, floors_sanctified + 1):
			sanctified_floors.append(depth)
	var won := bool(raw.get("won", false))
	var ending := OUTCOME_DEATH
	if won:
		ending = int(raw.get("ending", EndingRules.kind_for(floors_sanctified)))
		if ending != EndingRules.Kind.SHEPHERD and ending != EndingRules.Kind.ANTICHRIST:
			ending = EndingRules.Kind.CALL_OF_AID
	var raw_time: Variant = raw.get("play_time_seconds", 0.0)
	var play_time := 0.0
	if typeof(raw_time) == TYPE_FLOAT or typeof(raw_time) == TYPE_INT:
		var parsed_time := float(raw_time)
		if is_finite(parsed_time):
			play_time = maxf(0.0, parsed_time)
	return {
		"seed": int(raw.get("seed", 0)),
		"difficulty": CombatConfig.difficulty_for_streak(int(raw.get("difficulty", 0))),
		"enemies_killed": maxi(0, int(raw.get("enemies_killed", 0))),
		"floors_sanctified": floors_sanctified,
		"total_floors": total_floors,
		"sanctified_floors": sanctified_floors,
		"damage_taken": maxi(0, int(raw.get("damage_taken", 0))),
		"play_time_seconds": play_time,
		"won": won,
		"ending": ending,
		"tuned": bool(raw.get("tuned", false)),
	}


@warning_ignore("integer_division")
static func format_damage(half_hearts: int) -> String:
	var clamped := maxi(0, half_hearts)
	var whole := clamped / CombatConfig.HALF_HEARTS_PER_HEART
	if clamped % CombatConfig.HALF_HEARTS_PER_HEART == 0:
		return str(whole)
	return "%d.5" % whole


@warning_ignore("integer_division")
static func format_play_time(seconds: float) -> String:
	var clamped := 0 if not is_finite(seconds) else maxi(0, int(floor(seconds)))
	var hours := clamped / 3600
	var minutes := (clamped % 3600) / 60
	var secs := clamped % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, secs]
	return "%d:%02d" % [minutes, secs]


static func outcome_label(raw: Dictionary) -> String:
	var record := normalize_record(raw)
	if not record["won"]:
		return "DEATH"
	if record["ending"] == EndingRules.Kind.SHEPHERD:
		return "SHEPHERD"
	if record["ending"] == EndingRules.Kind.ANTICHRIST:
		return "ANTICHRIST"
	return "CALL OF AID"


static func describe_fields(raw: Dictionary) -> Dictionary:
	var record := normalize_record(raw)
	return {
		"header": "MISSION DEBRIEF",
		"outcome_key": "ENDING" if record["won"] else "OUTCOME",
		"outcome": outcome_label(record),
		"seed": str(record["seed"]),
		"difficulty": "%d/%d" % [record["difficulty"], CombatConfig.MAX_STREAK_DIFFICULTY],
		"play_time": format_play_time(record["play_time_seconds"]),
		"enemies_killed": str(record["enemies_killed"]),
		"floors_sanctified": "%d/%d" % [record["floors_sanctified"], record["total_floors"]],
		"damage_taken": format_damage(record["damage_taken"]),
		"tuned": "TUNED" if record["tuned"] else "",
	}


static func filename_for(raw: Dictionary) -> String:
	var record := normalize_record(raw)
	var slug := "death"
	if record["won"]:
		if record["ending"] == EndingRules.Kind.SHEPHERD:
			slug = "shepherd"
		elif record["ending"] == EndingRules.Kind.ANTICHRIST:
			slug = "antichrist"
		else:
			slug = "call-of-aid"
	return "debrief-seed-%d-d%d-%s.png" % [record["seed"], record["difficulty"], slug]


static func render_png(raw: Dictionary) -> PackedByteArray:
	return render_image(raw).save_png_to_buffer()


static func _finish_share(result: String, download: Callable) -> void:
	if result != "shared" and result != "AbortError":
		download.call()


static func _share_web(png: PackedByteArray, filename: String) -> void:
	var download := func() -> void:
		JavaScriptBridge.download_buffer(png, filename, "image/png")
	if JavaScriptBridge.eval(_INSTALL_SHARE + "true") != true:
		download.call()
		return
	_share_id += 1
	var id := _share_id
	var finish := func(args: Array) -> void:
		_pending_shares.erase(id)
		_finish_share(args[0], download)
	_pending_shares[id] = JavaScriptBridge.create_callback(finish)
	var window := JavaScriptBridge.get_interface("window")
	window.shareDebriefPng(Marshalls.raw_to_base64(png), filename, _pending_shares[id])


static func export_png(
	png: PackedByteArray,
	filename: String,
	fallback_dir: String = DEFAULT_EXPORT_DIR
) -> String:
	if png.is_empty() or filename.is_empty():
		return ""
	if OS.has_feature("web"):
		_share_web(png, filename)
		return filename
	if fallback_dir.is_empty():
		return ""
	if not DirAccess.dir_exists_absolute(fallback_dir):
		if DirAccess.make_dir_recursive_absolute(fallback_dir) != OK:
			return ""
	var path := fallback_dir.path_join(filename)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_buffer(png)
	var err := file.get_error()
	file.close()
	return path if err == OK else ""


static func render_image(raw: Dictionary) -> Image:
	var record := normalize_record(raw)
	var fields := describe_fields(record)
	var palette := _palette_for(record)

	var img := Image.create_empty(CARD_WIDTH, CARD_HEIGHT, false, Image.FORMAT_RGBA8)
	img.fill(palette["bg"])

	var inner := Rect2i(28, 28, CARD_WIDTH - 56, CARD_HEIGHT - 56)
	img.fill_rect(inner, palette["inner_bg"])

	_draw_corruption_reservoir(img, inner, record["difficulty"])
	_draw_frame(img, inner, record, palette)
	_draw_scale(img, inner, record["difficulty"], palette)
	_draw_header(img, record, fields, palette)
	_draw_ledger(img, record, fields, palette)
	_draw_footer(img, palette)
	return img


static func _palette_for(record: Dictionary) -> Dictionary:
	if not record["won"]:
		return {
			"bg": Color("#140b0f"),
			"inner_bg": Color("#1a0f14"),
			"border": Color("#9c444c"),
			"border_hi": Color("#c87278"),
			"border_dim": Color("#4a262c"),
			"plate": Color("#160d12"),
			"plate_border": Color("#6e353c"),
			"text": Color("#e6dce0"),
			"muted": Color("#a9929a"),
			"accent": Color("#d96b6b"),
			"pip_lit": Color("#c96b6b"),
			"pip_dark": Color("#2b1820"),
		}
	if record["ending"] == EndingRules.Kind.SHEPHERD:
		return {
			"bg": Color("#110f19"),
			"inner_bg": Color("#171422"),
			"border": Color("#e2c275"),
			"border_hi": Color("#f6e7b8"),
			"border_dim": Color("#6e5a34"),
			"plate": Color("#13111c"),
			"plate_border": Color("#b09452"),
			"text": Color("#f3ece0"),
			"muted": Color("#b9ae9a"),
			"accent": Color("#f0d384"),
			"pip_lit": Color("#f0d384"),
			"pip_dark": Color("#242030"),
		}
	if record["ending"] == EndingRules.Kind.ANTICHRIST:
		return {
			"bg": Color("#120714"),
			"inner_bg": Color("#1b0b1d"),
			"border": Color("#b83258"),
			"border_hi": Color("#f06b5c"),
			"border_dim": Color("#551b32"),
			"plate": Color("#150917"),
			"plate_border": Color("#852546"),
			"text": Color("#f2dfe6"),
			"muted": Color("#b88fa0"),
			"accent": Color("#f05c6e"),
			"pip_lit": Color("#d94c68"),
			"pip_dark": Color("#2a1226"),
		}
	return {
		"bg": Color("#0c1018"),
		"inner_bg": Color("#111724"),
		"border": Color("#9ca8ba"),
		"border_hi": Color("#d4b472"),
		"border_dim": Color("#3b4454"),
		"plate": Color("#0e131e"),
		"plate_border": Color("#5d6a7e"),
		"text": Color("#e8ecf2"),
		"muted": Color("#99a4b4"),
		"accent": Color("#d8b66c"),
		"pip_lit": Color("#d9cfc1"),
		"pip_dark": Color("#1c2330"),
	}


static func _draw_corruption_reservoir(img: Image, inner: Rect2i, difficulty: int) -> void:
	if difficulty <= 0:
		return
	var max_diff := float(CombatConfig.MAX_STREAK_DIFFICULTY)
	var ratio := clampf(float(difficulty) / max_diff, 0.0, 1.0)
	var max_fill := int(round(float(inner.size.y) * 0.90))
	var fill_h := int(round(float(max_fill) * ratio))
	var base_y := inner.end.y - fill_h

	var deep := Color("#30101e")
	var mid := Color("#4d182d")
	var crest := Color("#742442")
	var vein := Color("#913355")

	# Organic stepped flood surface across 8-pixel columns.
	var col_w := 8
	var col_idx := 0
	var x := inner.position.x
	while x < inner.end.x:
		var w := mini(col_w, inner.end.x - x)
		var wave := int(round(sin(float(x) * 0.045 + float(difficulty) * 0.7) * 12.0))
		wave += int(round(cos(float(x) * 0.11 - float(difficulty)) * 6.0))
		var top_y := clampi(base_y + wave, inner.position.y + 12, inner.end.y - 4)
		var h := inner.end.y - top_y
		img.fill_rect(Rect2i(x, top_y, w, h), deep)
		img.fill_rect(Rect2i(x, top_y, w, mini(26, h)), mid)
		img.fill_rect(Rect2i(x, top_y, w, mini(8, h)), crest)
		if (col_idx + difficulty) % 5 == 0 and h > 44:
			var tendril_h := mini(h - 12, 24 + (((x * 3) + difficulty * 17) % 56))
			img.fill_rect(Rect2i(x + 2, top_y + 8, mini(4, w), tendril_h), vein)
		col_idx += 1
		x += col_w


static func _draw_frame(
	img: Image, inner: Rect2i, record: Dictionary, palette: Dictionary
) -> void:
	var border: Color = palette["border"]
	var hi: Color = palette["border_hi"]
	var dim: Color = palette["border_dim"]

	# Outer cathedral frame + inner bevel.
	_stroke_rect(img, Rect2i(14, 14, CARD_WIDTH - 28, CARD_HEIGHT - 28), 6, border)
	_stroke_rect(img, inner, 4, dim)

	if not record["won"]:
		# Death frame: fractured corner notches and somber mourning bands.
		var bg: Color = palette["bg"]
		img.fill_rect(Rect2i(14, 180, 6, 18), bg)
		img.fill_rect(Rect2i(CARD_WIDTH - 20, 610, 6, 22), bg)
		img.fill_rect(Rect2i(240, 14, 24, 6), bg)
		img.fill_rect(Rect2i(440, CARD_HEIGHT - 20, 26, 6), bg)
		img.fill_rect(Rect2i(44, 44, 64, 6), hi)
		img.fill_rect(Rect2i(CARD_WIDTH - 108, 44, 64, 6), hi)
		img.fill_rect(Rect2i(44, CARD_HEIGHT - 50, 64, 6), hi)
		img.fill_rect(Rect2i(CARD_WIDTH - 108, CARD_HEIGHT - 50, 64, 6), hi)
		return

	if record["ending"] == EndingRules.Kind.SHEPHERD:
		# Shepherd frame: double luminous halo border and sanctuary cross finials.
		_stroke_rect(img, Rect2i(22, 22, CARD_WIDTH - 44, CARD_HEIGHT - 44), 3, hi)
		for corner: Vector2i in [
			Vector2i(52, 52),
			Vector2i(CARD_WIDTH - 52, 52),
			Vector2i(52, CARD_HEIGHT - 52),
			Vector2i(CARD_WIDTH - 52, CARD_HEIGHT - 52),
		]:
			img.fill_rect(Rect2i(corner.x - 14, corner.y - 3, 28, 6), hi)
			img.fill_rect(Rect2i(corner.x - 3, corner.y - 14, 6, 28), hi)
			img.fill_rect(Rect2i(corner.x - 6, corner.y - 6, 12, 12), border)
		# Gothic arch crown at top center.
		img.fill_rect(Rect2i(190, 36, 340, 4), hi)
		img.fill_rect(Rect2i(250, 28, 220, 4), hi)
		img.fill_rect(Rect2i(320, 20, 80, 4), hi)
	elif record["ending"] == EndingRules.Kind.ANTICHRIST:
		# Antichrist frame: horned biomechanical crown and barbed corner fangs.
		_stroke_rect(img, Rect2i(22, 22, CARD_WIDTH - 44, CARD_HEIGHT - 44), 3, dim)
		for corner_x: int in [44, CARD_WIDTH - 68]:
			img.fill_rect(Rect2i(corner_x, 42, 24, 6), hi)
			img.fill_rect(Rect2i(corner_x, 48, 6, 22), border)
			img.fill_rect(Rect2i(corner_x + 18, 48, 6, 22), border)
			img.fill_rect(Rect2i(corner_x, CARD_HEIGHT - 48, 24, 6), hi)
		# Twin horns rising at top center.
		img.fill_rect(Rect2i(292, 20, 14, 18), hi)
		img.fill_rect(Rect2i(414, 20, 14, 18), hi)
		img.fill_rect(Rect2i(306, 32, 108, 6), border)
		img.fill_rect(Rect2i(348, 26, 24, 12), hi)
	else:
		# Call of Aid frame: twin signal pillars and corner beacon chevrons.
		img.fill_rect(Rect2i(36, 40, 6, CARD_HEIGHT - 80), dim)
		img.fill_rect(Rect2i(CARD_WIDTH - 42, 40, 6, CARD_HEIGHT - 80), dim)
		for corner_x: int in [46, CARD_WIDTH - 70]:
			img.fill_rect(Rect2i(corner_x, 42, 24, 6), hi)
			img.fill_rect(Rect2i(corner_x + 6, 52, 12, 6), hi)
			img.fill_rect(Rect2i(corner_x, CARD_HEIGHT - 48, 24, 6), hi)
		# Signal diamond crest at top center.
		img.fill_rect(Rect2i(348, 22, 24, 6), hi)
		img.fill_rect(Rect2i(340, 28, 40, 6), hi)
		img.fill_rect(Rect2i(348, 34, 24, 6), hi)


static func _draw_scale(
	img: Image, inner: Rect2i, difficulty: int, palette: Dictionary
) -> void:
	# Carved 0..7 measurement channel along the right inner edge.
	var track_x := inner.end.x - 42
	var top_y := inner.position.y + 110
	var bot_y := inner.end.y - 80
	var track_h := bot_y - top_y
	var max_diff := CombatConfig.MAX_STREAK_DIFFICULTY

	img.fill_rect(Rect2i(track_x - 24, top_y - 16, 44, track_h + 32), palette["plate"])
	_stroke_rect(img, Rect2i(track_x - 24, top_y - 16, 44, track_h + 32), 2, palette["border_dim"])
	img.fill_rect(Rect2i(track_x + 4, top_y, 8, track_h), palette["bg"])

	if difficulty > 0:
		var lit_h := int(round(float(track_h) * float(difficulty) / float(max_diff)))
		img.fill_rect(Rect2i(track_x + 4, bot_y - lit_h, 8, lit_h), Color("#a8385c"))

	for tier in range(max_diff + 1):
		var y := bot_y - int(round(float(track_h) * float(tier) / float(max_diff)))
		var active := tier <= difficulty and difficulty > 0
		var tick_col: Color = palette["accent"] if tier == difficulty else (
			Color("#d05076") if active else palette["muted"]
		)
		var tick_w := 14 if tier == difficulty else 8
		img.fill_rect(Rect2i(track_x + 12 - tick_w, y - 1, tick_w, 3), tick_col)
		_draw_text(img, str(tier), track_x - 18, y - 7, 2, tick_col)


static func _draw_header(
	img: Image, record: Dictionary, fields: Dictionary, palette: Dictionary
) -> void:
	var content_cx := (CARD_WIDTH - 48) >> 1
	_draw_text_centered(img, fields["header"], content_cx, 72, 4, palette["muted"])
	img.fill_rect(Rect2i(84, 114, CARD_WIDTH - 196, 3), palette["border_dim"])

	var emblem_pattern := _EMBLEM_DEATH
	if record["won"]:
		if record["ending"] == EndingRules.Kind.SHEPHERD:
			emblem_pattern = _EMBLEM_SHEPHERD
		elif record["ending"] == EndingRules.Kind.ANTICHRIST:
			emblem_pattern = _EMBLEM_ANTICHRIST
		else:
			emblem_pattern = _EMBLEM_AID
	var emblem_scale := 9
	var emblem_w := 12 * emblem_scale
	var emblem_x := content_cx - (emblem_w >> 1)
	var emblem_y := 136
	var plate := Rect2i(emblem_x - 22, emblem_y - 14, emblem_w + 44, emblem_w + 28)
	img.fill_rect(plate, palette["plate"])
	_stroke_rect(img, plate, 3, palette["plate_border"])
	_draw_emblem(img, emblem_pattern, emblem_x, emblem_y, emblem_scale, palette)

	if record["tuned"]:
		var badge := Rect2i(440, 170, 148, 42)
		img.fill_rect(badge, palette["plate"])
		_stroke_rect(img, badge, 3, palette["accent"])
		_draw_text_centered(img, "TUNED", badge.position.x + (badge.size.x >> 1), badge.position.y + 11, 3, palette["accent"])

	var banner := "%s: %s" % [fields["outcome_key"], fields["outcome"]]
	var banner_rect := Rect2i(76, 286, CARD_WIDTH - 180, 62)
	img.fill_rect(banner_rect, palette["plate"])
	_stroke_rect(img, banner_rect, 3, palette["border"])
	_draw_text_centered(img, banner, content_cx, 304, 4, palette["accent"])


static func _draw_ledger(
	img: Image, record: Dictionary, fields: Dictionary, palette: Dictionary
) -> void:
	var plate := Rect2i(76, 376, CARD_WIDTH - 180, 474)
	img.fill_rect(plate, palette["plate"])
	_stroke_rect(img, plate, 3, palette["plate_border"])

	var rows := [
		["SEED", fields["seed"]],
		["DIFFICULTY", fields["difficulty"]],
		["TIME", fields["play_time"]],
		["KILLS", fields["enemies_killed"]],
		["SANCTIFIED", fields["floors_sanctified"]],
		["DAMAGE", fields["damage_taken"]],
	]
	var label_x := plate.position.x + 28
	var right_x := plate.end.x - 28
	var y := plate.position.y + 30
	var step := 66

	for i in rows.size():
		var row: Array = rows[i]
		var key_text: String = row[0]
		var val_text: String = row[1]
		_draw_text(img, key_text, label_x, y, 3, palette["muted"])
		var val_scale := 3 if val_text.length() > 10 else 4
		var val_w := _measure_text(val_text, val_scale)
		var val_y := y if val_scale == 3 else y - 4
		_draw_text(img, val_text, right_x - val_w, val_y, val_scale, palette["text"])
		if i < rows.size() - 1:
			img.fill_rect(
				Rect2i(label_x, y + 42, plate.size.x - 56, 2), palette["border_dim"]
			)
		y += step

	# 10-floor sanctification pip bar along the bottom of the ledger.
	var total := int(record["total_floors"])
	var pip_size := 28
	var pip_gap := 12
	var bar_w := total * pip_size + (total - 1) * pip_gap
	var start_x := plate.position.x + ((plate.size.x - bar_w) >> 1)
	var bar_y := plate.end.y - 48
	var floors: Array = record["sanctified_floors"]
	for depth in range(1, total + 1):
		var px := start_x + (depth - 1) * (pip_size + pip_gap)
		var lit := floors.has(depth)
		img.fill_rect(Rect2i(px, bar_y, pip_size, pip_size), palette["pip_lit"])
		if not lit:
			img.fill_rect(
				Rect2i(px + 4, bar_y + 4, pip_size - 8, pip_size - 8), palette["pip_dark"]
			)


static func _draw_footer(img: Image, palette: Dictionary) -> void:
	var content_cx := (CARD_WIDTH - 48) >> 1
	_draw_text_centered(img, "SPACE GOTHIC // DEBRIEF", content_cx, 882, 2, palette["muted"])


static func _draw_emblem(
	img: Image,
	pattern: Array,
	ox: int,
	oy: int,
	scale: int,
	palette: Dictionary
) -> void:
	var colors := {
		"0": palette["bg"],
		"1": palette["border"],
		"2": palette["accent"],
		"3": palette["border_hi"],
	}
	for row_i in pattern.size():
		var row: String = pattern[row_i]
		for col_i in row.length():
			var ch := row[col_i]
			if colors.has(ch):
				img.fill_rect(
					Rect2i(ox + col_i * scale, oy + row_i * scale, scale, scale),
					colors[ch]
				)


static func _stroke_rect(img: Image, rect: Rect2i, thickness: int, color: Color) -> void:
	var t := maxi(1, thickness)
	img.fill_rect(Rect2i(rect.position.x, rect.position.y, rect.size.x, t), color)
	img.fill_rect(Rect2i(rect.position.x, rect.end.y - t, rect.size.x, t), color)
	img.fill_rect(Rect2i(rect.position.x, rect.position.y, t, rect.size.y), color)
	img.fill_rect(Rect2i(rect.end.x - t, rect.position.y, t, rect.size.y), color)


static func _measure_text(text: String, scale: int) -> int:
	if text.is_empty():
		return 0
	return text.length() * (_FONT_W + 1) * scale - scale


static func _draw_text_centered(
	img: Image, text: String, cx: int, y: int, scale: int, color: Color
) -> void:
	var w := _measure_text(text, scale)
	_draw_text(img, text, cx - (w >> 1), y, scale, color)


static func _draw_text(
	img: Image, text: String, x: int, y: int, scale: int, color: Color
) -> void:
	var upper := text.to_upper()
	var cursor := x
	for i in upper.length():
		var glyph: Array = _FONT.get(upper[i], _FONT[" "])
		for row in _FONT_H:
			var bits: int = glyph[row]
			for col in _FONT_W:
				if (bits & (1 << (_FONT_W - 1 - col))) != 0:
					img.fill_rect(
						Rect2i(cursor + col * scale, y + row * scale, scale, scale),
						color
					)
		cursor += (_FONT_W + 1) * scale
