class_name CollisionContext
extends HookContext
## Context for resolving a collision before death or movement blocking.

enum Kind { NONE, WALL, SELF, OBSTACLE }

var kind: Kind = Kind.NONE
var cell: Vector2i = Vector2i.ZERO
var fatal: bool = true
