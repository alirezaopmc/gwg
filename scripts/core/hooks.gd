class_name Hooks
extends RefCounted
## Hook name constants used by HookBus pipelines.

const ON_RUN_START: StringName = &"on_run_start"
const ON_STAGE_START: StringName = &"on_stage_start"
const ON_STAGE_CLEAR: StringName = &"on_stage_clear"
const ON_TICK_BEGIN: StringName = &"on_tick_begin"
const MODIFY_DIRECTION: StringName = &"modify_direction"
const RESOLVE_MOVE: StringName = &"resolve_move"
const RESOLVE_COLLISION: StringName = &"resolve_collision"
const ON_ITEM_CONTACT: StringName = &"on_item_contact"
const ON_FOOD_EATEN: StringName = &"on_food_eaten"
const CHOOSE_FOOD_SPAWN: StringName = &"choose_food_spawn"
const ON_DEATH: StringName = &"on_death"
const ON_TICK_END: StringName = &"on_tick_end"
const MODIFY_TICK_INTERVAL: StringName = &"modify_tick_interval"
const MODIFY_DRAFT: StringName = &"modify_draft"
