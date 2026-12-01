# GWG

Godot 4.7.2 project, GDScript only, GL Compatibility renderer, Jolt physics.

## Conventions
- Statically type every declaration (`var x: int`, `func f(a: float) -> void`). `untyped_declaration` is an error in project settings.
- Scenes in `scenes/`, scripts in `scripts/`. One script per scene root; `class_name` matches the file name in PascalCase.
- Use `StringName` literals (`&"ui_left"`) for input actions and signals.
- Prefer editing `.tscn` via the Godot MCP server or editor; if editing by hand, keep `format=3` and valid resource ids.

## Checks
- Godot binary: `/Applications/Godot.app/Contents/MacOS/Godot`
- Import + script check: `Godot --headless --path . --import`
- Run the main scene briefly: `Godot --headless --path . --quit-after 120`
