class_name FloorData
extends RefCounted
## Room rectangles contain floor and solid cover. Doors sit just outside them.

var grid: GridMapData
var rooms: Array[Rect2i] = []
var start_cell: Vector2i
var elevator_cell: Vector2i
var altar_room: Rect2i
var upgrade_table_room: Rect2i
var secret_room: Rect2i
var secret_door := Vector2i(-1, -1)
var secret_chest: Vector2i
var secret_potion: Vector2i
var currency_room: Rect2i
var currency_door := Vector2i(-1, -1)
## False only for floors rebuilt for saves made before room sizes were mixed (#229).
var room_mix := true
## Preserve original hazard placement when resuming a pre-pack floor.
var demon_packs := true
## Replay pre-244 hazard placement when restoring an older floor.
var swarm_rooms := true


## Print with print(FloorGenerator.generate(42, 1).to_ascii()).
func to_ascii() -> String:
	var markers := {
		start_cell: "S",
		elevator_cell: "E",
		altar_room.get_center(): "A",
		upgrade_table_room.get_center(): "U",
	}
	var lines := PackedStringArray()
	for y in grid.size.y:
		var line := ""
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			if markers.has(cell):
				line += markers[cell]
			else:
				match grid.get_cell(cell):
					GridMapData.Cell.WALL: line += "#"
					GridMapData.Cell.FLOOR: line += "."
					GridMapData.Cell.DOOR_BROKEN: line += "%"
					GridMapData.Cell.DOOR_OPEN: line += "/"
					GridMapData.Cell.DOOR_CLOSED: line += "+"
		lines.append(line)
	return "\n".join(lines)
