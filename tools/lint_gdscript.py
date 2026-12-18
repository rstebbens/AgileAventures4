#!/usr/bin/env python3
"""Keep GDScript class declarations above methods (AA4-D001)."""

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


def main():
    root = Path(__file__).resolve().parents[1]
    tracked = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "*.gd"],
        cwd=root,
    ).decode().split("\0")
    paths = sorted({path for path in tracked if path and (root / path).is_file()})
    errors = 0
    for path in paths:
        for line in violations((root / path).read_text(encoding="utf-8-sig")):
            print(f"{path}:{line}: AA4-D001 class declaration must appear before methods")
            errors += 1
    print(f"GDScript declaration order: {len(paths)} scripts checked, {errors} violations.")
    return int(errors != 0)


if __name__ == "__main__":
    raise SystemExit(main())
