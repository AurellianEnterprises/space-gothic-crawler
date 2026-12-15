class_name HazardView
extends Node2D

const ACID := preload("res://assets/placeholder/acid_placeholder.svg")
const PLATES := [
	preload("res://assets/placeholder/tile_electric_off_placeholder.svg"),
	preload("res://assets/placeholder/tile_electric_warn_placeholder.svg"),
	preload("res://assets/placeholder/tile_electric_on_placeholder.svg"),
]

var _field: HazardField


func setup(field: HazardField) -> void:
	_field = field
	_field.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	for child in get_children():
		child.free()
	for hazard in _field.hazards:
		for cell in hazard.cells:
			var plate := Sprite2D.new()
			plate.texture = ACID if hazard is AcidPool else PLATES[hazard.phase()]
			plate.position = WorldConfig.cell_center(cell)
			add_child(plate)
			if hazard.phase() == Hazard.Phase.WARN:
				# Only the glow animates between turns. Freeing the plate stops its tween.
				var pulse := plate.create_tween().set_loops()
				pulse.tween_property(plate, "modulate:a", 0.45, 0.16)
				pulse.tween_property(plate, "modulate:a", 1.0, 0.16)
