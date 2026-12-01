# Snake Roguelite — Design

Date: 2026-12-01 · Status: approved 2026-12-01 · Branch: `snake-game`

Rules, stage numbers and content are owned by `docs/game-design.md`. This document covers how the game is built; if a rule or number here differs from the game design doc, the game design doc wins.

## 1. Intent

A grid-based snake game where, during a run, the player picks **modifiers** that change the rules, and the game throws **events** at them. Modifiers and events can bring their own code *and* their own visuals (shaders, particles, extra nodes). The core game must never need editing to add a new one.

The user decided: modifiers are chosen by the player in-run and may contain complex graphics and code; the board and snake carry over between stages; v1 supports keyboard and one-finger swipe; the snake glides smoothly between cells; a 3-2-1 countdown follows each pick and a 3 s warning precedes each event. Everything else below is **the agent's call** (user asked for reasonable defaults) and is open to correction.

## 2. Goals, non-goals, anti-goals

**Goals (v1)**
- Playable classic snake: grid, fixed tick, grow on eat, die on wall/self, smooth gliding movement.
- Keyboard and one-finger swipe/tap input, landscape layout.
- Run structure with stages and a "pick 1 of 3" modifier draft between stages.
- A hook system that lets an effect read *and change* every step of a tick.
- 5 modifiers + 2 events shipped as proof the system works, each a self-contained scene.
- Core rules unit-tested headless.

**Non-goals (v1)**: meta-progression / unlocks, save files, audio, multiplayer, player-authored mods loaded from disk, controller rebinding UI, portrait layout, mobile store builds.

**Anti-goals (failure even if it "works")**
- Core code that names a specific modifier (`if has_modifier(&"wrap")`).
- Effects that reach into each other or into the scene tree with `get_parent()`/absolute paths.
- Rule changes that depend on signal connection order.
- Non-deterministic runs (unseeded randomness) — breaks tests and future daily-seed runs.

## 3. Constraints

- Godot 4.7.2, GDScript, GL Compatibility, statically typed, follow `AGENTS.md`.
- Viewport 1152×648, stretch `canvas_items`/`expand`.
- No third-party addons (no GUT): tests use a tiny in-repo runner.
- There is no existing UI in the project to follow; UI screens (HUD, draft, title, game over) set the first patterns.

## 4. Run structure (agent's call)

```
Title ──start──▶ Countdown ──▶ Stage N (playing) ──goal reached──▶ Draft (pick 1 of 3) ──▶ Countdown ──▶ Stage N+1 …
                                    │
                     └──fatal collision (not cancelled)──▶ Game Over ──▶ Title
```

- **Board**: 30×16 cells, 36 px each (1080×576), centered horizontally, 72 px HUD strip on top.
- **Run start**: empty board, snake length 3 at board center facing right, one food.
- **Stage**: the board and snake carry over (length, position, direction, food, obstacles). Each stage after the first adds 1 obstacle on a free cell not within 1 cell of the snake and not in the 3 cells ahead of the head (skipped if no such cell). Goal: eat `5 + 2·(stage-1)` food (counter resets per stage). Tick interval `max(0.06, 0.15 · 0.92^(stage-1))` s. All numbers live in a `RunConfig` resource.
- **Countdown**: 3 s (3, 2, 1) at run start, after a pick (or skipped draft), and on resume from pause. The snake does not move; turns can be queued; event timers are frozen.
- **Score** carries across stages; stage clear grants `+10·stage` bonus.
- **Draft**: after each stage, game pauses; 3 cards drawn from the modifier pool, weighted by rarity (common 60 / rare 30 / epic 10), no card the player can't take (max stacks reached or incompatible). Player picks one with mouse or keys 1–3. Modifiers last for the whole run.
- **Events**: from stage 2, after 15–25 s of unpaused play an `EventDirector` picks an event, shows a 3 s warning banner, then starts it. Events are temporary (own duration), shown in the HUD with a countdown. The next 15–25 s wait starts when the event ends. Stage clear cancels a pending warning.
- **Run seed**: one `RandomNumberGenerator` per run, seeded at start; every random choice (food spawn, draft, events) uses it.
- **Food**: exactly 1 regular food on the board at a time; a new one spawns on the tick it is eaten. Extra food (events) is in addition.
- **Stage clear** happens on the tick the goal is reached. Active events end immediately; leftover event items are removed.
- **Draft edge cases**: fewer than 3 eligible modifiers → show what's eligible; none → skip the draft.
- **Pause**: Esc/P or the HUD pause button shows a "Paused" overlay; tick clock and event timers stop. Same during the draft and countdown. Resuming plays the countdown.
- **Game over** screen: score, stage reached, modifiers taken; Enter returns to title. No high-score persistence (non-goal).
- **HUD**: score, stage, goal progress (`3 / 7`), modifier icons with stack counts, active event name + countdown, pause button.

## 5. Approaches considered

| | Approach | Trade-off |
|---|---|---|
| A | **Signals only** — core emits signals, effects connect and mutate shared state | Native Godot, but signals can't return values; ordering = connection order; cancellation is ad hoc. Breaks the "no order-dependent rules" anti-goal. |
| **B** | **Hook pipeline with mutable context objects** — core calls `hooks.run(&"resolve_collision", ctx)`; effects registered with a priority; each may edit or cancel `ctx` | Explicit order, cancellation, return values, easy to test. Slightly more code than signals. |
| C | **ECS** (entities + component arrays + systems) | Maximum flexibility, but fights Godot's node model and is heavy for GDScript. Overkill for a grid game. |

**Picked: B**, plus signals for *notifications*. Rule of thumb: **hooks for things that can be changed, signals for things that already happened** (HUD, VFX, SFX listen to signals).

## 6. Architecture

### 6.1 Layers

```
Presentation (Nodes)    GameView: BoardView, SnakeView, ItemViews, HUD, DraftScreen, FX layers
        ▲ signals                       ▲ reads state
Run / Flow (Nodes)      Game (state machine), RunController, TickClock, EventDirector, EffectHost
        ▼ calls
Simulation (RefCounted) RunState, BoardState, SnakeState, Rules, HookBus, *Context classes
```

- **Simulation is pure logic** (`RefCounted`, no nodes, no rendering). Fully unit-testable and deterministic.
- **Views render from state** and react to signals; they never change rules.
- **Effects** (modifiers/events) are Nodes: they register hooks into the simulation *and* may add child visuals to view layers.

### 6.2 Simulation

- `SnakeState`: `body: Array[Vector2i]` (head first), `direction`, `pending_growth`, input buffer (max 2 queued turns; reversing into yourself is ignored).
- `BoardState`: size, `items: Dictionary[Vector2i, BoardItem]`, helpers (`is_inside`, `is_free`, `random_free_cell(rng)`).
- `BoardItem` (`RefCounted`): `cell`, `def: ItemDef`, optional `ttl_ticks`, optional `source: Object` (effect that spawned it, so it can be cleaned up).
- `ItemDef` (`Resource`, strategy): `id`, `view_scene: PackedScene`, `blocks: bool`, virtual `on_contact(ctx: ContactContext) -> void`. `FoodDef extends ItemDef` with `score`, `growth`, `counts_for_goal`. `ObstacleDef extends ItemDef` with `blocks = true` (collision kind `OBSTACLE`). Food, golden food, obstacles, and future portals all use this one mechanism.
- **Classic tail rule**: moving into the cell the tail is leaving this tick is legal when the snake is not growing.
- **Cancelled death**: the snake does not advance that tick; play continues on the next tick, so the player gets one tick to turn away.
- `RunState`: stage, score, food eaten this stage, `rng`, `RunConfig`, active effect ids.
- `Rules.step(run, board, snake, hooks) -> TickResult`: one tick, in fixed order:

| # | Step | Hook (context) | What an effect can do |
|---|---|---|---|
| 1 | Tick begins | `on_tick_begin(TickContext)` | Side effects, timers |
| 2 | Direction | `modify_direction(DirectionContext)` | Invert controls, autopilot |
| 3 | Next head cell | `resolve_move(MoveContext)` | Wrap edges, teleport, skip |
| 4 | Collision | `resolve_collision(CollisionContext)` — `kind: WALL/SELF/OBSTACLE`, `fatal`, `cancelled` | Make non-fatal, pass through |
| 5 | Item contact | `ItemDef.on_contact` then `on_item_contact(ContactContext)` | Change score/growth, chain reactions |
| 6 | Food eaten | `on_food_eaten(EatContext)` — `score`, `growth` | Multipliers, extra growth |
| 7 | Food respawn | `choose_food_spawn(SpawnContext)` — `cell`, `def` | Golden food, spawn bias |
| 8 | Death | `on_death(DeathContext)` — `cancelled` | Extra life / second wind |
| 9 | Tick ends | `on_tick_end(TickContext)` | Cleanup, stage-goal tweaks |

Plus non-tick hooks: `on_run_start`, `on_stage_start`, `on_stage_clear`, `modify_tick_interval(IntervalContext)`, `modify_draft(DraftContext)`.

- `HookBus`: `register(hook: StringName, callable: Callable, priority: int, owner: Object)`, `unregister_owner(owner)`, `run(hook, ctx)`. Handlers run by ascending priority, ties by registration order. A context with `stopped = true` ends the chain.
- Hook names are constants on a `Hooks` class (`Hooks.RESOLVE_MOVE := &"resolve_move"`), never typed as raw strings.
- Every context extends `HookContext` (`RefCounted`) and carries `run`, `board`, `snake`, `rng`.
- `TickResult` returns what happened (moved, ate, died, stage_cleared, spawned items) so the flow layer emits signals without re-deriving it.

### 6.3 Flow

- `Game` (scene root): state machine `TITLE → COUNTDOWN → PLAYING → DRAFT → COUNTDOWN → PLAYING … → GAME_OVER`, plus `PAUSED` (resume goes through `COUNTDOWN`). Pausing = stop `TickClock`, `EffectHost` and `EventDirector`.
- `RunController`: owns simulation objects, calls `Rules.step` on each clock tick, emits signals (`ticked`, `food_eaten`, `stage_cleared`, `died`, `score_changed`).
- `TickClock`: accumulator-based; interval recomputed via `modify_tick_interval` at stage start and when effects ask (`request_interval_refresh()`); exposes `progress()` (0–1 through the current tick) for smooth rendering.
- `EffectHost`: adds/removes effect instances, calls `Effect.setup(services)` and `Effect.teardown()`, tracks stacks.
- `EventDirector`: after a run-seeded 15–25 s delay picks an event from an `EventPool`, emits a warning, and 3 s later hands it to `EffectHost`; the delay restarts when the event ends.
- `DraftService`: draws cards from `ModifierPool` using run RNG, weights, max stacks, incompatibilities, and `modify_draft`.

### 6.4 Effects (modifiers and events)

```
Effect (Node, base)                 # scripts/effects/effect.gd
  var services: GameServices        # injected, never fetched
  func setup(services) -> void      # register hooks, add visuals
  func teardown() -> void           # HookBus.unregister_owner(self) + free visuals
  var stacks: int
├── Modifier  (lasts the run)
└── GameEvent (has duration; EffectHost removes it on expiry)
```

- `GameServices` (`RefCounted`) is the effect's only door into the game: `hooks`, `run`, `board`, `snake`, `rng`, `signals` (RunController), `view` (layers: `board_overlay`, `snake_fx`, `screen_fx` CanvasLayer), `spawn_item(def, cell, source)`, `remove_items_from(source)`, `request_interval_refresh()`, `request_hitstop(seconds)`.
- **Stacking**: taking a modifier you already have increments `stacks` on the existing instance and calls its `on_stacks_changed()`; no second instance.
- **Timing**: events last real seconds (flow layer), not ticks; their timers stop while paused or drafting. On teardown an event calls `remove_items_from(self)`.
- `ModifierDef` (`Resource`): `id`, `display_name`, `description`, `icon`, `rarity`, `max_stacks`, `incompatible_with: Array[StringName]`, `scene: PackedScene`.
- `EventDef` (`Resource`): `id`, `display_name`, `icon`, `duration_s`, `min_stage`, `weight`, `scene`.
- `ModifierPool` / `EventPool` (`Resource`): explicit arrays of defs. Adding content = new scene + script + `.tres`, then add it to the pool. No directory scanning.

### 6.5 v1 content (proves each hook family)

| Content | Kind | Rarity | Hooks / visuals |
|---|---|---|---|
| Wraparound | Modifier | rare | `resolve_move` wraps the head to the opposite edge; glowing board edges |
| Glutton | Modifier | common, 3 stacks | `on_food_eaten` +1 score & +1 growth per stack |
| Second Wind | Modifier | epic | `on_death` cancels once per stage, `request_hitstop(0.4)`; head flash + shield icon in HUD |
| Slow Time | Modifier | common, 2 stacks | `modify_tick_interval` ×1.15 per stack; subtle blue screen tint |
| Golden Apple | Modifier | rare | `choose_food_spawn` 15% chance golden `FoodDef` (×5 score); sparkle particles |
| Food Rain | Event, 8 s | stage ≥ 2 | spawns 5 extra food that expire after the event |
| Blackout | Event, 8 s | stage ≥ 3 | `screen_fx` shader: darkness with a light radius around the head |

### 6.6 Input

New actions in `project.godot`: `move_up/down/left/right` (arrows + WASD), `pause` (Esc/P), `confirm` (Enter/Space), `pick_1..3` (1–3). Input feeds `SnakeState`'s buffer, not the direction directly.

Touch: a `SwipeInput` node turns one-finger drags into turns. A turn fires as soon as the finger has moved 30 px from its anchor (dominant axis wins), then the anchor moves to the current point, so one continuous drag can steer several turns. A touch that ends under 30 px is a tap (= `confirm` on title/game over). Cards and the HUD pause button are ordinary buttons (touch emulates mouse).

## 7. File layout

```
scenes/main.tscn                 → instances game/game.tscn (player.tscn/.gd removed)
scenes/game/      game.tscn, board_view.tscn, snake_view.tscn, hud.tscn
scenes/ui/        title_screen.tscn, draft_screen.tscn, draft_card.tscn, game_over_screen.tscn
scenes/items/     food_view.tscn, golden_food_view.tscn, obstacle_view.tscn
scenes/modifiers/ wraparound.tscn, glutton.tscn, second_wind.tscn, slow_time.tscn, golden_apple.tscn
scenes/events/    food_rain.tscn, blackout.tscn
scripts/core/     snake_state.gd, board_state.gd, board_item.gd, run_state.gd, rules.gd,
                  hook_bus.gd, tick_result.gd, contexts/*.gd
scripts/game/     game.gd, run_controller.gd, tick_clock.gd, effect_host.gd,
                  event_director.gd, draft_service.gd, game_services.gd, *_view.gd, hud.gd
scripts/effects/  effect.gd, modifier.gd, game_event.gd
scripts/modifiers/, scripts/events/, scripts/ui/   mirror scenes
resources/        run_config.tres, modifier_pool.tres, event_pool.tres,
                  modifiers/*.tres, events/*.tres, items/*.tres  (+ *_def.gd classes in scripts/core/defs/)
shaders/          blackout.gdshader
tests/            run_tests.gd (headless runner), test_*.gd
```

Tests run with `Godot --headless --path . --script res://tests/run_tests.gd`, exit code non-zero on failure. Each `tests/test_*.gd` extends a small `TestCase` base with `assert_eq`/`assert_true` helpers; the runner calls every `test_*` method.

## 8. Calls the agent made (check these)

1. Stage-based run, pick 1 of 3 after each stage, modifiers last the whole run.
2. Board and snake carry over between stages (user's call); one obstacle added per stage; score carries over.
3. Hook pipeline (approach B) instead of plain signals.
4. Food, obstacles and future board objects are all `BoardItem`s driven by `ItemDef` resources.
5. Events are temporary effects on real-time timers, from stage 2.
6. Explicit pool resources instead of scanning folders for content.
7. In-repo test runner instead of the GUT addon.
8. Seeded RNG per run.
9. Countdown also plays at run start and on resume from pause (user asked for it after a pick).
10. Swipe threshold 30 px with a moving anchor, so one finger can steer continuously.

## 9. Left to the builder

- Exact colors, fonts, card art, and particle settings (keep one palette resource).
- Snake rendering technique (`_draw` vs. per-segment nodes) as long as `SnakeView` only reads `SnakeState`.
- HUD layout inside the 72 px strip.
- Snake rendering details, provided segments glide between cells using `TickClock.progress()` and snap (no glide) when a segment jumps more than one cell, e.g. through Wraparound.
