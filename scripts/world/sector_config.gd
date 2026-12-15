class_name SectorConfig
extends RefCounted
## The look of each floor's fixed sector: floor and wall tints and a HUD icon. Pure data.
##
## Floors 1-10 map to the design doc's sectors in their fixed order. Tints multiply the
## placeholder floor and wall tiles, so they stay muted; none of them uses the reserved
## danger red, player blue, interact green or holy gold.

const SECTORS: Array[Dictionary] = [
	{
		"id": &"docking",
		"floor_tint": Color(0.96, 0.92, 0.82),
		"wall_tint": Color(0.92, 0.86, 0.72),
		"icon": "res://assets/placeholder/sector_docking_placeholder.svg",
	},
	{
		"id": &"habitation",
		"floor_tint": Color(1.0, 0.88, 0.8),
		"wall_tint": Color(1.0, 0.82, 0.72),
		"icon": "res://assets/placeholder/sector_habitation_placeholder.svg",
	},
	{
		"id": &"foundry",
		"floor_tint": Color(1.0, 0.8, 0.66),
		"wall_tint": Color(1.0, 0.72, 0.56),
		"icon": "res://assets/placeholder/sector_foundry_placeholder.svg",
	},
	{
		"id": &"hydroponics",
		"floor_tint": Color(0.82, 0.96, 0.8),
		"wall_tint": Color(0.74, 0.92, 0.72),
		"icon": "res://assets/placeholder/sector_hydroponics_placeholder.svg",
	},
	{
		"id": &"reliquary",
		"floor_tint": Color(0.94, 0.86, 1.0),
		"wall_tint": Color(0.9, 0.78, 1.0),
		"icon": "res://assets/placeholder/sector_reliquary_placeholder.svg",
	},
	{
		"id": &"security",
		"floor_tint": Color(0.84, 0.86, 0.88),
		"wall_tint": Color(0.78, 0.8, 0.84),
		"icon": "res://assets/placeholder/sector_security_placeholder.svg",
	},
	{
		"id": &"research",
		"floor_tint": Color(0.8, 0.94, 0.92),
		"wall_tint": Color(0.72, 0.9, 0.88),
		"icon": "res://assets/placeholder/sector_research_placeholder.svg",
	},
	{
		"id": &"reactor",
		"floor_tint": Color(1.0, 0.94, 0.72),
		"wall_tint": Color(1.0, 0.9, 0.6),
		"icon": "res://assets/placeholder/sector_reactor_placeholder.svg",
	},
	{
		"id": &"command",
		"floor_tint": Color(0.86, 0.88, 0.96),
		"wall_tint": Color(0.8, 0.82, 0.94),
		"icon": "res://assets/placeholder/sector_command_placeholder.svg",
	},
	{
		"id": &"cathedral",
		"floor_tint": Color(1.0, 0.98, 0.94),
		"wall_tint": Color(0.98, 0.94, 0.88),
		"icon": "res://assets/placeholder/sector_cathedral_placeholder.svg",
	},
]


## The sector of a floor (1-based). Floors outside 1-10 are clamped to the nearest end.
static func for_floor(floor_index: int) -> Dictionary:
	return SECTORS[clampi(floor_index, 1, SECTORS.size()) - 1]
