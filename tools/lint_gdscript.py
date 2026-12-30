#!/usr/bin/env python3
"""Enforce GDScript declaration order, naming and architectural rules."""

import argparse
import re
import subprocess
from pathlib import Path

# Mask strings/comments without changing line numbers or indentation. This also
# handles multiline dialogue strings containing words such as "var" or "func".
NON_CODE = re.compile(
    r'"""(?:\\[\s\S]|(?!""")[\s\S])*"""'
    r"|'''(?:\\[\s\S]|(?!''')[\s\S])*'''"
    r'|"(?:\\[\s\S]|[^"\\\n])*"'
    r"|'(?:\\[\s\S]|[^'\\\n])*'"
    r'|#[^\n]*'
)
ANNOTATION = re.compile(r"^@\w+(?:\s*\([^)]*\))?\s*")
METHOD = re.compile(r"^(?:static\s+)?func\s+\w+")
DECLARATION = re.compile(r"^(?:static\s+)?(?:var|const|signal|enum|class)\b")


def statements(source):
    """Yield (line, indentation, code) for logical GDScript statements."""
    code = NON_CODE.sub(lambda match: re.sub(r"[^\n]", " ", match[0]), source)
    parts = []
    depth = 0
    for number, line in enumerate(code.splitlines(), 1):
        if not line.strip():
            continue
        if not parts:
            start = number
            indent = len(line.expandtabs(4)) - len(line.expandtabs(4).lstrip())
        parts.append(line.strip())
        depth += sum(line.count(char) for char in "([{")
        depth -= sum(line.count(char) for char in ")]}")
        if depth > 0 or line.rstrip().endswith("\\"):
            continue
        yield start, indent, " ".join(parts)
        parts = []


def violations(source):
    """Report late declarations in each class, never function-local variables."""
    # Each scope tracks its header indent, member indent and whether a method
    # has begun. Nested classes get their own independent declaration section.
    scopes = [{"header": -1, "member": 0, "method": False}]
    for number, indent, code in statements(source):
        while len(scopes) > 1 and indent <= scopes[-1]["header"]:
            scopes.pop()
        scope = scopes[-1]
        if scope["member"] is None:
            scope["member"] = indent
        if indent != scope["member"]:
            continue
        while (annotation := ANNOTATION.match(code)):
            code = code[annotation.end():]
        if METHOD.match(code):
            scope["method"] = True
        elif DECLARATION.match(code):
            if scope["method"]:
                yield number
            if re.match(r"^class\s+", code):
                scopes.append({"header": indent, "member": None, "method": False})



def naming_violations(source):
    """Reject recurring ambiguous local names and warning suppression.

    Native Godot handles identifier collisions and assignment analysis.
    Existing class-level dialogue APIs named lines remain unchanged.
    """
    methods = []
    for number, indent, code in statements(source):
        while methods and indent <= methods[-1]:
            methods.pop()
        if re.match(r"^@warning_ignore(?:_start|_restore)?\b", code):
            yield number, "AA4-D005 do not suppress compiler warnings; fix the cause"
        while (annotation := ANNOTATION.match(code)):
            code = code[annotation.end():]
        if METHOD.match(code):
            methods.append(indent)
        match = re.match(r"^(?:static\s+)?var\s+(found|lines)\b", code)
        if match and (match[1] == "found" or methods):
            yield number, f"AA4-D004 use a purpose-specific name instead of {match[1]}"


CLOCK = re.compile(r"\belapsed_days\s*(?:[-+*/%&|^]|<<|>>|\*\*)?=(?!=)")
SCENARIO = re.compile(
    r"\b(?:state|game_state)\s*\.\s*(?:chapter_\d+|sales_|finance_|warehouse_|"
    r"returns_report|training_|recruit\b|commit_|handover_|choice\b|complete_qa\b)"
    r"|\b(?:if|elif|match)\s+.*\bchapter_\d+\b"
)


def architecture(path, source, function_limit=60, script_limit=500, depth_limit=3):
    """Yield severity, line and advice. The coordinator may wire chapter roots."""
    length = len(source.splitlines())
    if length > script_limit:
        yield "review", 1, f"AA4-R001 {length} lines, review responsibilities"
    method, start, last = "", 0, 0
    levels = []
    for number, indent, code in statements(source):
        if not indent:
            if start and last - start + 1 > function_limit:
                yield "review", start, f"AA4-R002 {method} exceeds {function_limit} lines, review extraction"
            method = code.split("(")[0].split()[-1] if METHOD.match(code) else ""
            start = number if method else 0
        last = number
        if CLOCK.search(code) and not path.startswith("tests/"):
            owner = path == "scenes/state/production_state.gd"
            declaration = not indent and re.match(r"var elapsed_days\b", code)
            if not (owner and (declaration or method in ("complete_qa", "advance_production_day"))):
                yield "error", number, "AA4-D002 advance time through GameState.advance_production_day()"
        if path == "scenes/diorama.gd" and SCENARIO.search(code):
            yield "error", number, "AA4-D003 move scenario rules to the chapter controller"
        while levels and levels[-1] >= indent:
            levels.pop()
        if re.match(r"(if|elif|else|match)\b", code):
            levels.append(indent)
            if len(levels) == depth_limit + 1:
                yield "review", number, "AA4-R003 review nested conditions for early returns"
    if start and last - start + 1 > function_limit:
        yield "review", start, f"AA4-R002 {method} exceeds {function_limit} lines, review extraction"


def reuse_prompts(sources):
    # Compare blocks of four executable statements, excluding trivial flow.
    blocks = {}
    for path, source in sources.items():
        if not path.startswith(("controllers/", "chapters/")):
            continue
        window = []
        for line, indent, code in statements(source):
            if not indent:
                window.clear()
                continue
            window.append((line, code))
            window = window[-4:]
            key = tuple(item[1] for item in window)
            if len(window) == 4 and sum(map(len, key)) >= 80:
                blocks.setdefault(key, {}).setdefault(path, window[0][0])
    seen = set()
    for matches in blocks.values():
        paths = tuple(matches)
        if len(paths) >= 3 and paths not in seen:
            seen.add(paths)
            yield ", ".join(f"{p}:{n}" for p, n in matches.items()) + ": review AA4-R004 consider sharing this block"


def main():
    parser = argparse.ArgumentParser()
    for flag, default in (("function", 60), ("script", 500), ("depth", 3)):
        parser.add_argument("--" + flag + "-limit", type=int, default=default)
    limits = vars(parser.parse_args())
    root = Path(__file__).resolve().parents[1]
    tracked = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "*.gd"],
        cwd=root,
    ).decode().split("\0")
    paths = sorted({path for path in tracked if path and (root / path).is_file()})
    errors = 0
    sources = {p: (root / p).read_text(encoding="utf-8-sig") for p in paths}
    for path, source in sources.items():
        for severity, line, advice in architecture(path, source, **limits):
            print(f"{path}:{line}: {severity} {advice}")
            errors += severity == "error"
        for line in violations(source):
            print(f"{path}:{line}: AA4-D001 class declaration must appear before methods")
            errors += 1
        for line, advice in naming_violations(source):
            print(f"{path}:{line}: {advice}")
            errors += 1
    for message in reuse_prompts(sources):
        print(message)
    print(f"GDScript architecture and declaration order: {len(paths)} scripts checked, {errors} violations.")
    return int(errors != 0)


if __name__ == "__main__":
    raise SystemExit(main())
