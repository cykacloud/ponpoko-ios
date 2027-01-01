#!/usr/bin/env python3
"""What the app on iPhone and a coming one on Android know alike lies in common/ as JSON; this makes Swift of it.

    tools/common.py            write the generated files
    tools/common.py --check    fail when they are out of date (CI)

common/server.json     since which version a GitLab can do something, and the oldest one the app promises to work with
common/actions.json    commands of a comment for a server that doesn't tell its own: what goes after each, and where it works
common/colors.json     colours of code, of changes, of a terminal, of people without a picture, and the app's icons

Words have a tool of their own, tools/texts.py.
"""
import json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
CORE, UI = ROOT / "Packages/PonpokoCore/Sources", ROOT / "Packages/PonpokoUI/Sources"
HEAD = "// Made by tools/common.py from common/{}. Don't edit it here.\n"


def read(name): return json.loads((ROOT / "common" / name).read_text())
def hexed(color):
    if not re.fullmatch(r"#[0-9A-F]{6}", color): sys.exit(f"common/colors.json: {color} isn't a colour like #1A9E4B")
    return "0x" + color[1:]
def text(s): return json.dumps(s, ensure_ascii=False)


def server():
    s = read("server.json")
    for name, f in s["features"].items():
        if not re.fullmatch(r"\d+\.\d+", f["since"]): sys.exit(f"common/server.json: {name} is since {f['since']}?")
    cases = "\n".join(f"        /// {f['about'][:1].upper() + f['about'][1:]}.\n        case {name}" for name, f in s["features"].items())
    since = "\n".join(f"        .{name}: {text(f['since'])}," for name, f in s["features"].items())
    return f"""public extension Server {{
    enum Feature: String, Sendable, CaseIterable {{
{cases}
    }}

    /// The oldest version the app promises to work with.
    static let oldest: Version = {text(s["oldest"])}

    internal static let since: [Feature: Version] = [
{since}
    ]
}}
"""


def actions():
    rows = []
    for a in read("actions.json"):
        rest = f", {text(a['value'])}" if a.get("value") else ""
        if a.get("aliases"): rest += f", aliases: [{', '.join(map(text, a['aliases']))}]"
        rows.append(f"        (.init({text(a['name'])}{rest}), [{', '.join('.' + o for o in a['on'])}]),")
    return "\nextension QuickAction {\n    enum Ground: Sendable { case issue, mergeRequest, epic }\n    static let known: [(action: QuickAction, on: Set<Ground>)] = [\n" + "\n".join(rows) + "\n    ]\n}\n"


def paints():
    c = read("colors.json")
    def palette(p): return ".init(" + ", ".join(f"{k}: {hexed(v)}" for k, v in p.items()) + ")"
    def pair(p): return f"({hexed(p['light'])}, {hexed(p['dark'])})"
    themes = "\n".join(f"        CodeTheme(id: {text(t['id'])}, name: {text(t['name'])},\n            light: {palette(t['light'])},\n            dark: {palette(t['dark'])})," for t in c["code"])
    diff = "\n".join(f"    static let {k}: (light: UInt32, dark: UInt32) = {pair(v)}" for k, v in c["diff"].items())
    return f"""import Foundation

public nonisolated extension CodeTheme {{
    static let all: [CodeTheme] = [
{themes}
    ]
}}

/// Lines of a change, as most people see them and for those who don't tell red from green.
nonisolated enum ChangePaint {{
{diff}
}}

/// The sixteen colours of a terminal.
nonisolated let terminalPaint: [(light: UInt32, dark: UInt32)] = [
    {", ".join(pair(p) for p in c["terminal"][:8])},
    {", ".join(pair(p) for p in c["terminal"][8:])},
]
"""


def signs():
    c = read("colors.json")
    icons = "\n".join(f"        AppIcon(id: {text(i['id']) if i['id'] else 'nil'}, top: {hexed(i['top'])}, bottom: {hexed(i['bottom'])}, sign: {hexed(i['sign'])})," for i in c["icons"])
    return f"""extension Initials {{
    static let colors: [UInt32] = [{", ".join(map(hexed, c["initials"]))}]
}}

public extension AppIcon {{
    static let all = [
{icons}
    ]
}}
"""


files = {
    CORE / "GitLabAPI/Common.swift": HEAD.format("server.json and common/actions.json") + server() + actions(),
    UI / "Design/Common.swift": HEAD.format("colors.json") + paints(),
    UI / "Signs/Common.swift": HEAD.format("colors.json") + signs(),
}
old = [p for p, s in files.items() if not p.exists() or p.read_text() != s]
if "--check" in sys.argv:
    if old: sys.exit("out of date, run tools/common.py: " + ", ".join(str(p.relative_to(ROOT)) for p in old))
else:
    for p in old: p.write_text(files[p])
print(f"{len(files)} files, {len(old)} changed")
