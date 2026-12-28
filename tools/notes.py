#!/usr/bin/env python3
"""The text of a release on GitHub, from the same file the app shows in What's new: tools/notes.py 0.2.0"""
import json, pathlib, sys
r = next((r for r in json.loads((pathlib.Path(__file__).resolve().parents[1] / "release-notes.json").read_text()) if r["version"] == sys.argv[1]), None)
if not r: sys.exit(f"release-notes.json says nothing about {sys.argv[1]}")
part = lambda lang: "\n".join(f"- {line}" for line in r["notes"][lang])
print(f"""{part("en")}

<details>
<summary>По-русски</summary>

{part("ru")}

</details>

The `.ipa` is unsigned: sign it with AltStore, SideStore, Sideloadly or your own certificate. It needs iOS 26 or later.

It was built here from the code of this tag. To check the file you have: `gh attestation verify Ponpoko-{r["version"]}.ipa --repo cykacloud/ponpoko-ios`""")
