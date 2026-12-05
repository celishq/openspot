#!/usr/bin/env python3
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 and Path(sys.argv[1]).is_dir() else Path(__file__).resolve().parent.parent
PLACES = ["core", "store", "examples", "app/Frames", "app/Help", "app/Tests", "app/Core", "app/Shell", "app/Shared", "docs/sample", "scripts", "MANUAL.md"]
KINDS = {".sh", ".js", ".swift", ".frame", ".toml", ".awk", ".jq", ".md", ".xsl", ".py", ".look"}
SKIP = {"scripts/protocol-1.py"}


def files():
    for place in PLACES:
        path = ROOT / place
        found = [path] if path.is_file() else sorted(p for p in path.rglob("*") if p.is_file())
        for file in found:
            if file.suffix in KINDS and str(file.relative_to(ROOT)) not in SKIP and ".build" not in file.parts:
                yield file


def words(mapping, before=r"(?<![\w-])", after=r"(?![\w-])"):
    pattern = re.compile(before + "(" + "|".join(re.escape(k) for k in sorted(mapping, key=len, reverse=True)) + ")" + after)
    return lambda text: pattern.sub(lambda m: mapping[m.group(1)], text)


CLASSES = {
    "text-ink": "text-primary",
    "font-metric": "font-number",
    "font-lead": "font-subheading",
    "bg-well": "bg-inset",
    "gap-part": "gap-inner",
    "p-part": "p-inner",
    "gap-group": "gap-section",
    "p-group": "p-section",
    "py-group": "py-section",
}

RULES = {
    "classes": words(CLASSES),
}


def main():
    names = [a for a in sys.argv[1:] if a in RULES] or list(RULES)
    unknown = [a for a in sys.argv[1:] if a not in RULES and not Path(a).is_dir()]
    if unknown:
        sys.exit("unknown rule: " + ", ".join(unknown) + ". Rules: " + ", ".join(RULES))
    changed = 0
    for file in files():
        try:
            text = file.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        moved = text
        for name in names:
            moved = RULES[name](moved)
        if moved != text:
            file.write_text(moved, encoding="utf-8")
            changed += 1
    print(f"{changed} files moved by {', '.join(names)}")


main()
