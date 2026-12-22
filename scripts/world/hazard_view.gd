class_name HazardView
extends Node2D

const SPIKES := preload("res://assets/placeholder/tile_spikes_placeholder.svg")
const ACID := preload("res://assets/placeholder/acid_placeholder.svg")
const BOSS_LANE := preload("res://assets/placeholder/tile_boss_lane_placeholder.svg")
const WARDEN_VENT := preload("res://assets/placeholder/tile_warden_vent_placeholder.svg")
const ELECTRIC_PLATES := [
	preload("res://assets/placeholder/tile_electric_off_placeholder.svg"),
	preload("res://assets/placeholder/tile_electric_warn_placeholder.svg"),
	preload("res://assets/placeholder/tile_electric_on_placeholder.svg"),
]
const BREACH_PLATES := [
	preload("res://assets/placeholder/tile_breach_sealed_placeholder.svg"),
	preload("res://assets/placeholder/tile_breach_warning_placeholder.svg"),
	preload("res://assets/placeholder/tile_breach_breached_placeholder.svg"),
]
const FIRE_VENT_PLATES := [
	preload("res://assets/placeholder/tile_fire_vent_off_placeholder.svg"),
	preload("res://assets/placeholder/tile_fire_vent_warn_placeholder.svg"),
	preload("res://assets/placeholder/tile_fire_vent_on_placeholder.svg"),
]

const SWITCH_PLATES := [
	preload("res://assets/placeholder/tile_switch_dormant_placeholder.svg"),
	preload("res://assets/placeholder/tile_switch_warn_placeholder.svg"),
	preload("res://assets/placeholder/tile_switch_on_placeholder.svg"),
]
const SWITCH_OFF := preload("res://assets/placeholder/tile_switch_off_placeholder.svg")
const CONSOLE := preload("res://assets/placeholder/switch_console_placeholder.svg")

var _field: HazardField


func setup(field: HazardField) -> void:
	_field = field
	_field.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	for child in get_children():
		child.free()
	for hazard in _field.hazards:
		if hazard is SwitchHazard:
			# A used console dims so the knight can see it has been spent.
			var console := Sprite2D.new()
			console.texture = CONSOLE
			console.position = WorldConfig.cell_center(hazard.console)
			console.modulate = Color(0.5, 0.5, 0.5) if hazard.active else Color.WHITE
			add_child(console)
		for cell in hazard.cells:
			var plate := Sprite2D.new()
			plate.texture = _texture_for(hazard)
			plate.position = WorldConfig.cell_center(cell)
			add_child(plate)
			if hazard.phase() == Hazard.Phase.WARN:
				# Only the glow animates between turns. Freeing the plate stops its tween.
				var pulse := plate.create_tween().set_loops()
				pulse.tween_property(plate, "modulate:a", 0.45, 0.16)
				pulse.tween_property(plate, "modulate:a", 1.0, 0.16)


func _texture_for(hazard: Hazard) -> Texture2D:
	if hazard is SpikeTrap:
		return SPIKES
	if hazard is AcidPool:
		return ACID
	if hazard is BossHazard:
		return BOSS_LANE if hazard.kind == BossHazard.Kind.BOSS_LANE else WARDEN_VENT
	if hazard is VacuumBreach:
		return BREACH_PLATES[hazard.phase()]
	if hazard is SwitchHazard:
		if not hazard.active:
			return SWITCH_PLATES[0]
		return SWITCH_OFF if hazard.phase() == Hazard.Phase.OFF else SWITCH_PLATES[hazard.phase()]
	if hazard is FireVent:
		return FIRE_VENT_PLATES[hazard.phase()]
	return ELECTRIC_PLATES[hazard.phase()]
