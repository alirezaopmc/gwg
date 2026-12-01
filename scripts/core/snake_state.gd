class_name SnakeState
extends RefCounted
## Pure-logic snake body segments, direction, growth, and turn input buffer.

const MAX_TURN_BUFFER: int = 2

var body: Array[Vector2i] = []
var direction: Vector2i = Vector2i.RIGHT
var pending_growth: int = 0

var _turn_queue: Array[Vector2i] = []


func _init(start: Vector2i = Vector2i.ZERO, length: int = 3, dir: Vector2i = Vector2i.RIGHT) -> void:
	reset(start, length, dir)


## Resets the snake at `start` with `length` segments extending opposite `dir`.
func reset(start: Vector2i, length: int, dir: Vector2i) -> void:
	assert(length >= 1, "SnakeState.reset: length must be at least 1")
	assert(dir != Vector2i.ZERO, "SnakeState.reset: dir must be non-zero")
	body.clear()
	_turn_queue.clear()
	pending_growth = 0
	direction = dir
	for i: int in range(length):
		body.append(start - dir * i)


## Buffers a turn direction if buffer has space and `dir` is perpendicular to the latest direction.
func queue_turn(dir: Vector2i) -> bool:
	if _turn_queue.size() >= MAX_TURN_BUFFER:
		return false
	if dir == Vector2i.ZERO:
		return false
	var ref: Vector2i = direction if _turn_queue.is_empty() else _turn_queue[_turn_queue.size() - 1]
	if dir == ref or dir == -ref:
		return false
	_turn_queue.append(dir)
	return true


## Applies the next buffered turn direction, if any.
func pop_turn() -> void:
	if _turn_queue.is_empty():
		return
	direction = _turn_queue[0]
	_turn_queue.remove_at(0)


## Returns the next buffered turn direction, or `Vector2i.ZERO` if none is queued.
func peek_turn() -> Vector2i:
	if _turn_queue.is_empty():
		return Vector2i.ZERO
	return _turn_queue[0]


## Returns the head cell (first element of `body`).
func head() -> Vector2i:
	assert(not body.is_empty(), "SnakeState.head: body is empty")
	return body[0]


## Returns the tail cell (last element of `body`).
func tail() -> Vector2i:
	assert(not body.is_empty(), "SnakeState.tail: body is empty")
	return body[body.size() - 1]


## Advances the head to `to`, consuming `pending_growth` or dropping the tail.
func advance(to: Vector2i) -> void:
	body.push_front(to)
	if pending_growth > 0:
		pending_growth -= 1
	elif not body.is_empty():
		body.remove_at(body.size() - 1)


## Returns true if `cell` is occupied by any body segment (optionally excluding the tail).
func occupies(cell: Vector2i, ignore_tail: bool) -> bool:
	var limit: int = body.size() - 1 if ignore_tail else body.size()
	for i: int in range(limit):
		if body[i] == cell:
			return true
	return false
