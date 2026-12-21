class_name DemonView
extends Sprite2D
## Draws a BasicDemon's cell and facing. Holds no game state.

const _HIT_TINT := Color(2.5, 2.2, 1.8)
const _HIT_FLASH_SECONDS := 0.25
const _CREST_TEXTURE := preload("res://assets/placeholder/elite_crest_placeholder.svg")
## Crest marks sit on the elite's back so they turn with it. One per rank above base.
const _CREST_OFFSETS: Array[Vector2] = [Vector2(-4, 8), Vector2(4, 8)]

var _flash: Tween
var _crests: Array[Sprite2D] = []


func _ready() -> void:
	texture = load(WorldConfig.BASIC_DEMON_TEXTURE)


func show_demon(demon: BasicDemon) -> void:
	visible = demon.is_alive()
	if not visible:
		return
	if demon is Carrier:
		texture = preload("res://assets/placeholder/carrier_placeholder.svg")
	elif demon is SlowSwipe:
		texture = preload("res://assets/placeholder/slow_swipe_placeholder.svg")
	elif demon is Elite:
		texture = preload("res://assets/placeholder/elite_placeholder.svg")
	_show_rank(demon.rank if demon is Elite else 1)
	position = WorldConfig.cell_center(demon.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * demon.facing


## Rank 1 keeps the current elite art. Higher ranks tint the body and add crest marks.
## Uses self_modulate so the hit flash (modulate) never clears the rank tint.
func _show_rank(rank: int) -> void:
	self_modulate = Color.WHITE if rank <= 1 else Elite.RANK_COLORS[rank - 1]
	var count := rank - 1
	while _crests.size() < count:
		var crest := Sprite2D.new()
		crest.texture = _CREST_TEXTURE
		crest.position = _CREST_OFFSETS[_crests.size()]
		add_child(crest)
		_crests.append(crest)
	for i in _crests.size():
		_crests[i].visible = i < count
		_crests[i].self_modulate = self_modulate


## Number of crest marks currently shown (one per rank above base).
func visible_crest_count() -> int:
	return _crests.filter(func(crest: Sprite2D) -> bool: return crest.visible).size()


## Brightens briefly and fades back, to show the demon took a hit.
func flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	modulate = _HIT_TINT
	_flash = create_tween()
	_flash.tween_property(self, ^"modulate", Color.WHITE, _HIT_FLASH_SECONDS)
