extends TestCase


func test_add_rejects_occupied_and_outside() -> void:
	var board: BoardState = BoardState.new(Vector2i(4, 4))
	var def: ItemDef = ItemDef.new()
	assert_false(board.add_item(BoardItem.new(Vector2i(-1, 0), def)), "negative x")
	assert_false(board.add_item(BoardItem.new(Vector2i(4, 0), def)), "x at width")
	assert_false(board.add_item(BoardItem.new(Vector2i(0, -1), def)), "negative y")
	assert_false(board.add_item(BoardItem.new(Vector2i(0, 4), def)), "y at height")

	var first: BoardItem = BoardItem.new(Vector2i(1, 2), def)
	assert_true(board.add_item(first))
	assert_false(board.add_item(BoardItem.new(Vector2i(1, 2), def)), "occupied cell")
	assert_eq(board.item_at(Vector2i(1, 2)), first)


func test_remove_items_from_only_removes_that_source() -> void:
	var board: BoardState = BoardState.new(Vector2i(4, 4))
	var def: ItemDef = ItemDef.new()
	var source_a: RefCounted = RefCounted.new()
	var source_b: RefCounted = RefCounted.new()
	var item_a1: BoardItem = BoardItem.new(Vector2i(0, 0), def, source_a)
	var item_a2: BoardItem = BoardItem.new(Vector2i(1, 0), def, source_a)
	var item_b: BoardItem = BoardItem.new(Vector2i(2, 0), def, source_b)
	var item_none: BoardItem = BoardItem.new(Vector2i(3, 0), def, null)
	board.add_item(item_a1)
	board.add_item(item_a2)
	board.add_item(item_b)
	board.add_item(item_none)

	board.remove_items_from(source_a)
	assert_eq(board.item_at(Vector2i(0, 0)), null)
	assert_eq(board.item_at(Vector2i(1, 0)), null)
	assert_eq(board.item_at(Vector2i(2, 0)), item_b)
	assert_eq(board.item_at(Vector2i(3, 0)), item_none)


func test_signals_fire_on_add_and_remove() -> void:
	var board: BoardState = BoardState.new(Vector2i(4, 4))
	var def: ItemDef = ItemDef.new()
	var added_count: Array[int] = [0]
	var removed_count: Array[int] = [0]
	board.item_added.connect(func(_item: BoardItem) -> void: added_count[0] += 1)
	board.item_removed.connect(func(_item: BoardItem) -> void: removed_count[0] += 1)

	var item_a: BoardItem = BoardItem.new(Vector2i(1, 1), def)
	var item_b: BoardItem = BoardItem.new(Vector2i(2, 2), def)
	board.add_item(item_a)
	board.add_item(BoardItem.new(Vector2i(1, 1), def))
	board.add_item(item_b)
	board.remove_item(item_a)
	board.remove_item(item_a)
	board.clear()

	assert_eq(added_count[0], 2)
	assert_eq(removed_count[0], 2)


func test_random_free_cell_avoids_snake_and_items() -> void:
	var board: BoardState = BoardState.new(Vector2i(3, 1))
	var snake: SnakeState = SnakeState.new(Vector2i(1, 0), 2, Vector2i.RIGHT)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	for _i: int in range(20):
		assert_eq(board.random_free_cell(rng, snake), Vector2i(2, 0))

	var board_with_item: BoardState = BoardState.new(Vector2i(3, 1))
	var short_snake: SnakeState = SnakeState.new(Vector2i(0, 0), 1, Vector2i.RIGHT)
	board_with_item.add_item(BoardItem.new(Vector2i(1, 0), ItemDef.new()))
	for _i: int in range(20):
		assert_eq(board_with_item.random_free_cell(rng, short_snake), Vector2i(2, 0))


func test_random_free_cell_returns_none_when_full() -> void:
	var board: BoardState = BoardState.new(Vector2i(2, 1))
	var snake: SnakeState = SnakeState.new(Vector2i(1, 0), 2, Vector2i.RIGHT)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	assert_eq(board.random_free_cell(rng, snake), BoardState.NO_CELL)
