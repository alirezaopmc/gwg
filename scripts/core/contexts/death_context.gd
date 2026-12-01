class_name DeathContext
extends HookContext
## Context passed when a fatal collision triggers death, allowing cancellation.

var cause: CollisionContext.Kind = CollisionContext.Kind.NONE
var cancelled: bool = false
