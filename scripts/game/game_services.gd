class_name GameServices
extends RefCounted
## Facade exposing world operations and view/clock signals to active effects.

signal interval_refresh_requested
signal hitstop_requested(seconds: float)

var world: World
var view: ViewLayers


## Spawns an ItemDef at cell attributed to source; returns null if placement fails.
func spawn_item(def: ItemDef, cell: Vector2i, source: Object) -> BoardItem:
	if world == null or def == null:
		return null
	var item: BoardItem = BoardItem.new(cell, def, source)
	if not world.board.add_item(item):
		return null
	return item


## Removes all board items previously spawned by source.
func remove_items_from(source: Object) -> void:
	if world == null or source == null:
		return
	world.board.remove_items_from(source)


## Notifies listeners (such as RunController) to recompute the tick interval.
func request_interval_refresh() -> void:
	interval_refresh_requested.emit()


## Requests a brief simulation hitstop pause in seconds.
func request_hitstop(seconds: float) -> void:
	hitstop_requested.emit(seconds)
