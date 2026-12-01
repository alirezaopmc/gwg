class_name ItemLayer
extends Node2D
## Instantiates and frees item view scenes in sync with BoardState signals.

var _board: BoardState
var _views: Dictionary[BoardItem, Node2D] = {}


func _exit_tree() -> void:
	_disconnect_board()


## Binds to `board`, clears prior views, and spawns views for all current items.
func setup(board: BoardState) -> void:
	_disconnect_board()
	_clear_views()
	_board = board
	if _board == null:
		return
	_board.item_added.connect(_on_item_added)
	_board.item_removed.connect(_on_item_removed)
	for cell: Vector2i in _board.items:
		_on_item_added(_board.items[cell])


func _on_item_added(item: BoardItem) -> void:
	if item == null or item.def == null or item.def.view_scene == null:
		return
	if _views.has(item):
		return
	var view: Node2D = item.def.view_scene.instantiate() as Node2D
	if view == null:
		push_warning("ItemLayer: view_scene root is not a Node2D for item %s" % item.def.id)
		return
	view.position = BoardLayout.cell_center(item.cell)
	add_child(view)
	_views[item] = view


func _on_item_removed(item: BoardItem) -> void:
	if item == null or not _views.has(item):
		return
	var view: Node2D = _views[item]
	_views.erase(item)
	if is_instance_valid(view):
		view.queue_free()


func _clear_views() -> void:
	for item: BoardItem in _views:
		var view: Node2D = _views[item]
		if is_instance_valid(view):
			view.queue_free()
	_views.clear()


func _disconnect_board() -> void:
	if _board == null:
		return
	if _board.item_added.is_connected(_on_item_added):
		_board.item_added.disconnect(_on_item_added)
	if _board.item_removed.is_connected(_on_item_removed):
		_board.item_removed.disconnect(_on_item_removed)
