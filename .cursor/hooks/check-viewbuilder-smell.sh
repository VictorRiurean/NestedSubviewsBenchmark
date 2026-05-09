#!/bin/bash
#
# After the agent edits a Swift file, scan it for `@ViewBuilder` members
# that match the boy-scout migration pattern and surface a reminder via
# `additional_context` so the agent applies the migration before
# completing.
#
# We only flag *structural* smells that the skill targets:
#   - `@ViewBuilder` computed properties (`@ViewBuilder var foo: some View {`)
#   - `@ViewBuilder` funcs taking parameters (`@ViewBuilder func foo(...)`)
# We deliberately do NOT flag `@ViewBuilder content: () -> Content` or
# `@ViewBuilder let content` (these are container patterns, not smells).
#
# The detection runs in Python so we can match across the common
# multi-line form (`@ViewBuilder` on its own line followed by the
# var/func declaration).
#
# Failures fail-open. The hook is informational, not a gate.

set -u

input=$(cat)

HOOK_INPUT="$input" python3 <<'PY'
import json, re, sys, os

try:
    data = json.loads(os.environ.get("HOOK_INPUT", "{}"))
except Exception:
    print(json.dumps({}))
    sys.exit(0)

ti = (data.get("tool_input") or {})
file_path = ti.get("file_path") or ti.get("path") or ""

if not file_path or not file_path.endswith(".swift"):
    print(json.dumps({}))
    sys.exit(0)

# Skip tests, generated, vendored.
skip_segments = ("/Tests/", "/Pods/", "/.build/", "/DerivedData/", "Tests.swift")
if any(seg in file_path for seg in skip_segments):
    print(json.dumps({}))
    sys.exit(0)

if not os.path.isfile(file_path):
    print(json.dumps({}))
    sys.exit(0)

try:
    src = open(file_path, encoding="utf-8").read()
except Exception:
    print(json.dumps({}))
    sys.exit(0)

# Match @ViewBuilder followed (on the same or next line, possibly with
# access modifiers) by either:
#   var <name>: some View ...
#   func <name>(...) -> some View ...
# but NOT @ViewBuilder on a parameter (which is `let content: Content`
# inside a struct / function arg list).

property_re = re.compile(
    r'^\s*@ViewBuilder\s*\n\s*(?:private|fileprivate|internal|public|open)?\s*(?:static\s+)?var\s+([A-Za-z_][A-Za-z0-9_]*)\s*:\s*some\s+View',
    re.MULTILINE,
)
func_with_params_re = re.compile(
    r'^\s*@ViewBuilder\s*\n\s*(?:private|fileprivate|internal|public|open)?\s*(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(\s*[^)]*[A-Za-z_][^)]*\)\s*(?:->\s*some\s+View)?',
    re.MULTILINE,
)
# Also catch the inline form on a single line.
inline_property_re = re.compile(
    r'^\s*@ViewBuilder\s+(?:private|fileprivate|internal|public|open)?\s*(?:static\s+)?var\s+([A-Za-z_][A-Za-z0-9_]*)\s*:\s*some\s+View',
    re.MULTILINE,
)
inline_func_re = re.compile(
    r'^\s*@ViewBuilder\s+(?:private|fileprivate|internal|public|open)?\s*(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(\s*[^)]*[A-Za-z_][^)]*\)\s*(?:->\s*some\s+View)?',
    re.MULTILINE,
)

def line_no(text: str, idx: int) -> int:
    return text.count("\n", 0, idx) + 1

hits: list[tuple[str, int, str]] = []
for kind, regex in (
    ("property", property_re),
    ("property", inline_property_re),
    ("func(params)", func_with_params_re),
    ("func(params)", inline_func_re),
):
    for m in regex.finditer(src):
        hits.append((kind, line_no(src, m.start()), m.group(1)))

# Deduplicate (same name + line)
unique = sorted({(line, name, kind) for kind, line, name in hits})

if not unique:
    print(json.dumps({}))
    sys.exit(0)

# Cap at 10 entries to keep messages tight.
sample = unique[:10]
detail_lines = "\n".join(
    f"  - line {line}: @ViewBuilder {kind} `{name}`"
    for line, name, kind in sample
)
overflow = "" if len(unique) <= 10 else f"\n  - …and {len(unique) - 10} more"

msg = (
    f"Boy-scout migration check: detected {len(unique)} @ViewBuilder "
    f"member(s) in {file_path} that match the migration pattern.\n\n"
    "Apply the boy-scout-migrate-to-nested-substructs skill before "
    "completing this turn. Each @ViewBuilder property and "
    "parameter-taking @ViewBuilder func that is not one of the three "
    "carve-outs (inline conditional with multiple types, container "
    "`content:` parameter, single-line wrapper) should become a "
    "`private struct` subview that takes only the slice of state it "
    "reads.\n\n"
    f"Locations:\n{detail_lines}{overflow}"
)

print(json.dumps({"additional_context": msg}))
PY
