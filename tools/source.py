#!/usr/bin/env python3
"""Writes the list AltStore and SideStore read, which is also where the app looks for a newer version of itself.

    tools/source.py <file.ipa> <the last source.json, if there is one> > source.json
"""
import hashlib, json, pathlib, plistlib, re, sys, zipfile

REPO = "https://github.com/cykacloud/ponpoko-ios"
RAW = "https://raw.githubusercontent.com/cykacloud/ponpoko-ios/main"
root = pathlib.Path(__file__).resolve().parents[1]
ipa = pathlib.Path(sys.argv[1])

with zipfile.ZipFile(ipa) as z:
    info = plistlib.loads(z.read("Payload/Ponpoko.app/Info.plist"))
version, build = info["CFBundleShortVersionString"], info["CFBundleVersion"]
notes = next((r for r in json.loads((root / "release-notes.json").read_text()) if r["version"] == version), None)
if not notes: sys.exit(f"release-notes.json says nothing about {version}")

this = {
    "version": version, "buildVersion": build, "marketingVersion": version, "date": notes["date"],
    "localizedDescription": "\n".join(f"• {line}" for line in notes["notes"]["en"]),
    "downloadURL": f"{REPO}/releases/download/v{version}/{ipa.name}",
    "size": ipa.stat().st_size, "sha256": hashlib.sha256(ipa.read_bytes()).hexdigest(), "minOSVersion": info["MinimumOSVersion"],
}
before = []
if len(sys.argv) > 2 and (old := pathlib.Path(sys.argv[2])).exists():
    before = [v for v in json.loads(old.read_text())["apps"][0]["versions"] if v["version"] != version]
newest = lambda v: [int(n) for n in re.findall(r"\d+", v["version"])]

look = {"iconURL": f"{RAW}/assets/icon.png", "tintColor": "#7A3BE8"}
print(json.dumps({
    "name": "Ponpoko", "identifier": "cloud.cyka.ponpoko.source", "subtitle": "Your GitLab, on iPhone and iPad", "website": REPO, **look,
    "apps": [{
        "name": "Ponpoko", "bundleIdentifier": info["CFBundleIdentifier"], "developerName": "cyka.cloud", "category": "developer",
        "subtitle": "Your GitLab, on iPhone and iPad",
        "localizedDescription": "A native client for GitLab: merge requests, code with a real editor, pipelines, issues and the inbox. For gitlab.com and any GitLab of your own.\n\nAn independent, unofficial client for GitLab™, not made or endorsed by GitLab Inc.",
        **look, "versions": sorted([this, *before], key=newest, reverse=True),
        "appPermissions": {"entitlements": [], "privacy": {k: v for k, v in info.items() if k.endswith("UsageDescription")}},
    }],
    "news": [],
}, ensure_ascii=False, indent=2))
