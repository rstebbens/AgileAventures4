#!/usr/bin/env bash
# Run after asset import. Godot can log a compile error but return exit code 0.
set -euo pipefail
cd "$(dirname "$0")/.."
work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT
compile_log="$work_dir/compile.log"

# Checkout is mounted into the Godot CI container under a different UID.
# Trust only the exact Actions checkout, and only for this Git command.
git_options=()
if [[ "${GITHUB_ACTIONS:-}" == "true" && -n "${GITHUB_WORKSPACE:-}" ]]; then
    if [[ "$(pwd -P)" == "$(cd "$GITHUB_WORKSPACE" && pwd -P)" ]]; then
        git_options=(-c "safe.directory=$(pwd -P)")
    fi
fi
# Process substitution can hide a failed git exit code from mapfile.
# Write the manifest first so set -e stops on enumeration failure.
git "${git_options[@]}" ls-files -z --cached --others --exclude-standard -- '*.gd' >"$work_dir/scripts"
mapfile -d '' script_paths < "$work_dir/scripts"
if [[ "${#script_paths[@]}" -eq 0 ]]; then
    echo "No GDScript paths found in the checkout." >&2
    exit 1
fi
if ! godot --headless --path . --script res://tests/script_compilation.gd -- "${script_paths[@]}" >"$compile_log" 2>&1; then
    cat "$compile_log"
    exit 1
fi
cat "$compile_log"
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|Failed to load script' "$compile_log"; then
    exit 1
fi
grep -Fx "GDScript compilation: ${#script_paths[@]} scripts, 0 failures." "$compile_log"
