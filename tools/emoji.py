#!/usr/bin/env python3
"""`:sparkles:` and the reactions by name. The names come from github/gemoji (MIT), db/emoji.json.
    tools/emoji.py path/to/emoji.json"""
import json, pathlib, sys

out = {a: e["emoji"] for e in json.load(open(sys.argv[1])) if "emoji" in e for a in e["aliases"]}
# GitLab's own spelling of what gemoji names another way
for theirs, ours in {"thumbsup": "+1", "thumbsdown": "-1", "simple_smile": "slightly_smiling_face", "slight_smile": "slightly_smiling_face", "slight_frown": "slightly_frowning_face", "rolling_eyes": "roll_eyes", "thinking": "thinking", "ok_hand": "ok_hand",
                     "white_check_mark": "white_check_mark", "party": "partying_face", "hugging": "hugs", "raised_hands": "raised_hands", "face_palm": "facepalm", "upside_down": "upside_down_face"}.items():
    if ours in out: out.setdefault(theirs, out[ours])
path = pathlib.Path(__file__).parent.parent / "Packages/PonpokoCore/Sources/Markup/Resources/emoji.json"
path.write_text(json.dumps(out, ensure_ascii=False, sort_keys=True, separators=(",", ":")))
print(len(out), "names,", path.stat().st_size // 1024, "KB")
