class_name BoardState
extends RefCounted
## Grid state holding board dimensions and active BoardItems keyed by cell.

signal item_added(item: BoardItem)
signal item_removed(item: BoardItem)

const NO_CELL: Vector2i = Vector2i(-1, -1)

var size: Vector2i = Vector2i.ZERO
var items: Dictionary[Vector2i, BoardItem] = {}


func _init(p_size: Vector2i) -> void:
	size = p_size


## Returns true when cell lies within [0, size).
func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


## Returns the BoardItem at cell, or null if empty.
func item_at(cell: Vector2i) -> BoardItem:
	if not items.has(cell):
		return null
	return items[cell]


## Places item on the board; returns false if invalid, out of bounds, or occupied.
func add_item(item: BoardItem) -> bool:
	if item == null or not is_inside(item.cell) or items.has(item.cell):
		return false
	items[item.cell] = item
	item_added.emit(item)
	return true


## Removes item if it is currently stored at item.cell.
func remove_item(item: BoardItem) -> void:
	if item == null or not items.has(item.cell):
		return
	if items[item.cell] != item:
		return
	items.erase(item.cell)
	item_removed.emit(item)


## Removes every item spawned by source.
func remove_items_from(source: Object) -> void:
	var to_remove: Array[BoardItem] = []
	for cell: Vector2i in items:
		var item: BoardItem = items[cell]
		if item.source == source:
			to_remove.append(item)
	for item: BoardItem in to_remove:
		remove_item(item)


## Removes all items from the board and emits item_removed for each.
func clear() -> void:
	var removed: Array[BoardItem] = []
	for cell: Vector2i in items:
		removed.append(items[cell])
	items.clear()
	for item: BoardItem in removed:
		item_removed.emit(item)


## Picks a uniformly random cell free of items and snake segments, or NO_CELL if full.
func random_free_cell(rng: RandomNumberGenerator, snake: SnakeState) -> Vector2i:
	var free_cells: Array[Vector2i] = []
	for y: int in range(size.y):
		for x: int in range(size.x):
			var cell: Vector2i = Vector2i(x, y)
			if items.has(cell):
				continue
			if snake != null and snake.occupies(cell, false):
				continue
			free_cells.append(cell)
	if free_cells.is_empty():
		return NO_CELL
	return free_cells[rng.randi_range(0, free_cells.size() - 1)]
