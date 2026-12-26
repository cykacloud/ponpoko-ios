#!/usr/bin/env python3
"""Draws the app's icons from Tabler's SVGs: every name in tools/icons.txt becomes an asset and a case of `Icon`.

    tools/icons.py <folder of @tabler/icons 3.46.0>/icons

What it writes is checked in, so building the app needs neither npm nor this script. An icon that isn't in the list
doesn't compile.
"""
import json, pathlib, re, shutil, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
DESIGN = ROOT / "Packages/PonpokoUI/Sources/Design"
OUT = DESIGN / "Resources/Icons.xcassets"
src = pathlib.Path(sys.argv[1])
names = sorted(set((ROOT / "tools/icons.txt").read_text().split()))
missing = [n for n in names if not (src / ("filled" if n.endswith("-filled") else "outline") / f"{n.removesuffix('-filled')}.svg").exists()]
if missing:
    sys.exit("no such Tabler icons: " + ", ".join(missing))
shutil.rmtree(OUT, ignore_errors=True)
OUT.mkdir(parents=True)
info = {"info": {"author": "xcode", "version": 1}}
(OUT / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")


def case(n):
    head, *rest = n.split("-")
    name = head + "".join(w.capitalize() for w in rest)
    name = "i" + name if name[0].isdigit() else name
    return f"`{name}`" if name in {"repeat", "switch", "import"} else name


for n in names:
    filled = n.endswith("-filled")
    svg = (src / ("filled" if filled else "outline") / f"{n.removesuffix('-filled')}.svg").read_text()
    d = OUT / f"{n}.imageset"
    d.mkdir()
    # an asset catalog wants a literal colour; template rendering tints it
    (d / f"{n}.svg").write_text(re.sub(r"<!--.*?-->\s*", "", svg, flags=re.S).replace("currentColor", "#000000"))
    (d / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{n}.svg", "idiom": "universal"}], **info,
        "properties": {"preserves-vector-representation": True, "template-rendering-intent": "template"}}, indent=2) + "\n")
lines = ["// Written by tools/icons.py from tools/icons.txt. Do not edit.", "", "public enum Icon: String, Sendable, CaseIterable, Codable {"]
lines += [f'    case {case(n)} = "{n}"' for n in names] + ["}", ""]
(DESIGN / "Icon+Generated.swift").write_text("\n".join(lines))
print(f"{len(names)} icons")
