class_name Facing
extends RefCounted
## The four cardinal directions and the cells around something that faces one.
##
## Grid coordinates match Godot 2D: x grows to the east, y grows to the south.

## Clockwise order; the rotation helpers rely on it.
enum Dir {
	NORTH,
	EAST,
	SOUTH,
	WEST,
}

const _OFFSETS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
]


## One-cell step in the given direction.
static func offset(dir: Dir) -> Vector2i:
	return _OFFSETS[dir]


## The cardinal direction that points most directly along delta. When both axes are
## equally long, the vertical one wins. A zero delta returns fallback.
static func toward(delta: Vector2i, fallback: Dir) -> Dir:
	if delta == Vector2i.ZERO:
		return fallback
	if absi(delta.y) >= absi(delta.x):
		return Dir.SOUTH if delta.y > 0 else Dir.NORTH
	return Dir.EAST if delta.x > 0 else Dir.WEST


static func turned_right(dir: Dir) -> Dir:
	return ((dir + 1) % 4) as Dir


static func turned_left(dir: Dir) -> Dir:
	return ((dir + 3) % 4) as Dir


static func opposite(dir: Dir) -> Dir:
	return ((dir + 2) % 4) as Dir


static func cell_front(cell: Vector2i, dir: Dir) -> Vector2i:
	return cell + offset(dir)


static func cell_behind(cell: Vector2i, dir: Dir) -> Vector2i:
	return cell - offset(dir)


static func cell_left(cell: Vector2i, dir: Dir) -> Vector2i:
	return cell + offset(turned_left(dir))


static func cell_right(cell: Vector2i, dir: Dir) -> Vector2i:
	return cell + offset(turned_right(dir))


## Diagonal cell ahead and to the left.
static func cell_front_left(cell: Vector2i, dir: Dir) -> Vector2i:
	return cell_left(cell_front(cell, dir), dir)


## Diagonal cell ahead and to the right.
static func cell_front_right(cell: Vector2i, dir: Dir) -> Vector2i:
	return cell_right(cell_front(cell, dir), dir)
