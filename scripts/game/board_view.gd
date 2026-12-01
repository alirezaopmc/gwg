class_name BoardView
extends Node2D
## Renders the board background, subtle cell grid lines, and a 2px outer border.

const GRID_LINE_WIDTH: float = 1.0
const BORDER_WIDTH: float = 2.0
const GRID_ALPHA: float = 0.55

var _board: BoardState
var _palette: Palette


func _draw() -> void:
	if _board == null or _palette == null:
		return
	var rect: Rect2 = BoardLayout.board_rect(_board.size)
	draw_rect(rect, _palette.background, true)
	var line_color: Color = Color(_palette.grid.r, _palette.grid.g, _palette.grid.b, GRID_ALPHA)
	for x: int in range(1, _board.size.x):
		var px: float = rect.position.x + float(x) * BoardLayout.CELL_SIZE
		draw_line(Vector2(px, rect.position.y), Vector2(px, rect.end.y), line_color, GRID_LINE_WIDTH)
	for y: int in range(1, _board.size.y):
		var py: float = rect.position.y + float(y) * BoardLayout.CELL_SIZE
		draw_line(Vector2(rect.position.x, py), Vector2(rect.end.x, py), line_color, GRID_LINE_WIDTH)
	draw_rect(rect, _palette.grid, false, BORDER_WIDTH)


## Binds `board` and `palette` and schedules a redraw.
func setup(board: BoardState, palette: Palette) -> void:
	_board = board
	_palette = palette
	queue_redraw()
