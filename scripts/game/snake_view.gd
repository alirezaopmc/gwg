class_name SnakeView
extends Node2D
## Renders the snake body segments and directional head eyes from SnakeState.

const HEAD_INSET: float = 2.0
const BODY_INSET: float = 3.5
const EYE_FORWARD_OFFSET: float = 6.0
const EYE_SIDE_OFFSET: float = 5.5
const EYE_RADIUS: float = 2.5

var _snake: SnakeState
var _palette: Palette


func _draw() -> void:
	if _snake == null or _palette == null or _snake.body.is_empty():
		return
	for i: int in range(_snake.body.size() - 1, 0, -1):
		var seg_rect: Rect2 = BoardLayout.cell_rect(_snake.body[i]).grow(-BODY_INSET)
		draw_rect(seg_rect, _palette.snake_body, true)
	var head_cell: Vector2i = _snake.body[0]
	var head_rect: Rect2 = BoardLayout.cell_rect(head_cell).grow(-HEAD_INSET)
	draw_rect(head_rect, _palette.snake_head, true)
	_draw_eyes(head_cell)


## Binds `snake` and `palette` and schedules a redraw.
func setup(snake: SnakeState, palette: Palette) -> void:
	_snake = snake
	_palette = palette
	queue_redraw()


## Schedules a redraw to reflect updated snake state.
func refresh() -> void:
	queue_redraw()


func _draw_eyes(head_cell: Vector2i) -> void:
	var dir: Vector2 = Vector2(_snake.direction)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var center: Vector2 = BoardLayout.cell_center(head_cell)
	var forward: Vector2 = dir * EYE_FORWARD_OFFSET
	var side: Vector2 = perp * EYE_SIDE_OFFSET
	draw_circle(center + forward + side, EYE_RADIUS, _palette.background)
	draw_circle(center + forward - side, EYE_RADIUS, _palette.background)
