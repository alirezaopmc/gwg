class_name BoardLayout
extends RefCounted
## Grid-to-pixel coordinate helpers for the 36px arcade board.

const CELL_SIZE: float = 36.0
const ORIGIN: Vector2 = Vector2(36.0, 72.0)


## Returns the pixel center of grid `cell`.
static func cell_center(cell: Vector2i) -> Vector2:
	return ORIGIN + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_SIZE


## Returns the pixel rectangle occupied by grid `cell`.
static func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(ORIGIN + Vector2(cell) * CELL_SIZE, Vector2(CELL_SIZE, CELL_SIZE))


## Returns the pixel rectangle covering a board of `board_size` cells.
static func board_rect(board_size: Vector2i) -> Rect2:
	return Rect2(ORIGIN, Vector2(board_size) * CELL_SIZE)
