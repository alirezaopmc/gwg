class_name TickResult
extends RefCounted
## Outcome of a single simulation tick produced by Rules.step.

var moved: bool = false
var died: bool = false
var death_cancelled: bool = false
var death_cause: CollisionContext.Kind = CollisionContext.Kind.NONE
var eaten: Array[BoardItem] = []
var stage_cleared: bool = false
var score_delta: int = 0
