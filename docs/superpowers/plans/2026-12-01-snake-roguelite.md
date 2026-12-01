# Snake Roguelite Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A grid snake game with stages, a pick-1-of-3 modifier draft between stages, and timed events, where modifiers/events are self-contained scenes that change rules through hooks.

**Architecture:** Pure-logic simulation (`RefCounted`: `World`, `SnakeState`, `BoardState`, `Rules`) driven by a `HookBus` pipeline with mutable context objects. A flow layer of Nodes (`Game`, `RunController`, `TickClock`, `EffectHost`, `EventDirector`) runs it and emits signals; views only render state. Effects are Nodes that register hooks and add visuals through an injected `GameServices`.

**Tech Stack:** Godot 4.7.2, GDScript (fully static typed), GL Compatibility, in-repo headless test runner.

**Spec:** `docs/superpowers/specs/2026-12-01-snake-roguelite-design.md` and `docs/game-design.md` (rules, numbers and card text; wins on any conflict) — read both before any task.

## Global Constraints

- Follow `AGENTS.md`: static types everywhere (`untyped_declaration` is an error), `StringName` literals for actions/signals/hooks, one script per scene root, `class_name` = PascalCase file name, signals in past tense, no magic numbers.
- Board 30×16 cells, cell 36 px, board origin `(36, 72)` in a 1152×648 viewport; HUD strip is the top 72 px.
- Rarity weights: common 60 / rare 30 / epic 10. Stage goal `5 + 2·(stage-1)`. Tick interval `max(0.06, 0.15 · 0.92^(stage-1))` s. Stage-clear bonus `10·stage`. Run starts with an empty board and the snake (length 3) at `(15, 8)` facing right; the board and snake carry over between stages, and each stage after the first adds 1 obstacle. 3 s countdown at run start, after a pick and on resume. Smooth gliding snake rendering. Keyboard + one-finger swipe (30 px) input.
- Events: first possible at stage 2; after 15–25 s of unpaused play a 3 s warning, then the event; max one warned or active at a time; the delay restarts when the event ends.
- All randomness uses the run's `RandomNumberGenerator` (`World.rng`).
- No third-party addons. Core never references a specific modifier/event.
- Checks after every task: `Godot --headless --path . --import` (no errors) and `Godot --headless --path . --script res://tests/run_tests.gd` (exit 0). `Godot` = `/Applications/Godot.app/Contents/MacOS/Godot`.
- Before the first task that adds UI (Task 8), run `ui-consistency:finding-patterns`. The project has no UI yet, so the screens in Tasks 8 and 11 set the patterns; record them.

**Calls this plan makes beyond the spec** (minor, builder-level):
- Contexts carry one `world: World` (which holds `run`, `board`, `snake`, `rng`, `hooks`) instead of four separate fields.
- `BoardState` emits `item_added` / `item_removed`, so views stay in sync with items spawned outside ticks.
- `GameServices` drops the `signals` field (no v1 effect needs it); it exposes `interval_refresh_requested` and `hitstop_requested` signals instead of methods so it stays decoupled from Nodes.
- A collision made non-fatal by a hook means "the snake does not advance this tick". No v1 content relies on passing through.

## Review Focus

1. **Board has no free cell** (likely, since the snake keeps its length across stages) → food spawn or obstacle placement is skipped, nothing crashes or loops forever. Tests: Task 4 `test_random_free_cell_returns_none_when_full`, Task 5 `test_obstacle_skipped_when_no_safe_cell`, Task 6 `test_full_board_skips_respawn`.
2. **Several keys pressed within one tick** (moving right, press up then left) → both turns apply on consecutive ticks; a reversal (left while moving right) is ignored. Tests: Task 3.
3. **Moving into the tail's cell** → legal when not growing, fatal when growing. Tests: Task 6.
4. **Effect removed mid-run** (event expiry, stage clear, run end) → no hooks, items, or visuals left behind, and a freed handler never gets called. Tests: Task 2 `test_skips_invalid_callables`, Task 9 `test_teardown_removes_hooks_and_visuals`, Task 15 `test_food_rain_cleans_up`.
5. **Pause or draft while an event runs** → event time does not pass and no new event fires; stage clear ends the event. Tests: Task 9 `test_paused_host_freezes_event`, `test_end_event_tears_down`; Task 12 `test_paused_director_does_not_fire`; Task 11 play check.

---

### Task 1: Headless test runner

**Files:**
- Create: `tests/framework/test_case.gd`, `tests/run_tests.gd`, `tests/test_framework.gd`

**Interfaces:**
- Produces: `class_name TestCase extends RefCounted` with `var tree: SceneTree`, `var failures: PackedStringArray`, `func before_each() -> void` (virtual), `func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void`, `func assert_true(cond: bool, msg: String = "") -> void`, `func assert_false(cond: bool, msg: String = "") -> void`.
- Produces: runner command `Godot --headless --path . --script res://tests/run_tests.gd [-- --filter=<substring>]`, exit code 1 on any failure.

- [ ] **Step 1: Write `tests/test_framework.gd`** (a self-test that passes once the framework exists)

```gdscript
extends TestCase

func test_assert_eq_records_mismatch() -> void:
	var probe := TestCase.new()
	probe.assert_eq(1, 2, "probe")
	assert_eq(probe.failures.size(), 1)

func test_assert_true_passes() -> void:
	var probe := TestCase.new()
	probe.assert_true(true)
	assert_eq(probe.failures.size(), 0)
```

- [ ] **Step 2: Run** `Godot --headless --path . --script res://tests/run_tests.gd` → fails (runner missing).
- [ ] **Step 3: Implement `TestCase`** — asserts append `"<msg>: expected <e>, got <a>"` to `failures`. `assert_eq` compares arrays element-wise, so a typed `Array[Vector2i]` equals an untyped literal with the same elements.
- [ ] **Step 4: Implement `tests/run_tests.gd`** (`extends SceneTree`; `_initialize()` starts a `_run_all()` coroutine that ends with `quit(code)`): list `res://tests/` (root only) for `test_*.gd`; apply `--filter=` from `OS.get_cmdline_user_args()` to file or method names; for each script `new()` it, set `tree = self`, then for each method whose name starts with `test_` call `before_each()` and `await` the method (so coroutine tests work); print `PASS file::method` or `FAIL file::method — <failures>`; print totals; exit 1 if any failed, else 0.
- [ ] **Step 5: Run** `Godot --headless --path . --import` then the runner → `2 passed, 0 failed`, exit 0.
- [ ] **Step 6: Commit** `test: add headless GDScript test runner`

---

### Task 2: Hook bus

**Files:**
- Create: `scripts/core/hooks.gd`, `scripts/core/hook_bus.gd`, `scripts/core/hook_context.gd`
- Test: `tests/test_hook_bus.gd`

**Interfaces:**
- Produces: `class_name Hooks` — constants only: `ON_RUN_START`, `ON_STAGE_START`, `ON_STAGE_CLEAR`, `ON_TICK_BEGIN`, `MODIFY_DIRECTION`, `RESOLVE_MOVE`, `RESOLVE_COLLISION`, `ON_ITEM_CONTACT`, `ON_FOOD_EATEN`, `CHOOSE_FOOD_SPAWN`, `ON_DEATH`, `ON_TICK_END`, `MODIFY_TICK_INTERVAL`, `MODIFY_DRAFT` (each `:= &"<snake_case name>"`).
- Produces: `class_name HookContext extends RefCounted` with `var stopped: bool = false` (Task 5 adds `var world: World`).
- Produces: `class_name HookBus extends RefCounted` with `register(hook: StringName, handler: Callable, priority: int = 0, owner: Object = null) -> void`, `unregister_owner(owner: Object) -> void`, `run(hook: StringName, ctx: HookContext) -> HookContext`, `has_handlers(hook: StringName) -> bool`.
- Handlers have signature `func(ctx: HookContext) -> void` (subclass-typed in practice).

- [ ] **Step 1: Write failing tests**

```gdscript
extends TestCase

var log: PackedStringArray

func before_each() -> void:
	log = PackedStringArray()

func test_runs_by_priority_then_registration_order() -> void:
	var bus := HookBus.new()
	bus.register(&"h", func(_c: HookContext) -> void: log.append("b"), 10)
	bus.register(&"h", func(_c: HookContext) -> void: log.append("a"), 0)
	bus.register(&"h", func(_c: HookContext) -> void: log.append("c"), 10)
	bus.run(&"h", HookContext.new())
	assert_eq(log, PackedStringArray(["a", "b", "c"]))

func test_stopped_ends_chain() -> void:
	var bus := HookBus.new()
	bus.register(&"h", func(c: HookContext) -> void: c.stopped = true)
	bus.register(&"h", func(_c: HookContext) -> void: log.append("x"), 1)
	bus.run(&"h", HookContext.new())
	assert_eq(log.size(), 0)

func test_unregister_owner_removes_only_its_handlers() -> void:
	var bus := HookBus.new()
	var owner := RefCounted.new()
	bus.register(&"h", func(_c: HookContext) -> void: log.append("owned"), 0, owner)
	bus.register(&"h", func(_c: HookContext) -> void: log.append("free"))
	bus.unregister_owner(owner)
	bus.run(&"h", HookContext.new())
	assert_eq(log, PackedStringArray(["free"]))

func test_skips_invalid_callables() -> void:
	var bus := HookBus.new()
	var node := Node.new()
	bus.register(&"h", node.queue_free, 0, node)  # any bound method
	node.free()
	bus.run(&"h", HookContext.new())  # must not error
	assert_false(bus.has_handlers(&"h"))
```

- [ ] **Step 2: Run** runner with `--filter=hook_bus` → FAIL (classes missing).
- [ ] **Step 3: Implement** the three classes. `HookBus` stores per hook an array of `{handler, priority, owner, order}` kept sorted on insert; `run` drops entries whose `handler.is_valid()` is false.
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(core): add HookBus pipeline`

---

### Task 3: Snake state and input buffer

**Files:**
- Create: `scripts/core/snake_state.gd`
- Test: `tests/test_snake_state.gd`

**Interfaces:**
- Produces: `class_name SnakeState extends RefCounted`
  - `var body: Array[Vector2i]` (head first), `var direction: Vector2i`, `var pending_growth: int`
  - `func _init(start: Vector2i = Vector2i.ZERO, length: int = 3, dir: Vector2i = Vector2i.RIGHT) -> void` → calls `reset`
  - `func reset(start: Vector2i, length: int, dir: Vector2i) -> void` — body extends opposite to `dir`; clears buffer and growth
  - `func queue_turn(dir: Vector2i) -> bool` — rejects when buffer has 2, when `dir` equals or reverses the last queued (or current) direction
  - `func pop_turn() -> void` — applies the next queued direction, if any
  - `func head() -> Vector2i`, `func tail() -> Vector2i`
  - `func advance(to: Vector2i) -> void` — prepend `to`; drop tail unless `pending_growth > 0` (then decrement)
  - `func occupies(cell: Vector2i, ignore_tail: bool) -> bool`

- [ ] **Step 1: Write failing tests**

```gdscript
extends TestCase

func test_reset_lays_body_behind_head() -> void:
	var s := SnakeState.new(Vector2i(15, 8), 3, Vector2i.RIGHT)
	assert_eq(s.body, [Vector2i(15, 8), Vector2i(14, 8), Vector2i(13, 8)])

func test_two_turns_in_one_tick_apply_on_consecutive_ticks() -> void:
	var s := SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	assert_true(s.queue_turn(Vector2i.UP))
	assert_true(s.queue_turn(Vector2i.LEFT))
	s.pop_turn()
	assert_eq(s.direction, Vector2i.UP)
	s.pop_turn()
	assert_eq(s.direction, Vector2i.LEFT)

func test_reversal_and_third_turn_rejected() -> void:
	var s := SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	assert_false(s.queue_turn(Vector2i.LEFT))
	assert_true(s.queue_turn(Vector2i.UP))
	assert_true(s.queue_turn(Vector2i.RIGHT))
	assert_false(s.queue_turn(Vector2i.DOWN))

func test_advance_grows_only_with_pending_growth() -> void:
	var s := SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	s.advance(Vector2i(6, 5))
	assert_eq(s.body.size(), 3)
	s.pending_growth = 1
	s.advance(Vector2i(7, 5))
	assert_eq(s.body.size(), 4)
	assert_eq(s.pending_growth, 0)

func test_occupies_can_ignore_tail() -> void:
	var s := SnakeState.new(Vector2i(5, 5), 3, Vector2i.RIGHT)
	assert_true(s.occupies(Vector2i(3, 5), false))
	assert_false(s.occupies(Vector2i(3, 5), true))
```

- [ ] **Step 2: Run** `--filter=snake_state` → FAIL.
- [ ] **Step 3: Implement `SnakeState`.**
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(core): add SnakeState with turn buffer`

---

### Task 4: Board, items and item definitions

**Files:**
- Create: `scripts/core/defs/item_def.gd`, `scripts/core/defs/food_def.gd`, `scripts/core/defs/obstacle_def.gd`, `scripts/core/board_item.gd`, `scripts/core/board_state.gd`
- Test: `tests/test_board_state.gd`

**Interfaces:**
- Produces: `class_name ItemDef extends Resource` — `@export var id: StringName`, `@export var view_scene: PackedScene`, `@export var blocks: bool = false`, `func on_contact(ctx: ContactContext) -> void` (virtual, no-op). `ContactContext` arrives in Task 5; until then type the parameter as `HookContext` and narrow it in Task 5.
- Produces: `class_name FoodDef extends ItemDef` — `@export var score: int = 1`, `@export var growth: int = 1`, `@export var counts_for_goal: bool = true`.
- Produces: `class_name ObstacleDef extends ItemDef` — `blocks` defaults to `true`.
- Produces: `class_name BoardItem extends RefCounted` — `var cell: Vector2i`, `var def: ItemDef`, `var ttl_ticks: int = -1` (−1 = forever), `var source: Object`; `_init(p_cell: Vector2i, p_def: ItemDef, p_source: Object = null)`.
- Produces: `class_name BoardState extends RefCounted`
  - `signal item_added(item: BoardItem)`, `signal item_removed(item: BoardItem)`
  - `const NO_CELL := Vector2i(-1, -1)`
  - `var size: Vector2i`, `var items: Dictionary[Vector2i, BoardItem]`
  - `_init(p_size: Vector2i)`, `is_inside(cell) -> bool`, `item_at(cell) -> BoardItem` (null if none), `add_item(item) -> bool` (false if occupied or outside), `remove_item(item) -> void`, `remove_items_from(source: Object) -> void`, `clear() -> void` (emits `item_removed` for each), `random_free_cell(rng: RandomNumberGenerator, snake: SnakeState) -> Vector2i` (uniform over free cells; `NO_CELL` if none).

- [ ] **Step 1: Write failing tests** — `test_add_rejects_occupied_and_outside`, `test_remove_items_from_only_removes_that_source`, `test_signals_fire_on_add_and_remove` (count emissions via a lambda), `test_random_free_cell_avoids_snake_and_items` (3×1 board, snake on 2 cells → always the third over 20 draws), `test_random_free_cell_returns_none_when_full` (2×1 board fully covered → `BoardState.NO_CELL`).
- [ ] **Step 2: Run** `--filter=board_state` → FAIL.
- [ ] **Step 3: Implement** the five classes. `random_free_cell` builds the list of free cells and picks `rng.randi_range` (no retry loop).
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(core): add BoardState and item definitions`

---

### Task 5: Run config, run state, world and contexts

**Files:**
- Create: `scripts/core/run_config.gd`, `scripts/core/run_state.gd`, `scripts/core/world.gd`, `scripts/core/contexts/{tick,direction,move,collision,contact,eat,spawn,death,interval,stage}_context.gd`, `tests/framework/test_worlds.gd`
- Modify: `scripts/core/hook_context.gd` (add `var world: World`), `scripts/core/defs/item_def.gd` (narrow `on_contact` to `ContactContext`)
- Create resources: `resources/items/food.tres` (FoodDef, id `&"food"`), `resources/items/obstacle.tres` (ObstacleDef, id `&"obstacle"`), `resources/run_config.tres` (RunConfig referencing both). `view_scene` left empty until Task 8.
- Test: `tests/test_world.gd`

**Interfaces:**
- Produces: `class_name RunConfig extends Resource` — exports `board_size := Vector2i(30, 16)`, `start_length := 3`, `base_goal := 5`, `goal_step := 2`, `base_interval := 0.15`, `interval_decay := 0.92`, `min_interval := 0.06`, `stage_clear_bonus := 10`, `obstacles_per_stage := 1`, `countdown_seconds := 3`, `food_def: FoodDef`, `obstacle_def: ObstacleDef`; methods `goal_for(stage: int) -> int`, `interval_for(stage: int) -> float`, `obstacles_added_at(stage: int) -> int` (0 for stage 1, else `obstacles_per_stage`), `start_cell() -> Vector2i` (= `board_size / 2`).
- Produces: `class_name RunState extends RefCounted` — `stage: int`, `score: int`, `food_eaten: int` (this stage).
- Produces: `class_name World extends RefCounted` — `config: RunConfig`, `run: RunState`, `board: BoardState`, `snake: SnakeState`, `hooks: HookBus`, `rng: RandomNumberGenerator`, `regular_food: BoardItem`
  - `_init(p_config: RunConfig, seed: int)`
  - `start_run() -> void` — stage 0, score 0, `board.clear()`, `snake.reset(start_cell, start_length, RIGHT)`, `regular_food = null`, runs `ON_RUN_START`
  - `start_stage() -> void` — stage += 1, `food_eaten = 0`; board and snake are **not** reset; place `obstacles_added_at(stage)` obstacles on random cells that are free, not within Chebyshev distance 1 of any body cell and not in the 3 cells ahead of the head (skip if none); `spawn_regular_food()` only if `regular_food` is null or no longer on the board; run `ON_STAGE_START` with a `StageContext`
  - `spawn_regular_food() -> BoardItem` — `SpawnContext(cell = random_free_cell, def = config.food_def)` → `CHOOSE_FOOD_SPAWN`; add item if `cell != NO_CELL`; sets and returns `regular_food` (null if none)
  - `tick_interval() -> float` — `IntervalContext(interval = config.interval_for(stage))` → `MODIFY_TICK_INTERVAL`
  - `context(ctx: HookContext) -> HookContext` — sets `ctx.world = self`, returns it
- Produces contexts (all `extends HookContext`): `TickContext`; `DirectionContext{direction: Vector2i}`; `MoveContext{from: Vector2i, to: Vector2i}`; `CollisionContext{enum Kind {NONE, WALL, SELF, OBSTACLE}; kind: Kind; cell: Vector2i; fatal: bool = true}`; `ContactContext{item: BoardItem; score: int; growth: int; is_food: bool; consume: bool = true}`; `EatContext{food: FoodDef; item: BoardItem; score: int; growth: int}`; `SpawnContext{cell: Vector2i; def: ItemDef}`; `DeathContext{cause: CollisionContext.Kind; cancelled: bool}`; `IntervalContext{interval: float}`; `StageContext{stage: int}`.
- Produces test helper: `class_name TestWorlds` — `static func make(seed: int = 1) -> World` (config with in-memory `FoodDef`/`ObstacleDef`), `static func place_food(world: World, cell: Vector2i) -> BoardItem` (clears other food, sets `regular_food`).
- `FoodDef.on_contact` sets `ctx.score = score`, `ctx.growth = growth`, `ctx.is_food = true`.

- [ ] **Step 1: Write failing tests** — `test_config_curves` (`goal_for(1) == 5`, `goal_for(3) == 9`, `interval_for(1) ≈ 0.15`, `interval_for(30) == 0.06`, `obstacles_added_at(1) == 0`, `obstacles_added_at(2) == 1`); `test_first_stage_places_snake_and_food` (stage 1, body `[(15,8),(14,8),(13,8)]`, exactly 1 item and it is `regular_food`); `test_next_stage_keeps_snake_and_board` (advance the snake 2 cells, `start_stage()` → same body, same `regular_food`, one more item which is an obstacle, `food_eaten == 0`); `test_new_obstacles_avoid_snake_and_path` (seed loop 1..20, start stages 1..6: no obstacle within Chebyshev distance 1 of the body or on the 3 cells ahead of the head at the time it was placed); `test_obstacle_skipped_when_no_safe_cell` (3×3 board, snake in the center → `start_stage()` to stage 2 adds no obstacle, no error); `test_same_seed_same_layout` (two worlds seed 7 through stage 4 → equal item cells); `test_tick_interval_hook_can_change_it` (register a handler doubling `interval` → `tick_interval() ≈ 0.30` at stage 1).
- [ ] **Step 2: Run** `--filter=world` → FAIL.
- [ ] **Step 3: Implement** classes and `.tres` files.
- [ ] **Step 4: Run** all tests → PASS.
- [ ] **Step 5: Commit** `feat(core): add World, RunConfig and hook contexts`

---

### Task 6: Tick rules

**Files:**
- Create: `scripts/core/rules.gd`, `scripts/core/tick_result.gd`
- Test: `tests/test_rules.gd`

**Interfaces:**
- Consumes: Tasks 2–5.
- Produces: `class_name TickResult extends RefCounted` — `moved: bool`, `died: bool`, `death_cancelled: bool`, `death_cause: CollisionContext.Kind`, `eaten: Array[BoardItem]`, `stage_cleared: bool`, `score_delta: int`.
- Produces: `class_name Rules` — `static func step(world: World) -> TickResult`.

Order inside `step` (from spec §6.2; this order is the contract):
1. `ON_TICK_BEGIN` (`TickContext`).
2. `snake.pop_turn()`; `DirectionContext` → `MODIFY_DIRECTION`; write back `snake.direction`.
3. `MoveContext(from = head, to = head + direction)` → `RESOLVE_MOVE`.
4. Classify `to`: outside → `WALL`; item with `def.blocks` → `OBSTACLE`; `snake.occupies(to, ignore_tail = pending_growth == 0)` → `SELF`. If not `NONE`: `CollisionContext` → `RESOLVE_COLLISION`. If `fatal`: `DeathContext` → `ON_DEATH`; cancelled → `death_cancelled = true`, go to 8; else `died = true`, return. If not fatal: do not move, go to 8.
5. `snake.advance(to)`, `moved = true`.
6. If a non-blocking item is at `to`: `ContactContext` → `item.def.on_contact(ctx)` → `ON_ITEM_CONTACT`. If `is_food`: `EatContext` → `ON_FOOD_EATEN`; add `score` to `run.score` and `score_delta`, `growth` to `pending_growth`; `food_eaten += 1` if `counts_for_goal`. If `consume`: remove item, append to `eaten`. If it was `regular_food`: `world.spawn_regular_food()`.
7. If `food_eaten >= goal_for(stage)`: `stage_cleared = true`, add `stage_clear_bonus * stage` to score and `score_delta`, run `ON_STAGE_CLEAR`.
8. Decrement `ttl_ticks` of items with `ttl_ticks > 0`; remove those reaching 0. `ON_TICK_END`.

- [ ] **Step 1: Write failing tests** (use `TestWorlds.make()`, `start_run()`, `start_stage()`, then `TestWorlds.place_food` to control the board):
  - `test_moves_forward` — head `(15,8)` → `(16,8)`, length 3.
  - `test_eating_scores_grows_and_respawns` — food at `(16,8)`: `score == 1`, `pending_growth == 1`, `food_eaten == 1`, a new `regular_food` exists at another cell.
  - `test_wall_is_fatal` — snake reset at `(29,8)` facing right → `died`, `death_cause == WALL`.
  - `test_moving_into_tail_cell_is_legal_when_not_growing` — body arranged in a 2×2 loop (head `(5,5)`, then `(5,6)`, `(6,6)`, `(6,5)`), direction RIGHT → not `died`.
  - `test_moving_into_tail_cell_is_fatal_when_growing` — same with `pending_growth = 1` → `died`, cause `SELF`.
  - `test_cancelled_death_does_not_move` — `ON_DEATH` handler sets `cancelled` → `death_cancelled`, body unchanged.
  - `test_resolve_move_can_redirect` — handler sets `to = (0,8)` → head `(0,8)`.
  - `test_stage_clears_on_goal` — `food_eaten = 4`, eat one → `stage_cleared`, score `1 + 10`.
  - `test_full_board_skips_respawn` — 3×1 board config, snake length 2 at `(1,0)` facing right with `pending_growth = 1` and food at `(2,0)` → after the tick the snake fills all 3 cells, the eat succeeded, `regular_food == null`, no error.
- [ ] **Step 2: Run** `--filter=rules` → FAIL.
- [ ] **Step 3: Implement `Rules.step`** following the order above; keep each numbered stage a private static helper.
- [ ] **Step 4: Run** all tests → PASS.
- [ ] **Step 5: Commit** `feat(core): add tick rules pipeline`

---

### Task 7: Input actions, tick clock, run controller

**Files:**
- Modify: `project.godot` (`[input]` section)
- Create: `scripts/game/tick_clock.gd`, `scripts/game/run_controller.gd`
- Test: `tests/test_run_controller.gd`

**Interfaces:**
- Input actions: `move_up` (Up, W), `move_down` (Down, S), `move_left` (Left, A), `move_right` (Right, D), `pause` (Escape, P), `confirm` (Enter, Space), `pick_1`/`pick_2`/`pick_3` (1/2/3). Use physical keycodes. Add via the editor or a one-off headless script using `ProjectSettings.set_setting` + `ProjectSettings.save()`; do not commit that script.
- Produces: `class_name TickClock extends Node` — `signal ticked`, `var interval: float`, `var running: bool`, `func advance(delta: float) -> void` (accumulates; emits `ticked` once per elapsed interval, max 1 per call), `func hitstop(seconds: float) -> void` (ignores time for that long), `_process` calls `advance` when `running`.
- Produces: `class_name RunController extends Node`
  - `signal stage_started(stage: int)`, `signal ticked(result: TickResult)`, `signal score_changed(score: int)`, `signal stage_cleared(stage: int)`, `signal died(result: TickResult)`
  - `@export var config: RunConfig`, `@export var clock: TickClock`, `var world: World`
  - `start_run(seed: int) -> void` (new `World`, `start_run`, then `start_stage`), `start_stage() -> void` (`world.start_stage()`, `clock.interval = world.tick_interval()`, emit), `refresh_interval() -> void`, `step() -> TickResult` (runs `Rules.step`, emits signals; on death or clear stops the clock), `set_running(on: bool) -> void`.

- [ ] **Step 1: Write failing tests** — `test_clock_emits_once_per_interval` (interval 0.1, `advance(0.05)` ×3 → 1 tick), `test_hitstop_delays_ticks`, `test_step_emits_died_and_stops_clock` (controller + clock as nodes under `tree.root`; snake facing a wall), `test_stage_clear_emits_and_stops_clock`. Free nodes at the end of each test.
- [ ] **Step 2: Run** `--filter=run_controller` → FAIL.
- [ ] **Step 3: Implement** both nodes and the input map.
- [ ] **Step 4: Run** import + all tests → PASS.
- [ ] **Step 5: Commit** `feat(game): add tick clock, run controller and input map`

---

### Task 8: Playable board (views + game scene)

Run `ui-consistency:finding-patterns` first (see Global Constraints).

**Files:**
- Create: `scripts/game/board_layout.gd`, `scripts/game/palette.gd`, `resources/palette.tres`, `scripts/game/board_view.gd`, `scripts/game/item_layer.gd`, `scripts/game/snake_view.gd`, `scripts/game/game.gd`, `scenes/game/game.tscn`, `scenes/items/food_view.tscn`, `scenes/items/obstacle_view.tscn`
- Modify: `scenes/main.tscn` (instance `game.tscn`, remove Player/Hint), `resources/items/food.tres` / `obstacle.tres` (set `view_scene`)
- Delete: `scenes/player.tscn`, `scripts/player.gd`, `scripts/player.gd.uid`

**Interfaces:**
- Produces: `class_name BoardLayout` — `const CELL_SIZE := 36.0`, `const ORIGIN := Vector2(36, 72)`, `static func cell_center(cell: Vector2i) -> Vector2`, `static func cell_rect(cell: Vector2i) -> Rect2`.
- Produces: `class_name Palette extends Resource` — exported colors `background`, `grid`, `snake_head`, `snake_body`, `food`, `obstacle`, `text`, `accent`; one shared `resources/palette.tres`.
- Produces: `BoardView.setup(board: BoardState, palette: Palette) -> void`, `ItemLayer.setup(board: BoardState) -> void` (instantiates `def.view_scene` at `cell_center` on `item_added`, frees on `item_removed`; keeps `Dictionary[BoardItem, Node2D]`), `SnakeView.setup(snake: SnakeState, palette: Palette) -> void` + `refresh() -> void`.
- `game.tscn` tree (later tasks add to it): `Game(Node)` → `RunController`, `TickClock`, `GameView(Node2D)` → `BoardView`, `ItemLayer`, `BoardOverlay(Node2D)`, `SnakeView`, `SnakeFx(Node2D)`; `ScreenFx(CanvasLayer, layer 5)`; `Ui(CanvasLayer, layer 10)`.
- `Game` in this task: start a run on `_ready` with `randi()` seed; move actions → `world.snake.queue_turn`; on `stage_cleared` start next stage immediately; on `died` restart run. (Task 11 replaces this with the full state machine.)

- [ ] **Step 1: Implement** layout, palette, views, game scene, item view scenes; swap `main.tscn`; delete player files.
- [ ] **Step 2: Run** import + tests → PASS; `Godot --headless --path . --quit-after 120` → no errors.
- [ ] **Step 3: Play** it (`Godot --path .`): snake moves on the grid, eats, grows, dies at walls, stages advance and speed up.
- [ ] **Step 4: Commit** `feat(game): playable snake board`

---

### Task 9: Effect framework

**Files:**
- Create: `scripts/core/defs/modifier_def.gd`, `scripts/core/defs/event_def.gd`, `scripts/core/defs/modifier_pool.gd`, `scripts/core/defs/event_pool.gd`, `scripts/effects/effect.gd`, `scripts/effects/modifier.gd`, `scripts/effects/game_event.gd`, `scripts/game/view_layers.gd`, `scripts/game/game_services.gd`, `scripts/game/effect_host.gd`, `tests/fixtures/counting_modifier.gd`
- Modify: `scenes/game/game.tscn` (add `EffectHost`), `scripts/game/game.gd` (build `GameServices`, connect its signals to `RunController.refresh_interval` / `clock.hitstop`, clear effects on run end)
- Test: `tests/test_effects.gd`

**Interfaces:**
- Produces: `class_name ModifierDef extends Resource` — `enum Rarity {COMMON, RARE, EPIC}`; exports `id: StringName`, `display_name: String`, `description: String`, `icon: Texture2D`, `rarity: Rarity`, `max_stacks: int = 1`, `incompatible_with: Array[StringName]`, `scene: PackedScene`.
- Produces: `class_name EventDef extends Resource` — exports `id`, `display_name`, `icon`, `duration_s: float`, `min_stage: int`, `weight: int = 1`, `scene`.
- Produces: `class_name ModifierPool extends Resource` (`@export var modifiers: Array[ModifierDef]`), `class_name EventPool extends Resource` (`@export var events: Array[EventDef]`).
- Produces: `class_name ViewLayers extends RefCounted` — `board_overlay: Node2D`, `snake_fx: Node2D`, `screen_fx: CanvasLayer`.
- Produces: `class_name GameServices extends RefCounted` — `signal interval_refresh_requested`, `signal hitstop_requested(seconds: float)`; `world: World`, `view: ViewLayers`; `spawn_item(def: ItemDef, cell: Vector2i, source: Object) -> BoardItem` (null if `add_item` fails), `remove_items_from(source: Object) -> void`.
- Produces: `class_name Effect extends Node` — `var services: GameServices`, `var stacks: int = 1`; `setup(p_services: GameServices) -> void` (stores, calls `_on_setup()`), `teardown() -> void` (`hooks.unregister_owner(self)`, `_on_teardown()`, frees tracked visuals, `queue_free()`); helpers `hook(name: StringName, handler: Callable, priority: int = 0) -> void`, `add_visual(node: Node, layer: Node) -> void`; virtuals `_on_setup()`, `_on_teardown()`, `on_stacks_changed()`.
- Produces: `class_name Modifier extends Effect` — `var def: ModifierDef`. `class_name GameEvent extends Effect` — `var def: EventDef`, `var remaining: float`.
- Produces: `class_name EffectHost extends Node` — `signal modifier_added(def: ModifierDef, stacks: int)`, `signal event_started(event: GameEvent)`, `signal event_ended(def: EventDef)`; `var paused: bool = true`; `setup(services: GameServices) -> void`, `add_modifier(def: ModifierDef) -> Modifier` (instantiates `def.scene`, or increments stacks + `on_stacks_changed()`), `start_event(def: EventDef) -> GameEvent` (no-op returning null if one is active; sets `remaining = def.duration_s`), `advance(delta: float) -> void` (returns early when `paused`; counts down the active event, ends it at 0; `_process` calls it), `end_event() -> void`, `clear() -> void`, `stacks_of(id: StringName) -> int`, `owned() -> Dictionary[StringName, int]`, `active_event() -> GameEvent`, `modifiers() -> Array[Modifier]`.

- [ ] **Step 1: Write fixture + failing tests.** `counting_modifier.gd` (`extends Modifier`) registers `ON_FOOD_EATEN` adding `stacks` to `ctx.score` and adds a `Node2D` visual to `board_overlay`. Tests build a world via `TestWorlds`, a `ViewLayers` with fresh nodes, and an `EffectHost` under `tree.root`; the fixture def uses a `PackedScene` packed at test time from a `Node` with the fixture script.
  - `test_modifier_hooks_apply` — eat → score `1 + 1`.
  - `test_taking_again_stacks_single_instance` — add twice → one child, `stacks_of == 2`, eat → `+2`.
  - `test_teardown_removes_hooks_and_visuals` — `clear()` → `has_handlers(ON_FOOD_EATEN)` false, `board_overlay` has no children after a frame (`await tree.process_frame`).
  - `test_event_expires_after_duration` — `paused = false`, `duration_s = 1.0`, `advance(0.6)` twice → `event_ended` emitted, `active_event() == null`.
  - `test_paused_host_freezes_event` — `paused = true`, `advance(5.0)` → `active_event().remaining == 1.0`.
  - `test_end_event_tears_down` — `end_event()` → `event_ended` emitted, event's hooks gone.
  - `test_spawned_items_removed_with_source` — `spawn_item` ×2 with source, `remove_items_from` → board items back to 1.
- [ ] **Step 2: Run** `--filter=effects` → FAIL.
- [ ] **Step 3: Implement** the classes and wire `Game`.
- [ ] **Step 4: Run** import + all tests → PASS.
- [ ] **Step 5: Commit** `feat(effects): add effect framework and host`

---

### Task 10: Draft service

**Files:**
- Create: `scripts/game/draft_service.gd`, `scripts/core/contexts/draft_context.gd`
- Test: `tests/test_draft_service.gd`

**Interfaces:**
- Produces: `class_name DraftContext extends HookContext` — `var choices: Array[ModifierDef]`.
- Produces: `class_name DraftService` — `const RARITY_WEIGHTS: Dictionary[int, int] = {COMMON: 60, RARE: 30, EPIC: 10}`; `static func draw(pool: ModifierPool, owned: Dictionary[StringName, int], count: int, world: World) -> Array[ModifierDef]` — eligible = not at `max_stacks`, not incompatible in either direction with any owned id; weighted draw without replacement using `world.rng`; then `MODIFY_DRAFT`; return `ctx.choices`.

- [ ] **Step 1: Write failing tests** — `test_excludes_maxed`, `test_excludes_incompatible_both_ways`, `test_returns_fewer_when_pool_small` (2 eligible, count 3 → 2), `test_no_duplicates` (100 draws), `test_deterministic_for_seed`, `test_rarity_weights_roughly_hold` (3 defs, one per rarity, 3000 single draws → common in 0.55–0.65 share).
- [ ] **Step 2: Run** `--filter=draft` → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(game): add weighted modifier draft`

---

### Task 11: Screens and game state machine

Use the checklist from Task 8's `ui-consistency:finding-patterns`; Title, Draft and Game Over should share one panel/button style built from `Palette`.

**Files:**
- Create: `scripts/ui/hud.gd` + `scenes/ui/hud.tscn`, `scripts/ui/draft_screen.gd` + `scenes/ui/draft_screen.tscn`, `scripts/ui/draft_card.gd` + `scenes/ui/draft_card.tscn`, `scripts/ui/title_screen.gd` + `scenes/ui/title_screen.tscn`, `scripts/ui/game_over_screen.gd` + `scenes/ui/game_over_screen.tscn`, `scripts/ui/pause_overlay.gd` + `scenes/ui/pause_overlay.tscn`, `resources/ui_theme.tres`, `resources/modifier_pool.tres` (empty for now)
- Modify: `scripts/game/game.gd`, `scenes/game/game.tscn` (screens under `Ui`)

**Interfaces:**
- `Game.State` enum: `TITLE, PLAYING, PAUSED, DRAFT, GAME_OVER`; `func _enter_state(state: State) -> void` is the only place that shows/hides screens, starts/stops the clock, and sets `EffectHost.paused` / `EventDirector.paused` (`false` only in PLAYING).
- Flow: TITLE (`confirm`) → `start_run` + clear effects → PLAYING. `pause` toggles PLAYING⇄PAUSED. `stage_cleared` → end the active event → DRAFT with `DraftService.draw(pool, host.owned(), 3, world)`; if empty, go straight to the next stage. Pick (click or `pick_1..3`) → `host.add_modifier` → `start_stage` → PLAYING. `died` → GAME_OVER (score, stage, modifiers taken) → `confirm` → TITLE.
- `Hud.setup(controller: RunController, host: EffectHost) -> void` — shows score, `Stage N`, `eaten / goal`, modifier icons with ×stacks, active event name + whole-second countdown.
- `DraftScreen` — `signal picked(def: ModifierDef)`, `show_choices(choices: Array[ModifierDef]) -> void`. `DraftCard` shows icon, name, rarity, description, key hint `1/2/3`.
- `GameOverScreen.show_summary(score: int, stage: int, taken: Dictionary[StringName, int]) -> void`.

- [ ] **Step 1: Implement** screens and the state machine.
- [ ] **Step 2: Run** import + tests + `--quit-after 120` → no errors.
- [ ] **Step 3: Play:** title → run → pause/resume → clear stage → (empty pool skips draft) → die → game over → title. Re-check after Task 15: an event active at stage clear ends immediately and its items vanish.
- [ ] **Step 4: Commit** `feat(ui): add HUD, draft, title, pause and game over screens`

---

### Task 12: Event director

**Files:**
- Create: `scripts/game/event_director.gd`, `resources/event_pool.tres` (empty for now)
- Modify: `scenes/game/game.tscn`, `scripts/game/game.gd` (advance director + host only in PLAYING; reset on stage start)
- Test: `tests/test_event_director.gd`

**Interfaces:**
- Produces: `class_name EventDirector extends Node` — `const MIN_DELAY := 15.0`, `const MAX_DELAY := 25.0`; `var paused: bool = true`; `setup(pool: EventPool, host: EffectHost, world: World) -> void`, `reset_timer() -> void` (next delay `world.rng.randf_range(MIN_DELAY, MAX_DELAY)`), `advance(delta: float) -> void` (returns early when `paused`; when the delay elapses and no event is active, start a weighted pick among defs with `min_stage <= stage`; nothing eligible → just reset the timer; `_process` calls it).

- [ ] **Step 1: Write failing tests** — `test_no_event_before_delay`, `test_starts_eligible_event_after_delay` (stage 2, def `min_stage 2`), `test_skips_ineligible_stage` (stage 1 → none), `test_does_not_overlap` (active event → no new start), `test_paused_director_does_not_fire` (`paused = true`, `advance(100)` → no event).
- [ ] **Step 2: Run** `--filter=event_director` → FAIL.
- [ ] **Step 3: Implement** and wire into `Game`.
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(game): add event director`

---

### Task 13: Modifiers — Wraparound, Glutton, Slow Time

**Files (per modifier):** `scripts/modifiers/<id>.gd`, `scenes/modifiers/<id>.tscn`, `resources/modifiers/<id>.tres`; add each to `resources/modifier_pool.tres`. Icons: simple `Texture2D` (e.g. `PlaceholderTexture2D` or a small SVG in `assets/icons/`).
- Test: `tests/test_modifiers_basic.gd`

| id | rarity / stacks | behavior | visual |
|---|---|---|---|
| `wraparound` | rare / 1 | `RESOLVE_MOVE`: `to = Vector2i(posmod(to.x, w), posmod(to.y, h))` | glowing `Line2D` around the board on `board_overlay` |
| `glutton` | common / 3 | `ON_FOOD_EATEN`: `score += stacks`, `growth += stacks` | none |
| `slow_time` | common / 2 | `MODIFY_TICK_INTERVAL`: `interval *= pow(1.15, stacks)`; `on_stacks_changed` and `_on_setup` emit `interval_refresh_requested` | full-screen `ColorRect` `Color(0.3, 0.5, 1.0, 0.06)` on `screen_fx` |

- [ ] **Step 1: Write failing tests** — `test_wraparound_wraps_right_edge` (head `(29,8)` → `(0,8)`, alive), `test_glutton_two_stacks` (eat → score 3, growth 3), `test_slow_time_interval_and_refresh` (2 stacks → `tick_interval() ≈ 0.15·1.3225`; refresh signal emitted on stack change).
- [ ] **Step 2: Run** `--filter=modifiers_basic` → FAIL.
- [ ] **Step 3: Implement** scripts, scenes, defs, pool entries.
- [ ] **Step 4: Run** tests → PASS. Play: draft offers these cards; effects visible.
- [ ] **Step 5: Commit** `feat(content): add Wraparound, Glutton and Slow Time`

---

### Task 14: Modifiers — Second Wind, Golden Apple

**Files:** as Task 13, plus `resources/items/golden_food.tres` (FoodDef id `&"golden_food"`, score 5, growth 1) and `scenes/items/golden_food_view.tscn` (with `CPUParticles2D` sparkle — CPU particles for GL Compatibility).
- Test: `tests/test_modifiers_advanced.gd`

| id | rarity / stacks | behavior | visual |
|---|---|---|---|
| `second_wind` | epic / 1 | `ON_DEATH`: if unused this stage → `cancelled = true`, mark used, emit `hitstop_requested(0.4)`; `ON_STAGE_START` resets | white flash tween on a square at the head in `snake_fx` |
| `golden_apple` | rare / 1 | `CHOOSE_FOOD_SPAWN`: `if world.rng.randf() < 0.15: ctx.def = golden_food` | via `golden_food_view.tscn` |

- [ ] **Step 1: Write failing tests** — `test_second_wind_saves_once_per_stage` (two wall hits same stage → first cancelled, second dies; new stage → saves again), `test_second_wind_requests_hitstop`, `test_golden_apple_rate` (1000 spawns → golden share 0.10–0.20), `test_golden_food_scores_five`.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** → PASS. Play to see flash and sparkle.
- [ ] **Step 5: Commit** `feat(content): add Second Wind and Golden Apple`

---

### Task 15: Events — Food Rain, Blackout

**Files:** `scripts/events/<id>.gd`, `scenes/events/<id>.tscn`, `resources/events/<id>.tres`, add to `resources/event_pool.tres`; `shaders/blackout.gdshader`.
- Test: `tests/test_events.gd`

| id | duration / min stage | behavior | visual |
|---|---|---|---|
| `food_rain` | 8 s / 2 | on setup `spawn_item(config.food_def, random_free_cell, self)` ×5 (stop early when no cell); teardown `remove_items_from(self)` | items use food view |
| `blackout` | 8 s / 3 | none (visual only) | full-screen `ColorRect` on `screen_fx` with `blackout.gdshader`: uniforms `light_uv: vec2`, `radius: float` (0.18), `softness: float` (0.08); `_process` sets `light_uv = BoardLayout.cell_center(head) / get_viewport_rect().size`; shader darkens by distance from `light_uv` in `SCREEN_UV` space (aspect-corrected) |

- [ ] **Step 1: Write failing tests** — `test_food_rain_spawns_five`, `test_food_rain_cleans_up` (end event → only regular food remains), `test_rain_food_counts_for_goal_without_respawn` (eat a rain item → `food_eaten` +1, `regular_food` unchanged), `test_blackout_tears_down_overlay` (screen_fx empty after end + frame).
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** → PASS. Play to stage 3+ and watch both events.
- [ ] **Step 5: Commit** `feat(content): add Food Rain and Blackout events`

---

### Task 16: Final verification

- [ ] **Step 1:** `grep -rn "wraparound\|glutton\|second_wind\|slow_time\|golden\|food_rain\|blackout" scripts/core scripts/game scripts/ui` → no hits (core stays content-agnostic).
- [ ] **Step 2:** Import, full test run, `--quit-after 120` → all clean, no warnings.
- [ ] **Step 3:** Play a full run to stage 4+: every modifier draftable and working, both events appear, pause freezes everything, game over summary correct.
- [ ] **Step 4:** Commit any fixes; branch ready for PR.
