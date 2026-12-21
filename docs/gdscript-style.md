# GDScript readability

## AA4-D001 — Class declarations before methods

A human should be able to understand a class's state without searching its methods.

- Declare class-level signals, constants, enums, inner classes and variables (including static, exported and on-ready variables) before the first method.
- Group related state by responsibility, with short descriptive section comments where useful.
- Keep function-local variables in the narrowest appropriate scope. Declare shared locals once at the start of their owning block and explicitly initialise before reading; do not promote locals to class state merely for declaration order.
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

## AA4-D004/D005 — Names, scope and compiler warnings

Use names that describe the purpose and contents: `organisation_label`, `matched_actor`, `spoken_lines`, `objective_lines`. Never shadow a built-in (e.g. `sign`), inherited property/method, parent block variable or parameter. Initialise references explicitly to `null` when no match is valid. The linter rejects recurring generic variable names (`found`, local `lines`); existing public dialogue APIs are unchanged. Meaningfulness beyond those examples remains a human review responsibility.

Godot's native warning categories for global, base-class and local shadowing and unassigned reads/compound assignments are errors, not advisories. Do not use warning-suppression annotations to bypass the gate. Both workflows compile **every** tracked/new GDScript after asset import, and reject logged errors even when Godot exits successfully.

Run from the repository root:

```sh
python3 -B tools/lint_gdscript.py
python3 -B -m unittest discover -s tools -p 'test_lint_gdscript.py'
# After importing assets:
bash tools/check_gdscript.sh
```

The lint checks every tracked and non-ignored new GDScript file, including tests and nested classes. It reports file and line number and exits non-zero for violations. Both the regression workflow and the web deployment run it; there are no existing-file exceptions. The Python linter is a readability check, not a GDScript parser or formatter. Godot’s native compiler and full chapter regression remain the correctness gates.
