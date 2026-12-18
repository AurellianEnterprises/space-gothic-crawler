class_name HealthPips
extends Node2D
## Neutral pip bar drawn above a multi-hit enemy (Warden or final boss).
##
## Each segment represents one melee hit's worth of HP: ceil(hp / melee_damage).
## Updates only on entity damage/death, melee-damage changes, or reveal — never in _process.

const OUTLINE_COLOR := Color("#14151c") # Void
const FILLED_COLOR := Color("#d9cfc1") # Bone
const EMPTY_COLOR := Color("#3a3d4b") # Seam

const PIP_WIDTH := 4
const PIP_HEIGHT := 2
const PIP_GAP := 1
const OUTLINE_PX := 1
## Gap above the top edge of the 24x24 enemy sprite, in art pixels.
const GAP_ABOVE_SPRITE := 1

var total_pips: int = 0
var filled_pips: int = 0

var _entity: DamageableEntity
var _melee_damage: int = CombatConfig.MELEE_DAMAGE
var _seen: bool = false


func _ready() -> void:
	z_index = 1
	sync_orientation()
	_update_visibility()


## Number of melee hits needed to deplete `hp_amount` at `melee_damage` per hit.
static func pips_for(hp_amount: int, melee_damage: int) -> int:
	if hp_amount <= 0:
		return 0
	var dmg := maxi(melee_damage, 1)
	@warning_ignore("integer_division")
	return (hp_amount + dmg - 1) / dmg


## Attaches to a multi-hit entity and starts tracking its health and visibility.
func bind(entity: DamageableEntity, melee_damage: int = CombatConfig.MELEE_DAMAGE) -> void:
	_disconnect_entity()
	_entity = entity
	_melee_damage = maxi(melee_damage, 1)
	_seen = false
	if _entity == null:
		total_pips = 0
		filled_pips = 0
		_update_visibility()
		queue_redraw()
		return
	if _entity.hp < _entity.max_hp or _entity.get(&"awake") == true:
		_seen = true
	_entity.damaged.connect(_on_damaged)
	_entity.died.connect(_on_died)
	_recompute()


## Recomputes total and filled pip counts when the knight's melee damage changes.
func set_melee_damage(melee_damage: int) -> void:
	var clamped := maxi(melee_damage, 1)
	if clamped == _melee_damage:
		return
	_melee_damage = clamped
	_recompute()


## Marks the enemy as seen by the knight so the bar becomes visible while alive.
func mark_seen() -> void:
	if _seen:
		return
	_seen = true
	_update_visibility()
	queue_redraw()


func is_seen() -> bool:
	return _seen


## Counter-rotates against the parent sprite so the row stays horizontal above it.
func sync_orientation() -> void:
	var parent_2d := get_parent() as Node2D
	if parent_2d != null:
		rotation = -parent_2d.rotation


func _exit_tree() -> void:
	_disconnect_entity()


func _disconnect_entity() -> void:
	if _entity == null:
		return
	if _entity.damaged.is_connected(_on_damaged):
		_entity.damaged.disconnect(_on_damaged)
	if _entity.died.is_connected(_on_died):
		_entity.died.disconnect(_on_died)


func _on_damaged(_amount: int, _remaining_hp: int) -> void:
	_seen = true
	_recompute()


func _on_died() -> void:
	_recompute()


func _recompute() -> void:
	if _entity == null:
		total_pips = 0
		filled_pips = 0
	else:
		total_pips = pips_for(_entity.max_hp, _melee_damage)
		filled_pips = clampi(pips_for(_entity.hp, _melee_damage), 0, total_pips)
	_update_visibility()
	queue_redraw()


func _update_visibility() -> void:
	visible = _entity != null and _entity.is_alive() and _seen and total_pips > 0


func pip_fill(index: int) -> float:
	if index < 0 or index >= filled_pips:
		return 0.0
	return minf(1.0, float(_entity.hp - index * _melee_damage) / _melee_damage)


func _draw() -> void:
	if not visible or total_pips <= 0:
		return
	var inner_width := total_pips * PIP_WIDTH + (total_pips - 1) * PIP_GAP
	var outer_width := inner_width + OUTLINE_PX * 2
	var outer_height := PIP_HEIGHT + OUTLINE_PX * 2
	@warning_ignore("integer_division")
	var left := -(outer_width / 2)
	@warning_ignore("integer_division")
	var top := -(WorldConfig.TILE_SIZE / 2) - GAP_ABOVE_SPRITE - outer_height
	draw_rect(Rect2(left, top, outer_width, outer_height), OUTLINE_COLOR, true)
	for i in total_pips:
		var x := left + OUTLINE_PX + i * (PIP_WIDTH + PIP_GAP)
		var y := top + OUTLINE_PX
		draw_rect(Rect2(x, y, PIP_WIDTH, PIP_HEIGHT), EMPTY_COLOR)
		var fill := pip_fill(i)
		if fill > 0.0:
			draw_rect(Rect2(x, y, PIP_WIDTH * fill, PIP_HEIGHT), FILLED_COLOR)
