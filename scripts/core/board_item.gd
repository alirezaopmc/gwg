class_name BoardItem
extends RefCounted
## Runtime instance of an ItemDef placed at a specific board cell.

var cell: Vector2i = Vector2i.ZERO
var def: ItemDef
var ttl_ticks: int = -1
var source: Object


func _init(p_cell: Vector2i, p_def: ItemDef, p_source: Object = null) -> void:
	cell = p_cell
	def = p_def
	source = p_source
