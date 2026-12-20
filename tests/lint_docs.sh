#!/usr/bin/env bash
# Static Markdown hygiene linter shared by `make lint` and GitHub Actions CI.
# Checks: broken local links, untagged/unclosed code fences, CRLF endings,
# trailing newline, and <=100-column table rows in dotfiles/hypr/manuals/.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v python3 &>/dev/null; then
    echo "lint_docs: SKIP (python3 not installed)"
    exit 0
fi

python3 - "${REPO_ROOT}" <<'PY'
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
docs = sorted(
    p for p in root.rglob("*.md")
    if ".git" not in p.parts
)

errors = []
for p in docs:
    rel = p.relative_to(root)
    raw = p.read_bytes()
    text = raw.decode("utf-8", errors="replace")

    if b"\r\n" in raw:
        errors.append(f"{rel}: CRLF line endings detected")
    if text and not text.endswith("\n"):
        errors.append(f"{rel}: missing trailing newline")

    in_fence = False
    fence_char = ""
    fence_len = 0
    fence_start = 0

    for lineno, line in enumerate(text.splitlines(), 1):
        fence_match = re.match(r"^\s*(`{3,}|~{3,})(.*)$", line)
        if fence_match:
            marker, info = fence_match.group(1), fence_match.group(2).strip()
            if not in_fence:
                in_fence = True
                fence_char, fence_len, fence_start = marker[0], len(marker), lineno
                if not info:
                    errors.append(f"{rel}:{lineno}: untagged fenced code block")
            elif marker[0] == fence_char and len(marker) >= fence_len and not info:
                in_fence = False
            continue
        if in_fence:
            continue

        if "dotfiles/hypr/manuals/" in str(rel) and line.startswith("|") and len(line) > 100:
            errors.append(f"{rel}:{lineno}: manual table row exceeds 100 chars ({len(line)})")

        for link_match in re.finditer(r"!?\[[^\]]*\]\(([^)]+)\)", line):
            target = link_match.group(1).strip()
            if target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            path_part = target.split("#", 1)[0].strip()
            if path_part.startswith("file://"):
                errors.append(f"{rel}:{lineno}: hardcoded file:// link '{target}'")
                continue
            resolved = (p.parent / path_part).resolve()
            if not resolved.exists():
                errors.append(f"{rel}:{lineno}: broken relative link '{target}'")

    if in_fence:
        errors.append(f"{rel}:{fence_start}: unclosed fenced code block")

if errors:
    for err in errors:
        print(f"ERROR: {err}", file=sys.stderr)
    print(f"lint_docs: FAIL ({len(errors)} issue(s) across {len(docs)} markdown files)", file=sys.stderr)
    sys.exit(1)

print(f"lint_docs: OK ({len(docs)} markdown files)")
PY
