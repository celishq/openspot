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

LINE = r"(?m)(^[ \t]*|\\n|(?<=[\"'`]))"
SHELL_KINDS = {".sh", ".awk"}


def keys(mapping):
    names = "|".join(re.escape(k) for k in sorted(mapping, key=len, reverse=True))
    line = re.compile(LINE + "(" + names + ")=")
    start = re.compile(r"(?m)^[ \t]*(" + names + ")=")
    js = re.compile(r"([{,]\s*)([\"']?)(" + names + r")\2(\s*:)")
    swift = re.compile(r'((?<=[\[,] )\("|(?<=\[)\("|key: ")(' + names + r')(",|", value:)')

    def move(text, suffix):
        def line_key(m):
            if suffix in SHELL_KINDS and m.group(1).strip(" \t") == "" and start.match(text, m.start()) and not m.group(1) == "\\n":
                return m.group(0)
            return m.group(1) + mapping[m.group(2)] + "="
        text = line.sub(line_key, text)
        if suffix == ".js":
            text = js.sub(lambda m: m.group(1) + m.group(2) + mapping[m.group(3)] + m.group(2) + m.group(4), text)
        if suffix == ".swift":
            text = swift.sub(lambda m: m.group(1) + mapping[m.group(2)] + m.group(3), text)
        return text
    move.wants_suffix = True
    return move


SKIPPED = []


def separator(text, m, real):
    if real:
        return "\n" + m.group(1)
    if m.group(1) == "\\n":
        at = m.start() + 1
        count = 0
        while at - count - 1 >= 0 and text[at - count - 1] == "\\":
            count += 1
        return "\\" * count + "n"
    return "\\n"


def lines(mapping, first=False):
    names = "|".join(re.escape(k) for k in sorted(mapping, key=len, reverse=True))
    line = re.compile(LINE + "(" + names + r")=((?:[^\n\"'`\\]|\\\([^)]*\))*)")
    start = re.compile(r"(?m)^[ \t]*(" + names + ")=")
    js = re.compile(r"(" + ("{" if first else "[{,]") + r"\s*)([\"']?)(" + names + r")\2(\s*:\s*)([^,}\n]*[^,}\s])")
    swift = re.compile(r'((?<=[\[,] )|(?<=\[))\("(' + names + r')", ([^)]*)\)')
    swift_init = re.compile(r'\.init\(key: "(' + names + r')", value: ([^)]*)\)')

    def literal(raw):
        return raw[1:-1] if len(raw) > 1 and raw[0] == raw[-1] and raw[0] in "\"'`" else None

    def written(out, raw, value, form):
        return ", ".join(form(k, raw if i == 0 and value is None else '"' + v + '"') for i, (k, v) in enumerate(out))

    def move(text, suffix, path):
        def line_key(m):
            pre, key, value = m.group(1), m.group(2), m.group(3)
            real = pre != "\\n" and (pre != "" or m.start() == 0 or text[m.start() - 1] == "\n")
            if suffix in SHELL_KINDS and real:
                return m.group(0)
            out = mapping[key](value)
            if out is None:
                return m.group(0)
            after = text[m.end():m.end() + 1]
            if len(out) > 1 and after in "\"'`" and text[m.end() + 1:m.end() + 9].lstrip().startswith("+"):
                SKIPPED.append(f"{path}: {m.group(0).strip()}")
                return m.group(0)
            quote = text[m.start() - 1] if m.start() > 0 else ""
            if suffix in SHELL_KINDS and pre == "" and quote in "\"'" and after == quote:
                sep = quote + " " + quote
            else:
                sep = separator(text, m, real)
            return pre + sep.join(f"{k}={v}" for k, v in out)
        text = line.sub(line_key, text)
        if suffix == ".js":
            def js_key(m):
                raw = m.group(5)
                value = literal(raw)
                if value is None and raw[:1] in "\"'`":
                    SKIPPED.append(f"{path}: {m.group(0).strip()}")
                    return m.group(0)
                out = mapping[m.group(3)](value if value is not None else raw)
                if out is None:
                    return m.group(0)
                q = m.group(2)
                return m.group(1) + written(out, raw, value, lambda k, v: f"{q}{k}{q}: {v}")
            text = js.sub(js_key, text)
        if suffix == ".swift":
            def swift_key(m):
                raw = m.group(3).strip()
                value = literal(raw)
                out = mapping[m.group(2)](value if value is not None else raw)
                if out is None:
                    return m.group(0)
                return written(out, raw, value, lambda k, v: f'("{k}", {v})')
            text = swift.sub(swift_key, text)

            def init_key(m):
                raw = m.group(2).strip()
                value = literal(raw)
                out = mapping[m.group(1)](value if value is not None else raw)
                if out is None:
                    return m.group(0)
                return written(out, raw, value, lambda k, v: f'.init(key: "{k}", value: {v})')
            text = swift_init.sub(init_key, text)
        return text
    move.wants_path = True
    return move


def options(text, suffix, path):
    holders = [(m.start(), m.group(2)) for m in re.finditer(LINE + r"choice=((?:[^\n\"'`\\]|\\\([^)]*\))*)", text)]
    found = list(re.finditer(LINE + r"option=((?:[^\n\"'`\\]|\\\([^)]*\))*)", text))
    for m in reversed(found):
        ahead = re.split(r"(?:\n|\\n)[ \t]*(?:\n|\\n)|option=", text[m.end():m.end() + 400])[0]
        if "parent=" in ahead:
            continue
        before = [h for h in holders if h[0] < m.start()]
        if not before:
            continue
        holder = before[-1][1]
        if not holder or any(c in holder for c in "%${}"):
            SKIPPED.append(f"{path}: {m.group(0).strip()} of {holder or 'a choice'}")
            continue
        real = m.group(1) != "\\n" and (m.group(1) != "" or m.start() == 0 or text[m.start() - 1] == "\n")
        if suffix in SHELL_KINDS and real:
            continue
        after = text[m.end():m.end() + 1]
        quote = text[m.start() - 1] if m.start() > 0 else ""
        if suffix in SHELL_KINDS and m.group(1) == "" and quote in "\"'" and after == quote:
            sep = quote + " " + quote
        else:
            sep = separator(text, m, real)
        text = text[:m.end()] + sep + "parent=" + holder + text[m.end():]
    return text


options.wants_path = True


def single(rule):
    pattern = re.compile(r"type=choice(\\n|\n[ \t]*)(title=[^\n\\\"']*)\1type=\[choice\]")

    def move(text, suffix, path):
        return pattern.sub(lambda m: "type=[choice]" + m.group(1) + m.group(2), rule(text, suffix, path))
    move.wants_path = True
    return move


BLANK = r"(?:\n[ \t]*\n[ \t]*|\\n\\n|(?<=[\"'])\\n|(?<=[\"'])\n)"


def pictures(text, suffix, path):
    text = re.sub(r"(" + BLANK + r")icon=", r"\1picture=", text)
    out = []
    at = 0
    for m in re.finditer(r"(?:(?<![\w.-])|(?<=\\n))picture=", text):
        if m.start() < at:
            continue
        end = re.search(BLANK + r"|(?<!\\)[\"'`]", text[m.end():])
        stop = m.end() + (end.start() if end else len(text) - m.end())
        block = text[m.end():stop]
        moved = re.sub(r"((?:\\n|\n)[ \t]*)icon=", r"\1value=", block, count=1)
        out.append(text[at:m.end()] + moved)
        at = stop
    out.append(text[at:])
    return "".join(out)


pictures.wants_path = True


def quoted(value, suffix):
    if value and not re.search(r"[\s'\"\\]", value):
        return value
    mark = "'" if suffix in {".swift", ".frame"} else '"'
    return mark + value + mark


def routes(text, suffix, path):
    sep = r"(\\{1,2}n|\n[ \t]*)"
    value = r"((?:[^\n\"'`\\]|\\\([^)]*\))*)"
    found = re.compile(r"(?:(?<=\\n)|(?<![\w.-]))route=" + value + r"((?:" + sep + r"route\.(?:title|replace|query)=" + value + r")*)")
    part = re.compile(sep + r"route\.(title|replace|query)=" + value)

    def move(m):
        if m.group(1).startswith("$("):
            return m.group(0)
        if suffix in SHELL_KINDS and re.match(r"[ \t]*$", text[text.rfind("\n", 0, m.start()) + 1:m.start()]) and not text[max(0, m.start() - 2):m.start()] == "\\n":
            return m.group(0)
        words = ["route", "push", m.group(1)]
        for p in part.finditer(m.group(2)):
            key, said = p.group(2), p.group(3)
            if key == "replace":
                words += ["--replace"] if said == "true" else []
            else:
                words += ["--" + key, quoted(said, suffix)]
        return "action=" + " ".join(words)
    text = found.sub(move, text)
    text = re.sub(r"(?:(?<=\\n)|(?<![\w.-]))session=(?=[^\s$])", "action=session open ", text)
    return text


routes.wants_path = True


PREFIXES = {"bar": "menubar", "toast": "notification", "details": "attachments"}


def places(text, suffix, path):
    def listed(m):
        inside = m.group(2)
        inside = re.sub(r"""(\\?["'])panel\1""", lambda q: q.group(1) + "card" + q.group(1), inside)
        inside = re.sub(r"""(?:,\s*)?(\\?["'])window\1(?:\s*,\s*)?""", lambda q: ", " if q.group(0).startswith(",") and q.group(0).rstrip().endswith(",") else "", inside)
        return m.group(1) + inside + "]"
    text = re.sub(r"(places\s*=\s*\[)([^\]\n]*)\]", listed, text)
    if suffix != ".md":
        text = re.sub(r"(?<=[\s=\"'])(" + "|".join(PREFIXES) + r"):(?=[a-z0-9\[-])", lambda m: PREFIXES[m.group(1)] + ":", text)
    return text


places.wants_path = True


def kind(new, *extra):
    return lambda value: [(new, value)] + list(extra)


def typed(table):
    return lambda value: table.get(value)


RULES = {
    "classes": words(CLASSES),
    "routes": routes,
    "places": places,
    "tone": keys({"tone": "color"}),
    "options": options,
    "pictures": pictures,
    "kinds": lines(first=True, mapping={
        "items": kind("box", ("role", "list")),
        "peek": kind("box", ("role", "peek")),
        "series": kind("number", ("variant", "series")),
        "switch": kind("field", ("type", "bool")),
        "choice": kind("field", ("type", "choice")),
    }),
    "types": single(lines({"type": typed({
        "slider": [("type", "number"), ("variant", "slider")],
        "multiline": [("variant", "multiline")],
        "search": [("variant", "search")],
        "hotkey": [("type", "shortcut")],
        "tick": [("variant", "tick")],
        "swatches": [("variant", "swatches")],
        "ring": [("variant", "ring")],
        "bar": [("variant", "bar")],
        "list": [("variant", "list")],
        "multiple": [("type", "[choice]")],
        "switch": [("type", "bool")],
        "menu": [("type", "choice")],
    })})),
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
            rule = RULES[name]
            if getattr(rule, "wants_path", False):
                moved = rule(moved, file.suffix, file.relative_to(ROOT))
            elif getattr(rule, "wants_suffix", False):
                moved = rule(moved, file.suffix)
            else:
                moved = rule(moved)
        if moved != text:
            file.write_text(moved, encoding="utf-8")
            changed += 1
    print(f"{changed} files moved by {', '.join(names)}")
    for line in SKIPPED:
        print("by hand: " + line)


main()
