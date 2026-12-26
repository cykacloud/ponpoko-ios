"""The other app icons: the same sign on other grounds. Writes App/Icons/<Name>.icon next to the main App/AppIcon.icon.

The colours are the same as in Design/AppIcons.swift, which draws them in the settings."""
import json, pathlib, re, shutil

root = pathlib.Path(__file__).resolve().parents[1] / "App"
icons = {  # top and bottom of the ground, and the sign when it isn't white
    "Ember": ("FF8A4C", "B3202A", None),
    "Rose": ("FF9EC6", "C2185B", None),
    "Violet": ("B794FF", "5B21B6", None),
    "Ocean": ("5CC8FF", "1746D1", None),
    "Moss": ("9BE38C", "12713A", None),
    "Night": ("34343E", "08080B", None),
    "Paper": ("FFFFFF", "ECECF2", "6D3BE0"),
}

def color(hex): return "srgb:" + ",".join(f"{int(hex[i:i + 2], 16) / 255:.5f}" for i in (0, 2, 4)) + ",1.00000"

base = json.loads((root / "AppIcon.icon/icon.json").read_text())
for name, (top, bottom, sign) in icons.items():
    folder = root / f"Icons/{name}.icon"
    shutil.rmtree(folder, ignore_errors=True)
    shutil.copytree(root / "AppIcon.icon", folder)
    icon = json.loads(json.dumps(base))
    icon["fill"]["linear-gradient"] = [color(top), color(bottom)]
    (folder / "icon.json").write_text(json.dumps(icon, indent=2) + "\n")
    if sign:
        for f in (folder / "Assets").glob("*.svg"): f.write_text(re.sub(r"(?i)#fff(fff)?\b|\bwhite\b", "#" + sign, f.read_text()))
print(", ".join(icons))
