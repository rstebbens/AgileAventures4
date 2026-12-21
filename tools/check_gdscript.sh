#!/usr/bin/env bash
# Run after asset import. Godot can log a compile error but return exit code 0.
set -euo pipefail
cd "$(dirname "$0")/.."
mapfile -d '' script_paths < <(git ls-files -z --cached --others --exclude-standard -- '*.gd')
compile_log="$(mktemp)"
trap 'rm -f "$compile_log"' EXIT
if ! godot --headless --path . --script res://tests/script_compilation.gd -- "${script_paths[@]}" >"$compile_log" 2>&1; then
    cat "$compile_log"
    exit 1
fi
cat "$compile_log"
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|Failed to load script' "$compile_log"; then
    exit 1
fi
grep -Fx "GDScript compilation: ${#script_paths[@]} scripts, 0 failures." "$compile_log"
