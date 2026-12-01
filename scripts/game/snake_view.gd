class_name SnakeView
extends Node2D
## Renders the snake as a continuous, smoothly interpolated body ribbon with directional head.

const BODY_WIDTH: float = 26.0
const BODY_RADIUS: float = BODY_WIDTH * 0.5
const SPINE_WIDTH: float = 8.0
const SPINE_RADIUS: float = SPINE_WIDTH * 0.5
const HEAD_RADIUS: float = 15.0
const EYE_FORWARD_OFFSET: float = 5.5
const EYE_SIDE_OFFSET: float = 5.5
const EYE_RADIUS: float = 2.6
const WRAP_DISTANCE_THRESHOLD: float = BoardLayout.CELL_SIZE * 1.5

var _snake: SnakeState
var _palette: Palette
var _clock: TickClock
var _prev_body: Array[Vector2i] = []
var _curr_body: Array[Vector2i] = []
var _last_drawn_t: float = -1.0


func _process(_delta: float) -> void:
	if _snake == null or _clock == null or not _clock.running:
		return
	var t: float = _clock.progress()
	if not is_equal_approx(t, _last_drawn_t):
		queue_redraw()


func _draw() -> void:
	if _snake == null or _palette == null or _curr_body.is_empty():
		return
	var t: float = _current_t()
	_last_drawn_t = t

	var runs: Array[PackedVector2Array] = compute_path_runs(t)
	var spine_color: Color = _palette.snake_body.lightened(0.16)
	for run: PackedVector2Array in runs:
		_draw_ribbon_run(run, _palette.snake_body, BODY_WIDTH, BODY_RADIUS)
		_draw_ribbon_run(run, spine_color, SPINE_WIDTH, SPINE_RADIUS)

	var head_pos: Vector2 = compute_head_position(t)
	draw_circle(head_pos, HEAD_RADIUS, _palette.snake_head)
	_draw_eyes(head_pos)


## Binds `snake`, `palette`, and optional `clock`, snapping visuals to the current body.
func setup(snake: SnakeState, palette: Palette, clock: TickClock = null) -> void:
	_snake = snake
	_palette = palette
	_clock = clock
	snap_to_current()


## Records a movement tick transition from the previous displayed body to `snake.body`.
func advance_to_current() -> void:
	if _snake == null:
		return
	_prev_body = _curr_body.duplicate()
	_curr_body = _snake.body.duplicate()
	if _prev_body.is_empty():
		_prev_body = _curr_body.duplicate()
	_last_drawn_t = -1.0
	queue_redraw()


## Snaps the visual body directly to `snake.body` with no interpolation offset.
func snap_to_current() -> void:
	if _snake == null:
		_prev_body.clear()
		_curr_body.clear()
		queue_redraw()
		return
	_curr_body = _snake.body.duplicate()
	_prev_body = _curr_body.duplicate()
	_last_drawn_t = -1.0
	queue_redraw()


## Schedules a redraw from the current snake state (snapping if body size dropped/reset).
func refresh() -> void:
	if _snake == null:
		return
	if _curr_body.is_empty():
		snap_to_current()
	else:
		queue_redraw()


## Computes contiguous polyline runs (from tail to head) at normalized tick progress `t`.
func compute_path_runs(t: float) -> Array[PackedVector2Array]:
	var clamped_t: float = clampf(t, 0.0, 1.0)
	var points: Array[Vector2] = _build_interpolated_points(clamped_t)
	var runs: Array[PackedVector2Array] = []
	if points.is_empty():
		return runs

	var current_run: PackedVector2Array = PackedVector2Array([points[0]])
	for i: int in range(1, points.size()):
		var prev_pt: Vector2 = points[i - 1]
		var next_pt: Vector2 = points[i]
		if prev_pt.distance_to(next_pt) > WRAP_DISTANCE_THRESHOLD:
			runs.append(current_run)
			current_run = PackedVector2Array([next_pt])
		else:
			current_run.append(next_pt)
	runs.append(current_run)
	return runs


## Returns the interpolated head center position at normalized tick progress `t`.
func compute_head_position(t: float) -> Vector2:
	var clamped_t: float = clampf(t, 0.0, 1.0)
	if _curr_body.is_empty():
		return Vector2.ZERO
	var curr_head: Vector2i = _curr_body[0]
	var prev_head: Vector2i = _prev_body[0] if not _prev_body.is_empty() else curr_head
	return _interpolate_step(prev_head, curr_head, clamped_t)


func _current_t() -> float:
	if _clock == null:
		return 1.0
	if _prev_body == _curr_body:
		return 1.0
	return _clock.progress()


func _build_interpolated_points(t: float) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var curr_count: int = _curr_body.size()
	if curr_count == 0:
		return pts

	if _prev_body == _curr_body or _prev_body.is_empty():
		for i: int in range(curr_count - 1, -1, -1):
			pts.append(BoardLayout.cell_center(_curr_body[i]))
		return pts

	var prev_tail: Vector2i = _prev_body[_prev_body.size() - 1]
	var curr_tail: Vector2i = _curr_body[curr_count - 1]
	var tail_pos: Vector2 = _interpolate_step(prev_tail, curr_tail, t)
	pts.append(tail_pos)

	# Keep all interior corners anchored on grid centers so turns never cut diagonally.
	for i: int in range(curr_count - 1, 0, -1):
		var corner: Vector2 = BoardLayout.cell_center(_curr_body[i])
		if not pts[pts.size() - 1].is_equal_approx(corner):
			pts.append(corner)

	var head_pos: Vector2 = compute_head_position(t)
	if not pts[pts.size() - 1].is_equal_approx(head_pos):
		pts.append(head_pos)
	return pts


func _interpolate_step(from_cell: Vector2i, to_cell: Vector2i, t: float) -> Vector2:
	var from_pos: Vector2 = BoardLayout.cell_center(from_cell)
	if from_cell == to_cell:
		return from_pos
	var delta: Vector2i = to_cell - from_cell
	if absi(delta.x) <= 1 and absi(delta.y) <= 1:
		return from_pos.lerp(BoardLayout.cell_center(to_cell), t)
	# Wraparound: exit out of `from_cell` for first half of tick, enter `to_cell` for second half.
	var exit_dir: Vector2 = Vector2(float(-signi(delta.x)), float(-signi(delta.y)))
	if t < 0.5:
		return from_pos + exit_dir * (BoardLayout.CELL_SIZE * t)
	var to_pos: Vector2 = BoardLayout.cell_center(to_cell)
	return to_pos - exit_dir * (BoardLayout.CELL_SIZE * (1.0 - t))


func _draw_ribbon_run(run: PackedVector2Array, color: Color, width: float, radius: float) -> void:
	if run.size() >= 2:
		draw_polyline(run, color, width, true)
	for pt: Vector2 in run:
		draw_circle(pt, radius, color)


func _draw_eyes(head_pos: Vector2) -> void:
	var dir: Vector2 = Vector2(_snake.direction)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var forward: Vector2 = dir * EYE_FORWARD_OFFSET
	var side: Vector2 = perp * EYE_SIDE_OFFSET
	draw_circle(head_pos + forward + side, EYE_RADIUS, _palette.background)
	draw_circle(head_pos + forward - side, EYE_RADIUS, _palette.background)
