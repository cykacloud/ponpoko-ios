#!/usr/bin/env python3
"""Every word of the app lives in common/texts; this turns it into what the app is built from.

    tools/texts.py            write the generated files
    tools/texts.py --check    fail when they are out of date (CI)

common/texts/keys/<module>.json     what each text is for: {"key": {"about": "…", "max": 24}}
common/texts/<language>/<module>.json     {"key": "text"} or {"key": {"one": "…", "few": "…", "many": "…", "other": "…"}}

A key becomes a Swift name, so a misspelt one doesn't compile: `inbox.empty.title` is `T.inboxEmptyTitle`. A text with
{placeholders} becomes a function: "{count} commits" is `T.mrCommits(count: 3)`; `count` is a number and picks the plural.
English is complete by definition. Any other language may miss texts: English is shown in their place.

Two modules are read by iOS itself and not by the app: `system` (names of widgets' settings and of actions in Shortcuts) and
`phrases` (what is said to Siri). They become Shared/<language>.lproj. There a text has ${parameters}, and its name in the
source is the key and the parameters after it: "intent.open.summary \\(\\.$section)". A phrase's name is its English text.
"""
import json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
TEXTS = ROOT / "common/texts"
OUT = ROOT / "Packages/PonpokoCore/Sources/Texts"
SHARED = ROOT / "Shared"
FOR_SYSTEM = {"system": "Localizable", "phrases": "AppShortcuts"}
PLURALS = {"zero", "one", "two", "few", "many", "other"}
problems = []


def load(path):
    def pairs(items):
        names = [k for k, _ in items]
        problems.extend(f"{path.relative_to(ROOT)}: {k} is there twice" for k in {k for k in names if names.count(k) > 1})
        return dict(items)
    return json.loads(path.read_text(), object_pairs_hook=pairs)


def forms(v):
    return v.values() if isinstance(v, dict) else [v]


def holes(v):
    return {h for f in forms(v) for h in re.findall(r"\{(\w+)\}", f)}


def swift_name(key):
    head, *rest = re.split(r"[.\-_]", key)
    name = head + "".join(w[:1].upper() + w[1:] for w in rest)
    return f"`{name}`" if name in {"default", "in", "is", "as", "for", "import", "return", "self", "switch", "case", "continue", "repeat"} else name


modules = sorted(p.stem for p in (TEXTS / "keys").glob("*.json"))
languages = sorted(p.name for p in TEXTS.iterdir() if p.is_dir() and p.name != "keys")
keys, texts, of = {}, {lang: {} for lang in languages}, {}
for m in modules:
    about = load(TEXTS / "keys" / f"{m}.json")
    for k, v in about.items():
        if k in keys:
            problems.append(f"{k} is in two modules")
        if not v.get("about"):
            problems.append(f"{k}: say what it is for")
        keys[k] = v
        of[k] = m
    for lang in languages:
        path = TEXTS / lang / f"{m}.json"
        if not path.exists():
            continue
        for k, v in load(path).items():
            if k not in about:
                problems.append(f"{path.relative_to(ROOT)}: {k} is not in keys/{m}.json")
            texts[lang][k] = v

names = {}
for k in keys:
    if (n := swift_name(k)) in names:
        problems.append(f"{k} and {names[n]} are one name in Swift")
    names[n] = k
    if k not in texts["en"]:
        problems.append(f"{k} has no English text")
for lang in languages:
    for k, v in texts[lang].items():
        en = texts["en"].get(k)
        if en is None:
            continue
        if isinstance(v, dict) and (set(v) - PLURALS or "other" not in v):
            problems.append(f"{lang}: {k}: plural forms are {', '.join(sorted(PLURALS))}, and `other` is always there")
        if holes(v) != holes(en) and not (isinstance(v, dict) and holes(v) <= holes(en)):
            problems.append(f"{lang}: {k}: placeholders are {sorted(holes(v))}, in English {sorted(holes(en))}")
        if any(not f.strip() for f in forms(v)):
            problems.append(f"{lang}: {k} is empty")
        if (most := keys[k].get("max")) and any(len(re.sub(r"\{\w+\}", "00", f)) > most for f in forms(v)):
            problems.append(f"{lang}: {k} is longer than {most}")
if problems:
    sys.exit("\n".join(problems))

swift = ['// Written by tools/texts.py from common/texts. Do not edit.', '', 'extension T {']
own = [k for k in sorted(keys) if of[k] not in FOR_SYSTEM]
for k in own:
    v = texts["en"][k]
    shown = next(iter(forms(v))) if not isinstance(v, dict) else v["other"]
    swift.append(f"    /// {shown.splitlines()[0]}")
    args = sorted(holes(v), key=lambda h: (h != "count", h))
    if isinstance(v, dict) and "count" not in args:
        args.insert(0, "count")
    if args:
        params = ", ".join(f"{a}: {'Int' if a == 'count' else 'String'}" for a in args)
        given = ", ".join(f'"{a}": {a}' for a in args if a != "count")
        count = ", count: count" if "count" in args else ""
        swift.append(f'    public static func {swift_name(k)}({params}) -> String {{ say("{k}"{count}, [{given or ":"}]) }}')
    else:
        swift.append(f'    public static var {swift_name(k)}: String {{ say("{k}") }}')
swift += ["}", ""]
files = {OUT / "Generated.swift": "\n".join(swift)}
for lang in languages:
    files[OUT / "Resources" / f"texts-{lang}.json"] = json.dumps({k: v for k, v in texts[lang].items() if of.get(k) not in FOR_SYSTEM}, ensure_ascii=False, indent=0, sort_keys=True) + "\n"

    def quoted(t):
        return '"' + t.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    for module, table in FOR_SYSTEM.items():
        lines = []
        for k in sorted(k for k in keys if of[k] == module):
            en = texts["en"][k]
            name = en if module == "phrases" else k + "".join(" ${" + h + "}" for h in re.findall(r"\{(\w+)\}", en))
            lines.append(f"{quoted(name)} = {quoted(texts[lang].get(k, en))};\n")
        if lines:
            files[SHARED / f"{lang}.lproj" / f"{table}.strings"] = "".join(lines)

# a phrase that isn't in the source word for word is never recognised
source = "".join(p.read_text() for p in [*(ROOT / "App").rglob("*.swift"), *SHARED.rglob("*.swift")])
for k in (k for k in keys if of[k] == "phrases"):
    said = re.sub(r"\$\{(\w+)\}", lambda m: "\\(.applicationName)" if m[1] == "applicationName" else f"\\(\\.${m[1]})", texts["en"][k])
    if said not in source:
        sys.exit(f"{k}: this phrase isn't in the source: {said}")

old = [p for p, text in files.items() if not p.exists() or p.read_text() != text]
if "--check" in sys.argv:
    if old:
        sys.exit("out of date, run tools/texts.py: " + ", ".join(str(p.relative_to(ROOT)) for p in old))
else:
    for p, text in files.items():
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text)
done = ", ".join(f"{lang} {100 * len(texts[lang]) // max(1, len(keys))}%" for lang in languages)
print(f"{len(keys)} texts: {done}")
