class_name SnakeView
extends Node2D
## Renders the snake as a continuous, smoothly interpolated body ribbon with directional head.

const DEFAULT_BOARD_SIZE: Vector2i = Vector2i(30, 16)
const BODY_WIDTH: float = 26.0
const BODY_RADIUS: float = BODY_WIDTH * 0.5
const SPINE_WIDTH: float = 8.0
const SPINE_RADIUS: float = SPINE_WIDTH * 0.5
const TAIL_TIP_SCALE: float = 0.58
const HEAD_RADIUS: float = 15.0
const HEAD_TURN_SPEED: float = 28.0
const EYE_FORWARD_OFFSET: float = 5.0
const EYE_SIDE_OFFSET: float = 5.5
const EYE_SCLERA_RADIUS: float = 3.4
const EYE_PUPIL_RADIUS: float = 1.8
const PUPIL_LOOK_OFFSET: float = 1.1
const ANGLE_SNAP_THRESHOLD: float = 0.002
const MIN_SEGMENT_LENGTH: float = 0.5
const BORDER_EPSILON: float = 0.5
const WRAP_DISTANCE_THRESHOLD: float = BoardLayout.CELL_SIZE * 1.5

var _snake: SnakeState
var _palette: Palette
var _clock: TickClock
var _board_size: Vector2i = DEFAULT_BOARD_SIZE
var _prev_body: Array[Vector2i] = []
var _curr_body: Array[Vector2i] = []
var _last_drawn_t: float = -1.0
var _visual_angle: float = 0.0


func _process(delta: float) -> void:
	if _snake == null:
		return
	if _clock != null and not _clock.running:
		return
	var target_angle: float = _target_head_angle()
	var angle_diff: float = absf(angle_difference(_visual_angle, target_angle))
	var angle_changed: bool = angle_diff > ANGLE_SNAP_THRESHOLD
	if angle_changed:
		var weight: float = minf(1.0, delta * HEAD_TURN_SPEED)
		_visual_angle = lerp_angle(_visual_angle, target_angle, weight)

	if _clock != null:
		var t: float = _clock.progress()
		if not is_equal_approx(t, _last_drawn_t) or angle_changed:
			queue_redraw()
	elif angle_changed:
		queue_redraw()


func _draw() -> void:
	if _snake == null or _palette == null or _curr_body.is_empty():
		return
	var t: float = _current_t()
	_last_drawn_t = t

	var runs: Array[PackedVector2Array] = compute_path_runs(t)
	var spine_color: Color = _palette.snake_body.lightened(0.16)
	for run_idx: int in range(runs.size()):
		var run: PackedVector2Array = runs[run_idx]
		var is_tail_run: bool = run_idx == 0
		_draw_ribbon_run(run, _palette.snake_body, BODY_WIDTH, BODY_RADIUS, is_tail_run)
		_draw_ribbon_run(run, spine_color, SPINE_WIDTH, SPINE_RADIUS, is_tail_run)

	var head_pos: Vector2 = compute_head_position(t)
	_draw_head_at(head_pos)
	var mirrored_head: Vector2 = _wrap_mirrored_head(t, head_pos)
	if mirrored_head != head_pos:
		_draw_head_at(mirrored_head)


## Binds `snake`, `palette`, optional `clock`, and `board_size`, snapping visuals to the current body.
func setup(
	snake: SnakeState,
	palette: Palette,
	clock: TickClock = null,
	board_size: Vector2i = DEFAULT_BOARD_SIZE
) -> void:
	_snake = snake
	_palette = palette
	_clock = clock
	_board_size = board_size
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
		_visual_angle = 0.0
		queue_redraw()
		return
	_curr_body = _snake.body.duplicate()
	_prev_body = _curr_body.duplicate()
	_visual_angle = _target_head_angle()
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


## Returns the head's current rendered position in board pixels.
func current_head_position() -> Vector2:
	return compute_head_position(_current_t())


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
			var edges: Array[Vector2] = _wrap_edge_points(prev_pt, next_pt)
			var exit_edge: Vector2 = edges[0]
			var entry_edge: Vector2 = edges[1]
			if not current_run[current_run.size() - 1].is_equal_approx(exit_edge):
				current_run.append(exit_edge)
			runs.append(current_run)
			current_run = PackedVector2Array([entry_edge])
			if not entry_edge.is_equal_approx(next_pt):
				current_run.append(next_pt)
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


func _target_head_angle() -> float:
	if _snake == null or _snake.direction == Vector2i.ZERO:
		return 0.0
	return Vector2(_snake.direction).angle()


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


func _wrap_edge_points(prev_pt: Vector2, next_pt: Vector2) -> Array[Vector2]:
	var rect: Rect2 = BoardLayout.board_rect(_board_size)
	var delta: Vector2 = next_pt - prev_pt
	if absf(delta.x) >= absf(delta.y):
		if delta.x < 0.0:
			return [Vector2(rect.end.x, prev_pt.y), Vector2(rect.position.x, next_pt.y)]
		return [Vector2(rect.position.x, prev_pt.y), Vector2(rect.end.x, next_pt.y)]
	if delta.y < 0.0:
		return [Vector2(prev_pt.x, rect.end.y), Vector2(next_pt.x, rect.position.y)]
	return [Vector2(prev_pt.x, rect.position.y), Vector2(next_pt.x, rect.end.y)]


func _is_border_point(pt: Vector2, rect: Rect2) -> bool:
	return (
		absf(pt.x - rect.position.x) <= BORDER_EPSILON
		or absf(pt.x - rect.end.x) <= BORDER_EPSILON
		or absf(pt.y - rect.position.y) <= BORDER_EPSILON
		or absf(pt.y - rect.end.y) <= BORDER_EPSILON
	)


func _draw_ribbon_run(
	run: PackedVector2Array,
	color: Color,
	width: float,
	radius: float,
	taper_tail: bool
) -> void:
	var rect: Rect2 = BoardLayout.board_rect(_board_size)
	for i: int in range(run.size() - 1):
		var a: Vector2 = run[i]
		var b: Vector2 = run[i + 1]
		if taper_tail and i == 0 and not _is_border_point(a, rect):
			_draw_tapered_segment(a, b, width * TAIL_TIP_SCALE, width, color)
		else:
			draw_line(a, b, color, width, true)

	for i: int in range(run.size()):
		var pt: Vector2 = run[i]
		if _is_border_point(pt, rect):
			continue
		var cap_radius: float = radius * TAIL_TIP_SCALE if (taper_tail and i == 0) else radius
		draw_circle(pt, cap_radius, color)


func _draw_tapered_segment(
	from_pt: Vector2,
	to_pt: Vector2,
	from_width: float,
	to_width: float,
	color: Color
) -> void:
	var seg: Vector2 = to_pt - from_pt
	var seg_len: float = seg.length()
	if seg_len < MIN_SEGMENT_LENGTH:
		return
	var perp: Vector2 = Vector2(-seg.y, seg.x) / seg_len
	var half_from: Vector2 = perp * (from_width * 0.5)
	var half_to: Vector2 = perp * (to_width * 0.5)
	var quad: PackedVector2Array = PackedVector2Array([
		from_pt - half_from,
		from_pt + half_from,
		to_pt + half_to,
		to_pt - half_to,
	])
	draw_colored_polygon(quad, color)


func _draw_head_at(head_pos: Vector2) -> void:
	draw_circle(head_pos, HEAD_RADIUS, _palette.snake_head)
	_draw_eyes(head_pos)


func _wrap_mirrored_head(t: float, head_pos: Vector2) -> Vector2:
	if _curr_body.is_empty() or _prev_body.is_empty():
		return head_pos
	var delta: Vector2i = _curr_body[0] - _prev_body[0]
	if absi(delta.x) <= 1 and absi(delta.y) <= 1:
		return head_pos
	var exit_dir: Vector2 = Vector2(float(-signi(delta.x)), float(-signi(delta.y)))
	var board_span: Vector2 = Vector2(_board_size) * BoardLayout.CELL_SIZE
	var shift: Vector2 = Vector2(exit_dir.x * board_span.x, exit_dir.y * board_span.y)
	return head_pos - shift if t < 0.5 else head_pos + shift


func _draw_eyes(head_pos: Vector2) -> void:
	var dir: Vector2 = Vector2.from_angle(_visual_angle)
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var forward: Vector2 = dir * EYE_FORWARD_OFFSET
	var side: Vector2 = perp * EYE_SIDE_OFFSET
	var look_dir: Vector2 = dir
	var queued: Vector2i = _snake.peek_turn()
	if queued != Vector2i.ZERO:
		look_dir = Vector2(queued)
	var pupil_offset: Vector2 = look_dir * PUPIL_LOOK_OFFSET
	var sclera_color: Color = _palette.text
	var pupil_color: Color = _palette.background

	for sign_val: float in [1.0, -1.0]:
		var eye_pos: Vector2 = head_pos + forward + side * sign_val
		draw_circle(eye_pos, EYE_SCLERA_RADIUS, sclera_color)
		draw_circle(eye_pos + pupil_offset, EYE_PUPIL_RADIUS, pupil_color)
