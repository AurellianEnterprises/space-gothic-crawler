class_name KnightView
extends Sprite2D
## Draws the player's cell and facing. Holds no game state.

const _HIT_TINT := Color(1.0, 0.15, 0.15)
const _HIT_FLASH_SECONDS := 0.35

const SNARE_COLOR := Color("#baff47")
## Local pixel offset of the gun muzzle tip in the north-facing 24x24 placeholder sprite.
const MUZZLE_OFFSET := Vector2(-8.0, -7.0)
const MUZZLE_GLOW_COLOR := Color(0.35, 0.70, 1.0, 0.72)
const MUZZLE_CORE_COLOR := Color(0.88, 0.97, 1.0, 0.96)


## Steady-intensity placeholder glow concentrated on the gun muzzle during charged aim/commit.
class _ChargeMuzzleGlow extends Node2D:
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 3.6, MUZZLE_GLOW_COLOR)
		draw_circle(Vector2.ZERO, 1.6, MUZZLE_CORE_COLOR)


var snare := Line2D.new()
var charge_muzzle: Node2D
var _flash: Tween
var _marks: Dictionary[StringName, ColorRect] = {}


func _ready() -> void:
	texture = load(WorldConfig.KNIGHT_TEXTURE)
	snare.name = "Snare"
	snare.points = PackedVector2Array([Vector2(-6, 6), Vector2(6, 10), Vector2(6, 6), Vector2(-6, 10), Vector2(-6, 6)])
	snare.default_color = SNARE_COLOR
	snare.width = 2
	snare.hide()
	add_child(snare)
	charge_muzzle = _ChargeMuzzleGlow.new()
	charge_muzzle.name = "ChargeMuzzle"
	charge_muzzle.position = MUZZLE_OFFSET
	charge_muzzle.hide()
	add_child(charge_muzzle)
	# Pixel coordinates in the north-facing 24x24 placeholder.
	_add_mark(&"keen_edge", Rect2(19, 8, 2, 1))
	_add_mark(&"wide_sweep", Rect2(19, 6, 2, 1))
	_add_mark(&"true_aim", Rect2(2, 11, 4, 1))
	_add_mark(&"piercing_shot", Rect2(2, 13, 4, 1))


func set_charge_muzzle(active: bool) -> void:
	if charge_muzzle != null:
		charge_muzzle.visible = active


func _add_mark(id: StringName, pixels: Rect2) -> void:
	var mark := ColorRect.new()
	mark.name = id
	mark.color = Color("#b9a06a")
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.position = pixels.position - texture.get_size() / 2
	mark.size = pixels.size
	mark.hide()
	add_child(mark)
	_marks[id] = mark


func show_equipment(upgrades: RunUpgrades) -> void:
	for id in _marks:
		_marks[id].visible = upgrades.level(id) > 0


func show_player(player: PlayerState) -> void:
	position = WorldConfig.cell_center(player.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * player.facing


## Turns red and fades back, to show the knight was hurt.
func flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	modulate = _HIT_TINT
	_flash = create_tween()
	_flash.tween_property(self, ^"modulate", Color.WHITE, _HIT_FLASH_SECONDS)
