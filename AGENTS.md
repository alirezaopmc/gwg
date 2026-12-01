# AGENTS.md

Coding conventions for any AI agent (or human) working in this repo. Rules are in priority order: when two conflict, the higher one wins.

Project facts: Godot 4.7.2, GDScript only, GL Compatibility renderer, Jolt physics.

## 1. Correctness first
- Code must import and run without errors or new warnings (see **Checks**).
- Read existing code before changing it; match its patterns unless they violate these rules.
- Change only what the task needs. No drive-by refactors, no speculative features (YAGNI).

## 2. Architecture
- **Composition over inheritance.** Build behavior from small child nodes/components, not deep class trees (max ~2 levels of `extends` of your own classes).
- **Separate data, logic, and presentation.** Tunable data lives in `Resource`s (`.tres`), logic in scripts, visuals/audio in scenes.
- **Dependencies point down.** Parents call children directly; children talk up via signals ("call down, signal up"). Never reach up with `get_parent()` or absolute paths.
- **Loose coupling.** Systems communicate through signals or typed interfaces, not by knowing each other's internals.
- **Autoloads are for truly global services only** (events bus, save system, settings). Keep them small and stateless where possible.

## 3. SOLID, applied to Godot
- **S — Single responsibility:** one script = one reason to change. If a script handles input, movement, *and* health, split it.
- **O — Open/closed:** extend through new components, `Resource` subclasses, or exported strategies, not by editing `match`/`if` chains.
- **L — Liskov:** a subclass must work anywhere its base does. Overrides keep the same contract and call `super()` where required.
- **I — Interface segregation:** expose small, focused public APIs. Prefix internals with `_`.
- **D — Dependency inversion:** inject dependencies via `@export` or setup methods; don't hard-code node paths or global lookups.

## 4. Design patterns (use when they fit, not by default)
- **Component:** reusable child nodes (`HealthComponent`, `HitboxComponent`).
- **Observer:** signals for events; a global `Events` autoload only for cross-scene events.
- **State machine:** for any entity with 3+ behavioral states.
- **Strategy / data-driven:** swap behavior via `Resource`s instead of branching.
- **Object pool:** for frequently spawned nodes (bullets, particles).
- **Factory:** central place to instantiate complex scenes.

## 5. Clean code
- **Static typing everywhere:** `var x: int`, `func f(a: float) -> void`. Untyped declarations are a project error.
- **Naming:** `PascalCase` classes/nodes/files' `class_name`, `snake_case` files/vars/funcs, `CONSTANT_CASE` constants, `_private` members, signals in past tense (`died`, `health_changed`).
- **`StringName` literals** for input actions, signals, groups: `&"ui_left"`.
- **Small functions:** one job, ≤ ~30 lines, ≤ 3 levels of nesting. Use early returns.
- **No magic numbers/strings:** use `const`, `@export`, or `enum`.
- **Comments explain *why*, not *what*.** Doc public classes/APIs with `##`.
- **Script member order:** `class_name` → `extends` → `##` doc → signals → enums → constants → `@export` → public vars → private vars → `@onready` → built-in virtuals (`_ready`, `_process`, …) → public methods → private methods.
- No dead code, commented-out code, or debug `print` left behind.

## 6. Reusable code
- `scripts/components/` — reusable node components, one per file.
- `scripts/utils/` — pure static helpers (`class_name` + `static func`), no scene state.
- `scripts/autoload/` — global singletons (registered in Project Settings).
- `resources/` — custom `Resource` classes and `.tres` data.
- `scenes/` — `.tscn` files grouped by feature (`scenes/player/`, `scenes/ui/`); matching scripts mirror the path under `scripts/`.
- Before writing new code, search for an existing helper/component. If logic appears a second time, extract it (rule of two).

## 7. Maintainability and scalability
- One script per scene root; `class_name` matches the file name in PascalCase.
- Prefer scenes and `Resource`s over code for configuration so designers can tune without code changes.
- Keep per-frame work (`_process`, `_physics_process`) minimal: cache nodes in `@onready`, avoid allocations and `get_node` in hot paths.
- Disconnect signals / free nodes you create; use `queue_free()`, never `free()` on live nodes.
- Don't hand-edit `.tscn`/`.tres` unless necessary; if you do, keep `format=3` and valid resource ids. Prefer the Godot editor or Godot MCP server.
- Never edit `.godot/`, `*.import`, or `*.uid` files by hand.

## 8. Best practices
- Handle errors explicitly: `assert()` for programmer errors, `push_error()`/`push_warning()` for runtime problems. Don't fail silently.
- Validate `@export` inputs in `_ready()` (or with `_get_configuration_warnings()` for `@tool` scripts).
- Use `is_instance_valid()` before touching nodes that may have been freed.
- Use `await` and signals for async flow; avoid polling in `_process`.
- Keep the scene tree flat and readable; name nodes by role (`Sprite`, `Hurtbox`), not type defaults (`Sprite2D2`).

## Checks (run before declaring done)
Godot binary: `/Applications/Godot.app/Contents/MacOS/Godot`

```bash
Godot --headless --path . --import          # import + script check, must be error-free
Godot --headless --path . --quit-after 120  # run main scene briefly, no runtime errors
```

## Definition of done
- Checks pass with no new errors or warnings.
- Code follows sections 1–8.
- Changes are focused; commit messages are short, imperative, and explain *why*.
