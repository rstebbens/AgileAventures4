# GDScript readability

## AA4-D001 — Class declarations before methods

A human should be able to understand a class's state without searching its methods.

- Declare class-level signals, constants, enums, inner classes and variables (including static, exported and on-ready variables) before the first method.
- Group related state by responsibility, with short descriptive section comments where useful.
- Keep function-local variables inside their functions, close to where they are used.
- Preserve initialisation order where member initialisers depend on each other. Move complete declarations, including annotations, doc comments and property accessors.
- Keep function bodies, names and values unchanged during declaration-order clean-up.

Example:

```gdscript
extends RefCounted

signal production_day_advanced

const BASE_DAILY_CAPACITY := 3.0

# Production state
var elapsed_days := 0
var bikes_produced := 0

func advance_production_day() -> void:
    var produced := int(BASE_DAILY_CAPACITY)
    bikes_produced += produced
    elapsed_days += 1
    production_day_advanced.emit()
```

Run from the repository root:

```sh
python3 -B tools/lint_gdscript.py
python3 -B -m unittest discover -s tools -p 'test_lint_gdscript.py'
```

The lint checks every tracked and non-ignored new GDScript file, including tests and nested classes. It reports file and line number and exits non-zero for violations. Both the regression workflow and the web deployment run it; there are no existing-file exceptions. It is a narrow readability check, not a GDScript parser or formatter. Godot's import/compiler and full chapter regression remain the gates for correctness.
