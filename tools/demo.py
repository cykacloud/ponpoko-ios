#!/usr/bin/env python3
"""The made-up GitLab of the demo mode, of the screenshots and of the tests: writes Sources/Demo/Resources/world.json.

People, projects and code here are invented. A time is written as "~-90m" (minutes), "~-5h" or "~-3d" from now and becomes
a real one when the app starts, so the demo is always fresh. `tools/demo.py --check` fails when the file is out of date.
"""
import base64, difflib, json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "Packages/PonpokoCore/Sources/Demo/Resources/world.json"
HOST = "https://gitlab.example"

people = {}
def person(i, username, name, **more):
    people[username] = {"id": i, "username": username, "name": name, "avatar_url": None, "web_url": f"{HOST}/{username}", "state": "active", **more}
person(1, "sora", "Sora Lindqvist", bio="Maps of the night sky and the people who look at it.", job_title="iOS engineer", location="Reykjavík", created_at="2019-04-02T10:00:00Z", is_admin=True)
person(2, "mika", "Mika Oyelaran", bio="Backends, telescopes, bad puns.", job_title="Backend engineer", location="Lagos", created_at="2019-06-11T10:00:00Z")
person(3, "juno", "Juno Castellan", bio="Design systems that survive contact with reality.", job_title="Designer", location="Lisbon", created_at="2020-01-20T10:00:00Z")
person(4, "taro", "Taro Whitfield", bio="If it isn't in the pipeline it didn't happen.", job_title="Platform", location="Wellington", created_at="2018-09-01T10:00:00Z")
person(5, "ines", "Ines Kowalczyk", job_title="QA", location="Gdańsk", created_at="2021-03-15T10:00:00Z")
P = lambda u: people[u]
ME = "sora"

LABELS = {n: {"id": i + 1, "name": n, "color": c, "text_color": "#FFFFFF", "description": d} for i, (n, c, d) in enumerate([
    ("type::feature", "#6D2FDB", "Something new"), ("type::bug", "#D92D2D", "Something broken"), ("sky map", "#1D5FD1", "The map itself"),
    ("performance", "#C2410C", ""), ("accessibility", "#0B7285", ""), ("good first issue", "#15803D", "A place to begin"), ("priority::high", "#BE185D", "")])}
for n, c, d in [("next", "#1068BF", "Chosen for the coming weeks"), ("doing", "#D9822B", "Somebody is on it"), ("in review", "#8E44AD", "Waits for another pair of eyes")]:
    LABELS[n] = {"id": len(LABELS) + 1, "name": n, "color": c, "text_color": "#FFFFFF", "description": d}
L = lambda *n: [LABELS[x] for x in n]
def milestone(i, iid, title, start, due, state="active", about="", group=False):
    where = "groups/hoshi" if group else "hoshi/planetarium"
    return {"id": i, "iid": iid, "title": title, "description": about, "state": state, "start_date": start, "due_date": due, "expired": False, "created_at": "~-60d", "web_url": f"{HOST}/{where}/-/milestones/{iid}", **({"group_id": 10} if group else {"project_id": 101})}
MILESTONES = [milestone(1, 4, "3.2 Tiles", "~d-18", "~d+12", about="The sky in tiles: **120 frames a second** on every phone we support.\n\n- [x] Split the catalog\n- [x] Draw only what is seen\n- [ ] Try the slowest iPad"),
              milestone(2, 5, "3.3 Satellites", "~d+13", "~d+47", about="Everything that moves and isn't a star."),
              milestone(3, 1, "Winter sky", "~d-25", "~d+66", about="All of Hoshi at once: the app, the site and the catalog.", group=True), milestone(4, 3, "3.1 Moon", "~d-90", "~d-32", state="closed", about="Phases, craters and the terminator.")]
STONES = {m["title"]: m for m in MILESTONES}

GROUP = {"id": 10, "name": "Hoshi", "full_path": "hoshi", "full_name": "Hoshi", "description": "A planetarium for every pocket", "avatar_url": None, "web_url": f"{HOST}/groups/hoshi", "visibility": "public", "parent_id": None}
projects = {}
def project(i, slug, name, about, stars, issues, ago, topics=(), **more):
    path = f"hoshi/{slug}"
    projects[path] = {"id": i, "name": name, "path": slug, "path_with_namespace": path, "name_with_namespace": f"Hoshi / {name}", "description": about, "avatar_url": None, "web_url": f"{HOST}/{path}",
        "default_branch": "main", "visibility": "public", "star_count": stars, "forks_count": stars // 9, "open_issues_count": issues, "last_activity_at": ago, "archived": False, "topics": list(topics),
        "readme_url": f"{HOST}/{path}/-/blob/main/README.md", "http_url_to_repo": f"{HOST}/{path}.git", "ssh_url_to_repo": f"git@gitlab.example:{path}.git", "issues_enabled": True, "merge_requests_enabled": True, "jobs_enabled": True,
        "wiki_enabled": True, "empty_repo": False, "namespace": {"id": 10, "name": "Hoshi", "path": "hoshi", "kind": "group", "full_path": "hoshi"}, "permissions": {"project_access": None, "group_access": {"access_level": 40}}, **more}
project(101, "planetarium", "Planetarium", "The night sky over your head, on a phone. Works without a connection.", 1284, 13, "~-9m", ["swift", "swiftui", "astronomy", "metal"])
project(102, "ephemeris", "Ephemeris", "Where everything in the sky is, and when. The API behind the app.", 342, 3, "~-47m", ["rust", "astronomy", "api"])
project(103, "star-catalog", "Star Catalog", "118 218 stars, packed and versioned.", 88, 1, "~-6h", ["data"])
project(104, "infrastructure", "Infrastructure", "Everything that runs, as code.", 12, 2, "~-1d", ["terraform"], visibility="private")
project(105, "website", "Website", "hoshi.example", 23, 0, "~-3d", ["astro"])

GROUPS = [GROUP]
def group(i, path, name, about="", parent=None, visibility="public"):
    GROUPS.append({"id": i, "name": name, "full_path": path, "full_name": (f"{parent['full_name']} / " if parent else "") + name, "description": about, "avatar_url": None, "web_url": f"{HOST}/groups/{path}", "visibility": visibility, "parent_id": parent and parent["id"]})
    return GROUPS[-1]
instruments = group(20, "hoshi/instruments", "Instruments", "Everything that turns, focuses and exposes", GROUP)
mounts = group(21, "hoshi/instruments/mounts", "Mounts", parent=instruments)
firmware = group(22, "hoshi/instruments/mounts/firmware", "Firmware", "What runs on the boards", mounts)
schools = group(24, "hoshi/outreach/schools", "Schools", "Astronomy for classes", outreach := group(23, "hoshi/outreach", "Outreach", parent=GROUP))
club = group(30, "night-sky-club", "Night Sky Club", "We meet when it is clear", visibility="private")
SORA = {"id": 1, "name": P(ME)["name"], "full_path": ME, "kind": "user"}
for i, (home, name, about, ago) in enumerate([(instruments, "Camera Driver", "Long exposures without a computer beside", "~-2d"), (mounts, "Mount Simulator", "A telescope that is only software", "~-3d"), (firmware, "Tracker", "Follows the sky, one step at a time", "~-3d"), (firmware, "Focuser", "", "~-5d"), (firmware, "Bootloader", "", "~-9d"),
                                              (schools, "Lesson Plans", "Ten evenings under the stars", "~-6d"), (schools, "Worksheets", "", "~-12d"), (club, "Meetups", "Where and when", "~-4d"), (club, "Newsletter", "", "~-8d"), (SORA, "Dotfiles", "", "~-11d"), (SORA, "Sketches", "Ideas that never made it", "~-20d")]):
    slug, inside = name.lower().replace(" ", "-"), home["full_path"]
    project(110 + i, slug, name, about, 3, 0, ago, path_with_namespace=f"{inside}/{slug}", name_with_namespace=f"{home['name']} / {name}", web_url=f"{HOST}/{inside}/{slug}", readme_url=None, http_url_to_repo=f"{HOST}/{inside}/{slug}.git", ssh_url_to_repo=f"git@gitlab.example:{inside}/{slug}.git",
            visibility="private" if home in (club, SORA) else "public", namespace={"id": home["id"], "name": home["name"], "path": inside.split("/")[-1], "kind": home.get("kind", "group"), "full_path": inside})

# ---- the code of the main merge request: real files, so the diffs are real too
SKY_OLD = '''import MetalKit
import simd

/// Draws the stars that are above the horizon.
final class SkyRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private var stars: [Star] = []
    private var buffer: MTLBuffer?

    init(device: MTLDevice) {
        self.device = device
        self.queue = device.makeCommandQueue()!
        super.init()
    }

    func load(_ catalog: StarCatalog) {
        stars = catalog.stars
        buffer = device.makeBuffer(bytes: stars, length: stars.count * MemoryLayout<Star>.stride)
    }

    func draw(in view: MTKView) {
        guard let buffer, let pass = view.currentRenderPassDescriptor else { return }
        let commands = queue.makeCommandBuffer()!
        let encoder = commands.makeRenderCommandEncoder(descriptor: pass)!
        encoder.setVertexBuffer(buffer, offset: 0, index: 0)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: stars.count)
        encoder.endEncoding()
        commands.present(view.currentDrawable!)
        commands.commit()
    }
}
'''
SKY_NEW = '''import MetalKit
import simd

/// Draws the stars that are above the horizon and bright enough to be seen at the current zoom.
final class SkyRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private var tiles: [SkyTile] = []
    private var limit: Float = 6.5

    init?(device: MTLDevice) {
        guard let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.queue = queue
        super.init()
    }

    /// Splits the catalog into tiles once, so a frame only touches the part of the sky that is on screen.
    func load(_ catalog: StarCatalog) {
        tiles = SkyTile.split(catalog.stars.sorted { $0.magnitude < $1.magnitude }, on: device)
    }

    func zoom(to degrees: Float) {
        limit = 6.5 + log2(60 / max(degrees, 1))
    }

    func draw(in view: MTKView) {
        guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let commands = queue.makeCommandBuffer(), let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        for tile in tiles where tile.isVisible(from: view.camera) {
            encoder.setVertexBuffer(tile.buffer, offset: 0, index: 0)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: tile.count(brighterThan: limit))
        }
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }
}
'''
TILE_NEW = '''import Metal

/// A square of the sky with its stars, the brightest first.
struct SkyTile {
    let bounds: SkyRect
    let buffer: MTLBuffer
    private let magnitudes: [Float]

    static let side = 15.0

    func isVisible(from camera: Camera) -> Bool {
        camera.frustum.intersects(bounds)
    }

    /// The stars are sorted, so the answer is a binary search and not a filter.
    func count(brighterThan limit: Float) -> Int {
        magnitudes.partitioningIndex { $0 > limit }
    }
}
'''
TEST_OLD = '''import Testing
@testable import Planetarium

@Suite struct RendererTests {
    @Test func loadsTheCatalog() throws {
        let renderer = SkyRenderer(device: .test)
        renderer.load(.small)
        #expect(renderer.starCount == 300)
    }
}
'''
TEST_NEW = '''import Testing
@testable import Planetarium

@Suite struct RendererTests {
    @Test func splitsTheCatalogIntoTiles() throws {
        let renderer = try #require(SkyRenderer(device: .test))
        renderer.load(.small)
        #expect(renderer.tileCount == 288)
    }

    @Test(arguments: [(60, 6.5), (30, 7.5), (15, 8.5)])
    func showsFainterStarsWhenZoomedIn(degrees: Float, limit: Float) throws {
        let renderer = try #require(SkyRenderer(device: .test))
        renderer.zoom(to: degrees)
        #expect(renderer.limit == limit)
    }
}
'''
CHANGE_OLD = "# Changelog\n\n## Unreleased\n\n- Constellation names in twelve languages.\n\n## 3.1.0\n\n- The Moon has phases.\n"
CHANGE_NEW = "# Changelog\n\n## Unreleased\n\n- Constellation names in twelve languages.\n- The sky is drawn in tiles: 118 000 stars at 120 frames a second.\n\n## 3.1.0\n\n- The Moon has phases.\n"
README = '''# Planetarium

The night sky over your head, on a phone. **Works without a connection.**

Point the phone at the sky and see what you are looking at: 118 218 stars, the planets where they really are, and the names people gave them.

> [!tip]
> On a dark night turn on *Red light* in the settings: your eyes keep their night vision.

## Building

```bash
git clone git@gitlab.example:hoshi/planetarium.git
cd planetarium
make catalog   # packs the stars, once
open Planetarium.xcodeproj
```

You need Xcode 27 and an iPhone with iOS 26.

| Part | What it does |
| --- | --- |
| `Sky` | draws the stars with Metal |
| `Catalog` | reads the packed star catalog |
| `Compass` | knows where the phone is pointed |

## Taking part

- [x] Constellations of twelve cultures
- [x] The Moon with its phases
- [ ] Satellites, see #31
- [ ] Deep sky objects

Start with something labelled ~"good first issue" and ask @sora when you are stuck.
'''
CI = '''stages: [build, test, deliver]

build:
  stage: build
  tags: [macos]
  script:
    - make catalog
    - xcodebuild build -scheme Planetarium

test:
  stage: test
  tags: [macos]
  script:
    - xcodebuild test -scheme Planetarium
  coverage: '/Coverage: (\\d+\\.\\d+)%/'

testflight:
  stage: deliver
  rules:
    - if: $CI_COMMIT_BRANCH == "main"
      when: manual
  script:
    - make deliver
'''
def patch(a, b):
    lines = list(difflib.unified_diff(a.splitlines(True), b.splitlines(True), n=3))[2:]
    return "".join(lines)
def diff(old, new, a, b, **k):
    d = {"old_path": old, "new_path": new, "diff": patch(a, b), "new_file": not a, "renamed_file": old != new, "deleted_file": not b, "generated_file": False, "too_large": False, "collapsed": False, **k}
    return d
DIFFS = [diff("Sources/Sky/SkyRenderer.swift", "Sources/Sky/SkyRenderer.swift", SKY_OLD, SKY_NEW), diff("Sources/Sky/SkyTile.swift", "Sources/Sky/SkyTile.swift", "", TILE_NEW),
         diff("Tests/RendererTests.swift", "Tests/RendererTests.swift", TEST_OLD, TEST_NEW), diff("CHANGELOG.md", "CHANGELOG.md", CHANGE_OLD, CHANGE_NEW)]
def line_of(text, piece): return next(i + 1 for i, l in enumerate(text.splitlines()) if piece in l)

BASE, HEAD, START = "4f1c2a90b7d3e8", "9b7e51d03c6f2a", "4f1c2a90b7d3e8"
SHA = lambda s: (s * 5)[:40]
REFS = {"base_sha": SHA(BASE), "head_sha": SHA(HEAD), "start_sha": SHA(START)}
FILES = {"README.md": README, ".gitlab-ci.yml": CI, "CHANGELOG.md": CHANGE_OLD, "Sources/Sky/SkyRenderer.swift": SKY_OLD, "Tests/RendererTests.swift": TEST_OLD,
         "Makefile": "catalog:\n\tswift run pack-catalog data/hipparcos.csv\n\ndeliver:\n\txcrun altool --upload-app\n", "LICENSE": "MIT License\n"}

mrs = []
def mr(path, iid, title, author, source, updated, *, state="opened", draft=False, reviewers=(), assignees=(), labels=(), pipeline="success", status="mergeable", approved=False, conflicts=False, notes=0, added=0, removed=0, description="", created="~-3d"):
    p = projects[path]
    mrs.append({"id": 5000 + iid + p["id"] * 10, "iid": iid, "project_id": p["id"], "title": title, "description": description, "state": state, "draft": draft, "created_at": created, "updated_at": updated,
        "merged_at": updated if state == "merged" else None, "author": P(author), "assignees": [P(a) for a in assignees], "reviewers": [P(r) for r in reviewers], "labels": L(*labels), "milestone": STONES["3.2 Tiles"] if iid == 214 else None,
        "source_branch": source, "target_branch": "main", "user_notes_count": notes, "has_conflicts": conflicts, "detailed_merge_status": status, "blocking_discussions_resolved": True, "merge_when_pipeline_succeeds": False,
        "squash": True, "force_remove_source_branch": True, "changes_count": str(len(DIFFS) if iid == 214 else 2), "sha": SHA(HEAD), "web_url": f"{HOST}/{path}/-/merge_requests/{iid}",
        "references": {"short": f"!{iid}", "relative": f"!{iid}", "full": f"{path}!{iid}"}, "head_pipeline": None if pipeline is None else {"id": 9000 + iid, "iid": iid, "project_id": p["id"], "status": pipeline, "ref": source, "sha": SHA(HEAD), "created_at": updated, "duration": 412.0},
        "diff_refs": REFS, "diverged_commits_count": 0, "rebase_in_progress": False, "merge_error": None, "user": {"can_merge": True}, "_approved": approved, "_added": added, "_removed": removed})
mr("hoshi/planetarium", 214, "Draw the sky in tiles", "mika", "sky-tiles", "~-9m", reviewers=["sora", "juno"], assignees=["mika"], labels=["type::feature", "sky map", "performance"], status="not_approved", notes=5, added=52, removed=17, created="~-26h",
   description='''Drawing all 118 218 stars every frame costs 14 ms on an iPhone 15. This splits the sky into **288 tiles** and draws only those in view.

| | before | after |
| --- | ---: | ---: |
| Frame, whole sky | 14.1 ms | 3.2 ms |
| Frame, zoomed in | 13.8 ms | 0.9 ms |

- [x] Split the catalog once, on load
- [x] Fainter stars appear while zooming in
- [ ] Try it on an iPad mini, it has the slowest GPU we support

Closes #87''')
mr("hoshi/ephemeris", 76, "Answer with Saturn's rings seen edge-on", "taro", "saturn-rings", "~-2h", reviewers=["sora"], labels=["type::bug"], pipeline="running", status="ci_still_running", notes=2, added=34, removed=8, created="~-5h", description="In 2025 the rings all but vanished and the API kept saying `0.42`. Fixes #12.")
mr("hoshi/planetarium", 211, "Larger text on the constellation card", "juno", "larger-text", "~-7h", reviewers=["sora", "ines"], labels=["accessibility"], approved=True, notes=3, added=21, removed=19, created="~-2d", description="The card now grows with Dynamic Type up to AX5.")
mr("hoshi/planetarium", 215, "Follow the space station across the sky", ME, "iss-pass", "~-38m", reviewers=["mika"], assignees=["sora"], labels=["type::feature", "sky map"], pipeline="failed", status="ci_must_pass", notes=1, added=318, removed=4, created="~-8h", description="Shows the next pass and draws its path. Part of #31.")
mr("hoshi/planetarium", 209, "Red light mode for the whole app", ME, "red-light", "~-1d", reviewers=["juno"], labels=["type::feature"], draft=True, status="draft_status", pipeline="success", added=140, removed=62, created="~-6d", description="So that your eyes keep their night vision.")
mr("hoshi/website", 41, "Screenshots of 3.1 on the front page", ME, "shots-3.1", "~-2d", reviewers=["juno"], conflicts=True, status="conflict", added=12, removed=12, created="~-9d")
mr("hoshi/planetarium", 208, "Names of constellations in twelve languages", "ines", "names", "~-2d", state="merged", labels=["type::feature"], status="not_open", added=1204, removed=40, created="~-11d")
mr("hoshi/planetarium", 201, "Try drawing with RealityKit", "mika", "realitykit", "~-14d", state="closed", status="not_open", added=890, removed=310, created="~-30d")

issues = []
def issue(path, iid, title, author, updated, *, state="opened", assignees=(), labels=(), due=None, notes=0, description="", confidential=False, created="~-6d", milestone=None, weight=None, kind="issue", spent=(0, 0), severity="UNKNOWN"):
    p, (planned, used) = projects[path], spent
    said = lambda s: None if not s else " ".join(f"{n}{u}" for n, u in [(s // 28800, "d"), (s % 28800 // 3600, "h"), (s % 3600 // 60, "m")] if n)
    issues.append({"id": 7000 + iid + p["id"] * 10, "iid": iid, "project_id": p["id"], "title": title, "description": description, "state": state, "created_at": created, "updated_at": updated, "closed_at": updated if state == "closed" else None, "author": P(author), "assignees": [P(a) for a in assignees], "labels": L(*labels),
        "milestone": STONES[milestone] if milestone else None, "due_date": due, "start_date": None, "user_notes_count": notes, "upvotes": 3, "confidential": confidential, "web_url": f"{HOST}/{path}/-/issues/{iid}", "references": {"short": f"#{iid}", "relative": f"#{iid}", "full": f"{path}#{iid}"}, "issue_type": kind, "severity": severity, "weight": weight,
        "subscribed": "sora" in (author, *assignees), "time_stats": {"time_estimate": planned, "total_time_spent": used, "human_time_estimate": said(planned), "human_total_time_spent": said(used)}})
issue("hoshi/planetarium", 31, "Show satellites and the space station", "ines", "~-3h", assignees=["sora"], labels=["type::feature", "sky map", "doing"], milestone="3.2 Tiles", weight=5, spent=(86400, 36000), notes=8, due="~d+9", created="~-40d", description="People keep asking what that bright moving thing is.\n\n- [x] Where the orbits come from\n- [x] Predict the next pass\n- [ ] Draw the path, see !215\n- [ ] Remind five minutes before")
issue("hoshi/planetarium", 92, "The compass drifts next to a magnetic case", "juno", "~-5h", assignees=["sora"], labels=["type::bug", "priority::high", "next"], weight=3, notes=4, due="~d-1", description="With a MagSafe wallet on, north is off by up to 20°.\n\nSteps:\n\n1. Put on the wallet\n2. Point at Polaris\n3. Watch it wander")
issue("hoshi/planetarium", 87, "The sky stutters on older phones", "ines", "~-1d", assignees=["mika"], labels=["performance", "sky map", "in review"], milestone="3.2 Tiles", weight=8, notes=11, description="Below 40 frames a second on an iPhone 15.")
issue("hoshi/ephemeris", 12, "Rings of Saturn are wrong in 2025", "sora", "~-6h", assignees=["taro"], labels=["type::bug"], notes=3)
issue("hoshi/ephemeris", 13, "Orbits are a day old for everybody", "ines", "~-25m", assignees=["taro"], labels=["type::bug"], kind="incident", severity="HIGH", notes=2, created="~-52m", description="The server with fresh orbits answers `503`. The app shows yesterday's ones and doesn't say so.")
issue("hoshi/planetarium", 95, "Explain what the colours of stars mean", "sora", "~-2d", assignees=["sora"], labels=["good first issue"], notes=0, description="A small card: blue is hot, red is cool.")

issue("hoshi/planetarium", 96, "Dim the map while eyes get used to the dark", "juno", "~-9h", assignees=["juno"], labels=["type::feature", "next"], milestone="3.2 Tiles", weight=2, notes=2, description="It takes twenty minutes, and one bright screen starts them over.")
issue("hoshi/planetarium", 97, "Say when the Moon is too bright for faint stars", "ines", "~-11h", assignees=["taro"], labels=["type::feature", "sky map", "doing"], weight=3, notes=1)
issue("hoshi/planetarium", 98, "A widget with tonight's planets", "sora", "~-1d", assignees=["mika"], labels=["type::feature", "next"], milestone="3.3 Satellites", weight=5, due="~d+30")
issue("hoshi/planetarium", 99, "VoiceOver reads the sky by directions", "juno", "~-1d", assignees=["juno", "ines"], labels=["accessibility", "in review"], milestone="Winter sky", weight=5, notes=6)
issue("hoshi/planetarium", 100, "Meteor showers in the calendar", "ines", "~-2d", labels=["type::feature"], milestone="3.3 Satellites", notes=3)
issue("hoshi/planetarium", 101, "Read observations from a CSV file", "taro", "~-3d", labels=["good first issue"])
issue("hoshi/planetarium", 102, "Old telescopes lose the connection after an hour", "ines", "~-4d", labels=["type::bug"], notes=2, confidential=True)
issue("hoshi/planetarium", 84, "Names of constellations overlap from far away", "juno", "~-2d", state="closed", assignees=["ines"], labels=["type::bug"], milestone="3.2 Tiles", weight=2, notes=5)
issue("hoshi/planetarium", 79, "The app forgets the chosen city", "taro", "~-6d", state="closed", assignees=["mika"], labels=["type::bug"], milestone="3.2 Tiles", weight=1, notes=2)
# parts of the first one
issue("hoshi/planetarium", 103, "Read fresh orbits from NORAD", "sora", "~-5d", state="closed", assignees=["mika"], kind="task")
issue("hoshi/planetarium", 104, "Draw the path across the sky", "sora", "~-9h", assignees=["mika"], kind="task")
issue("hoshi/planetarium", 105, "Predict passes without a connection", "sora", "~-1d", kind="task")
FAMILY = {"hoshi/planetarium#31": [103, 104, 105]}
LINKS = {"hoshi/planetarium#31": [("relates_to", 98), ("is_blocked_by", 87)], "hoshi/planetarium#87": [("blocks", 31)], "hoshi/planetarium#98": [("relates_to", 31)]}
LINKS = {k: [{"link": 900 + n * 10 + i, "type": t, "iid": iid} for i, (t, iid) in enumerate(v)] for n, (k, v) in enumerate(LINKS.items())}
CLOSING = {"hoshi/planetarium#31": [215], "hoshi/planetarium#87": [214]}
BOARDS = [{"id": 1, "name": "Development", "lists": [{"id": 11, "type": "backlog", "title": "Open"}, {"id": 12, "type": "label", "title": "next"}, {"id": 13, "type": "label", "title": "doing"}, {"id": 14, "type": "label", "title": "in review"}, {"id": 15, "type": "closed", "title": "Closed"}]},
          {"id": 2, "name": "Bugs", "lists": [{"id": 21, "type": "backlog", "title": "Open"}, {"id": 22, "type": "label", "title": "priority::high"}, {"id": 23, "type": "closed", "title": "Closed"}]}]

# ---- epics
epics = []
def epic(iid, title, author, updated, about="", labels=(), start=None, due=None, state="opened", parent=None, items=()):
    epics.append({"id": 400 + iid, "iid": iid, "group_id": 10, "parent_id": 400 + parent if parent else None, "parent_iid": parent, "title": title, "description": about, "state": state, "confidential": False, "author": P(author), "start_date": start, "due_date": due, "labels": L(*labels),
        "created_at": "~-50d", "updated_at": updated, "web_url": f"{HOST}/groups/hoshi/-/epics/{iid}", "references": {"short": f"&{iid}", "relative": f"&{iid}", "full": f"hoshi&{iid}"}, "color": "#1068BF", "_items": list(items)})
epic(3, "The whole sky at 120 frames a second", "mika", "~-9m", "Every phone since 2023 can do it, and the sky should be the *smoothest* thing on it.\n\nMeasured on the slowest device we support, over the Milky Way.", ["performance", "sky map"], "~d-30", "~d+12", items=[87, 96, 84])
epic(4, "Follow everything that moves", "sora", "~-3h", "Satellites, the space station, planets and comets.", ["type::feature"], "~d-10", "~d+60", items=[31, 98, 100])
epic(5, "Comets", "ines", "~-4d", "Two or three bright ones a year, and people hear of them from the news.", ["type::feature"], parent=4)
epic(6, "A sky for everybody", "juno", "~-1d", "Larger text, VoiceOver, red light, less motion.", ["accessibility"], "~d-40", "~d+66", items=[99])
epic(2, "The Moon", "ines", "~-32d", "", [], "~d-90", "~d-32", state="closed")

# ---- wikis and snippets
WIKI = [("home", "Home", """Everything about Planetarium that doesn't fit into its code.

- [How to look at the sky](guide/observing), for people who have never done it
- [Translating names](guide/translating) of constellations
- [The catalog's format](catalog), byte by byte

> [!note]
> Dates here are in UTC, and so are the tests.

## Who to ask

| About | Person |
| --- | --- |
| The renderer | @mika |
| The design | @juno |
| Builds and servers | @taro |
"""), ("guide/observing", "Observing", """Go where it is dark, and give your eyes **twenty minutes**.

1. Switch the app to red light.
2. Find the North Star: the compass can be wrong by a few degrees, the star can't.
3. Start with what is bright. Fainter stars come by themselves.

```swift
let limit = Star.nakedEye // 6.5 in a really dark place, 3 in a city
```

Back to [the first page](../home).
"""), ("guide/translating", "Translating", """Names live in `Names.xcstrings`, one row per constellation.

- [x] English, Japanese, Swahili
- [ ] Icelandic
- [ ] Yoruba
"""), ("catalog", "Catalog", """A star takes **16 bytes**, brightest first.

| Bytes | What |
| --- | --- |
| 0–3 | Right ascension, `Float` |
| 4–7 | Declination, `Float` |
| 8–11 | Magnitude, `Float` |
| 12–15 | Hipparcos number, `UInt32` |
""")]
WIKI.append(("triage", "Triage", """What the next release waits for. The list is alive: it is asked for every time the page opens.

```glql
title: Bugs that are open
fields: title, assignee, labels, updated
limit: 4
query: type = Issue AND state = opened AND label = ~"type::bug"
```

Whoever is free takes the first one.
"""))
WIKI = [{"slug": s_, "title": t, "format": "markdown", "content": c} for s_, t, c in WIKI]
def snippet(i, title, author, about, visibility, updated, files, project=None):
    where = f"{HOST}/hoshi/planetarium/-/snippets/{i}" if project else f"{HOST}/-/snippets/{i}"
    return {"id": i, "title": title, "description": about, "visibility": visibility, "author": P(author), "created_at": updated, "updated_at": updated, "project_id": 101 if project else None, "web_url": where, "file_name": files[0][0],
            "files": [{"path": n, "raw_url": f"{where}/raw/main/{n}"} for n, _ in files], "_texts": dict(files)}
SNIPPETS = [snippet(51, "How bright a star looks", ME, "Magnitudes go backwards and by a logarithm. This turns one into light.", "internal", "~-2d", [("Magnitude.swift", """import Foundation

/// A difference of five magnitudes is a hundred times the light.
func brightness(of magnitude: Double, against reference: Double = 0) -> Double {
    pow(100, (reference - magnitude) / 5)
}

print(brightness(of: 6.5)) // 0.0025 of Vega
""")]), snippet(52, "Pack the catalog by hand", ME, "When CI is down and you need the file **now**.", "private", "~-9d", [("pack.py", """import csv, struct, sys

rows = sorted(csv.DictReader(open(sys.argv[1])), key=lambda r: float(r["mag"]))
with open("stars.bin", "wb") as out:
    for r in rows:
        out.write(struct.pack("<fffI", float(r["ra"]), float(r["dec"]), float(r["mag"]), int(r["hip"])))
print(len(rows), "stars")
"""), ("run.sh", "curl -LO https://example.org/hipparcos.csv\npython3 pack.py hipparcos.csv\n")]),
    snippet(53, "Altitude and azimuth of a star", "mika", "The short version, good to a tenth of a degree.", "public", "~-5d", [("horizon.rs", """pub fn horizontal(ra: f64, dec: f64, lat: f64, sidereal: f64) -> (f64, f64) {
    let h = sidereal - ra;
    let alt = (dec.sin() * lat.sin() + dec.cos() * lat.cos() * h.cos()).asin();
    let az = (-h.sin()).atan2(dec.tan() * lat.cos() - lat.sin() * h.cos());
    (alt, az.rem_euclid(std::f64::consts::TAU))
}
""")], True)]

# ---- pipelines
def job(i, name, stage, status, mins=None, dur=None, allow=False):
    return {"id": i, "name": name, "stage": stage, "status": status, "allow_failure": allow, "started_at": None if mins is None else f"~-{mins}m", "duration": dur}
FLOWS = {}
def flow(i, path, iid, status, ref, title, user, created, dur, stages, source="merge_request_event"):
    FLOWS[i] = {"id": i, "project": path, "iid": iid, "status": status, "ref": ref, "sha": SHA(HEAD), "title": title, "user": user, "created_at": created, "duration": dur, "stages": stages, "source": source}
S = lambda name, status, *jobs: {"name": name, "status": status, "jobs": list(jobs)}
flow(9214, "hoshi/planetarium", 1841, "success", "refs/merge-requests/214/head", "Draw the sky in tiles", "mika", "~-9m", 412.0, [
    S("build", "success", job(601, "build", "build", "success", 9, 168.0)), S("test", "success", job(602, "test: iPhone", "test", "success", 6, 201.0), job(603, "test: iPad", "test", "success", 6, 214.0), job(604, "lint", "test", "success", 6, 12.0)),
    S("deliver", "manual", job(605, "testflight", "deliver", "manual"))])
flow(9215, "hoshi/planetarium", 1842, "failed", "refs/merge-requests/215/head", "Follow the space station across the sky", ME, "~-6m", 305.0, [
    S("build", "success", job(611, "build", "build", "success", 38, 171.0)), S("test", "failed", job(612, "test: iPhone", "test", "failed", 35, 134.0), job(613, "test: iPad", "test", "success", 35, 220.0), job(614, "lint", "test", "failed", 35, 11.0, True)),
    S("deliver", "skipped", job(615, "testflight", "deliver", "skipped"))])
flow(9076, "hoshi/ephemeris", 902, "running", "refs/merge-requests/76/head", "Answer with Saturn's rings seen edge-on", "taro", "~-3m", None, [
    S("check", "success", job(621, "clippy", "check", "success", 3, 34.0), job(622, "fmt", "check", "success", 3, 6.0)), S("test", "running", job(623, "test", "test", "running", 2), job(624, "bench", "test", "running", 2, None, True)),
    S("deploy", "created", job(625, "staging", "deploy", "created"))])
flow(9103, "hoshi/star-catalog", 77, "success", "main", "Rebuild from Hipparcos", "mika", "~-6h", 96.0, [S("pack", "success", job(631, "pack", "pack", "success", 360, 96.0))], "schedule")
flow(9104, "hoshi/infrastructure", 310, "success", "main", "Move the API to three regions", "taro", "~-1d", 731.0, [S("plan", "success", job(641, "plan", "plan", "success", 1440, 90.0)), S("apply", "success", job(642, "apply", "apply", "success", 1430, 600.0))], "push")
flow(9209, "hoshi/planetarium", 1830, "success", "red-light", "Red light on the settings screen", ME, "~-1d", 398.0, FLOWS[9214]["stages"], "push")

E_ = "\x1b"
def section(name, title, body, start, dur, collapsed=False):
    return f"{E_}[0Ksection_start:{start}:{name}{'[collapsed=true]' if collapsed else ''}\r{E_}[0K{E_}[36;1m{title}{E_}[0;m\n{body}{E_}[0Ksection_end:{start + dur}:{name}\r{E_}[0K\n"
LOG_FAIL = "".join([
    f"{E_}[0KRunning with gitlab-runner 19.7.0{E_}[0;m\n{E_}[0K  on mac-mini-2 (Apple M4){E_}[0;m\n",
    section("prepare_script", "Preparing environment", "Running on mac-mini-2...\n", 1766700000, 2, True),
    section("get_sources", "Getting source from Git repository", f"{E_}[32;1mFetching changes with git depth set to 20...{E_}[0;m\nChecking out 9b7e51d0 as detached HEAD (ref is refs/merge-requests/215/head)...\n", 1766700002, 4, True),
    section("step_script", "Executing \"step_script\" stage of the job script", "".join([
        f"{E_}[32;1m$ xcodebuild test -scheme Planetarium -destination 'name=iPhone 17'{E_}[0;m\n", "Testing started\n",
        *[f"{E_}[32m✔{E_}[0m {n} ({t} seconds)\n" for n, t in [("CatalogTests.readsEveryStar()", "0.412"), ("CatalogTests.keepsTheBrightestFirst()", "0.038"), ("CompassTests.pointsNorth()", "0.004"), ("MoonTests.phasesOf2026()", "0.021"), ("RendererTests.splitsTheCatalogIntoTiles()", "0.187")]],
        f"{E_}[31m✘{E_}[0m StationTests.predictsTheNextPass() recorded an issue at StationTests.swift:42:9\n", f"{E_}[31;1merror: Expectation failed: (pass.start → 21:14:08) == (expected → 21:14:07){E_}[0m\n",
        "    The pass begins a second late: the leap second of the epoch is counted twice.\n", f"{E_}[32m✔{E_}[0m StationTests.drawsThePath() (0.009 seconds)\n", "Test run with 41 tests in 9 suites failed after 131.6 seconds with 1 issue.\n", f"{E_}[33mCoverage: 81.4%{E_}[0m\n"]), 1766700006, 132),
    f"{E_}[31;1mERROR: Job failed: exit status 65{E_}[0;m\n"])
LOG_OK = f"{E_}[0KRunning with gitlab-runner 19.7.0{E_}[0;m\n" + section("step_script", "Executing \"step_script\" stage of the job script", f"{E_}[32;1m$ make{E_}[0;m\n" + "".join(f"[{i}/24] Compiling Sky {n}\n" for i, n in enumerate(["Star.swift", "SkyTile.swift", "SkyRenderer.swift", "Camera.swift", "Compass.swift", "Moon.swift"], 1)) + "Build complete! (42.10s)\n", 1766700006, 44) + f"{E_}[32;1mJob succeeded{E_}[0;m\n"

# ---- talk
note_id = [30000]
def note(author, body, ago, system=False, **more):
    note_id[0] += 1
    return {"id": note_id[0], "body": body, "author": P(author), "created_at": ago, "updated_at": ago, "system": system, "resolvable": False, "resolved": None, **more}
def thread(i, *notes, single=False): return {"id": f"d{i}", "individual_note": single, "notes": list(notes)}
def at(path, text, piece): return {"base_sha": REFS["base_sha"], "start_sha": REFS["start_sha"], "head_sha": REFS["head_sha"], "old_path": path, "new_path": path, "position_type": "text", "old_line": None, "new_line": line_of(text, piece)}
sky = "Sources/Sky/SkyRenderer.swift"
TALK = {"hoshi/planetarium!214": [
    thread(1, note("mika", "added 3 commits", "~-26h", True), single=True),
    thread(2, note("mika", "requested review from @sora and @juno", "~-25h", True), single=True),
    thread(3, note("juno", "I tried it on my old phone and it *glides*. Panning over the Milky Way used to be a slideshow :sparkles:", "~-4h"), single=True),
    thread(4, note("sora", "Sorting on every load is 60 ms on the main thread. The catalog could come sorted from `pack-catalog`.", "~-3h", resolvable=True, resolved=False, position=at(sky, SKY_NEW, "tiles = SkyTile.split")),
              note("mika", "Good point, I'll move it to hoshi/star-catalog and drop the sort here.", "~-2h", resolvable=True, resolved=False)),
    thread(5, note("sora", "A name for this number?\n\n```suggestion:-0+0\n        limit = Star.nakedEye + log2(60 / max(degrees, 1))\n```", "~-3h", resolvable=True, resolved=False, position=at(sky, SKY_NEW, "limit = 6.5 + log2"),
                   suggestions=[{"id": 1, "from_line": 27, "to_line": 27, "appliable": True, "applied": False, "from_content": "        limit = 6.5 + log2(60 / max(degrees, 1))\n", "to_content": "        limit = Star.nakedEye + log2(60 / max(degrees, 1))\n"}])),
    thread(6, note("juno", "Should the test say why 288?", "~-5h", resolvable=True, resolved=True), note("mika", "360 / 15 × 180 / 15. Added to the doc comment.", "~-4h", resolvable=True, resolved=True))],
  "hoshi/planetarium!215": [thread(7, note("mika", "The path looks wonderful. The test is off by one second, I think the leap second is counted twice.", "~-30m"), single=True)],
  "hoshi/planetarium#31": [thread(8, note("ines", "NORAD publishes fresh orbits every day, and they are free to use.", "~-8d"), single=True), thread(9, note("sora", "Then a pass can be predicted on the phone, without our server. I'll try it in !215.", "~-3d"), note("taro", "Even better: nothing for me to run :smile:", "~-3d"))],
  "hoshi&4": [thread(11, note("taro", "NASA has a list of comets with an address that doesn't change. I'll ask if we may use it.", "~-2d"), single=True)],
  "hoshi/planetarium#92": [thread(10, note("taro", "iOS tells how sure the compass is. We could ask to take the case off when it isn't.", "~-6h"), single=True)]}

commits = [{"id": SHA(h), "short_id": h[:8], "title": t, "message": t + "\n" + (b and "\n" + b), "author_name": P(a)["name"], "author_email": f"{a}@hoshi.example", "authored_date": d, "created_at": d, "web_url": f"{HOST}/hoshi/planetarium/-/commit/{SHA(h)}", "parent_ids": [SHA(BASE)], "stats": {"additions": 52, "deletions": 17, "total": 69}}
    for h, t, a, d, b in [("9b7e51d03c6f2a", "draw only the tiles in view", "mika", "~-9m", "A frame of the whole sky goes from 14 ms to 3."), ("c03aa1f94e7b52", "split the catalog into tiles", "mika", "~-5h", ""), ("71d9e0b85a2c46", "test the zoom limit", "mika", "~-25h", ""), ("4f1c2a90b7d3e8", "names of constellations in twelve languages", "ines", "~-2d", ""), ("e88b0d6c91f3a7", "the moon has phases", "sora", "~-9d", "")]]

def todo(i, action, author, target, ttype, body, ago):
    path = target["references"]["full"].split("!")[0].split("#")[0]
    return {"id": i, "action_name": action, "target_type": ttype, "target_url": target["web_url"], "body": body, "state": "pending", "created_at": ago, "author": P(author), "project": {"id": projects[path]["id"], "name": projects[path]["name"], "path_with_namespace": path}, "target": {k: target[k] for k in ("iid", "title", "state", "references")}}
find = lambda items, path, iid: next(x for x in items if x["references"]["full"] in (f"{path}!{iid}", f"{path}#{iid}"))
M, I = lambda i, p="hoshi/planetarium": find(mrs, p, i), lambda i, p="hoshi/planetarium": find(issues, p, i)
TODOS = [todo(1, "review_requested", "mika", M(214), "MergeRequest", "Draw the sky in tiles", "~-25m"), todo(2, "build_failed", ME, M(215), "MergeRequest", "Follow the space station across the sky", "~-35m"),
         todo(3, "directly_addressed", "mika", M(215), "MergeRequest", "@sora the path looks wonderful. The test is off by one second.", "~-30m"), todo(4, "review_requested", "taro", M(76, "hoshi/ephemeris"), "MergeRequest", "", "~-2h"),
         todo(5, "assigned", "juno", I(92), "Issue", "The compass drifts next to a magnetic case", "~-5h"), todo(6, "mentioned", "ines", I(31), "Issue", "NORAD publishes fresh orbits every day, @sora", "~-8h"), todo(7, "unmergeable", ME, M(41, "hoshi/website"), "MergeRequest", "", "~-2d")]
def event(i, action, ago, ttype=None, title=None, iid=None, push=None, pid=101):
    return {"id": i, "project_id": pid, "action_name": action, "target_type": ttype, "target_title": title, "target_iid": iid, "created_at": ago, "author": P(ME), "push_data": push}
EVENTS = [event(1, "pushed to", "~-38m", push={"commit_count": 2, "ref_type": "branch", "ref": "iss-pass", "commit_title": "predict the next pass", "commit_to": SHA(HEAD)}), event(2, "commented on", "~-3h", "MergeRequest", "Draw the sky in tiles", 214), event(3, "opened", "~-8h", "MergeRequest", "Follow the space station across the sky", 215),
          event(4, "approved", "~-9h", "MergeRequest", "Larger text on the constellation card", 211), event(5, "accepted", "~-2d", "MergeRequest", "Names of constellations in twelve languages", 208), event(6, "opened", "~-2d", "Issue", "Explain what the colours of stars mean", 95)]

def tree(path):
    seen, out = set(), []
    for f in sorted(FILES):
        if not f.startswith(path + "/" if path else ""): continue
        rest = f[len(path) + 1 if path else 0:]
        head = rest.split("/")[0]
        if head in seen: continue
        seen.add(head)
        full = f"{path}/{head}" if path else head
        out.append({"id": full, "name": head, "type": "tree" if "/" in rest else "blob", "path": full, "mode": "100644"})
    return out
branches = [{"name": n, "merged": m, "protected": p, "default": p, "can_push": True, "commit": commits[c]} for n, m, p, c in [("main", False, True, 3), ("sky-tiles", False, False, 0), ("iss-pass", False, False, 1), ("red-light", False, False, 2), ("names", True, False, 3)]]

# What projects give out and how they are set up. `_in` says whose a thing is; without it, the planetarium's.
def job(i, name, sha, status="success"):
    return {"id": i, "name": name, "stage": "deploy", "status": status, "ref": "main", "commit": next(c for c in commits if c["id"] == sha) if sha else None, "web_url": f"{HOST}/hoshi/planetarium/-/jobs/{i}", "user": P("taro")}
def deployment(i, env, env_id, ref, sha, who, ago, status="success", tag=False):
    return {"id": 700 + i, "iid": i, "ref": ref, "tag": tag, "sha": sha, "status": status, "created_at": ago, "updated_at": ago, "user": P(who), "environment": {"id": env_id, "name": env}, "deployable": job(800 + i, f"deploy: {env.split('/')[0]}", sha, "running" if status == "running" else status)}
C = [c["id"] for c in commits]
def environment(i, name, tier, url, state="available", stops=None, about=None):
    return {"id": i, "name": name, "slug": name.replace("/", "-"), "tier": tier, "external_url": url, "state": state, "auto_stop_at": stops, "description": about, "created_at": "~-200d", "updated_at": "~-1d"}
def release(tag, name, text, ago, who, sha, links=(), **more):
    page = f"{HOST}/hoshi/planetarium/-"
    return {"tag_name": tag, "name": name, "description": text, "created_at": ago, "released_at": ago, "upcoming_release": False, "author": P(who), "commit": next(c for c in commits if c["id"] == sha), "milestones": [],
            "assets": {"count": 2 + len(links), "sources": [{"format": f, "url": f"{page}/archive/{tag}/planetarium-{tag}.{f}"} for f in ("zip", "tar.gz")],
                       "links": [{"id": 100 * (i + 1) + len(tag), "name": n, "url": u, "direct_asset_url": f"{page}/releases/{tag}/downloads/{n}", "link_type": k} for i, (n, u, k) in enumerate(links)]}, **more}
def variable(key, value, scope="*", about=None, masked=False, protected=False, hidden=False, file=False, **more):
    return {"key": key, "value": None if hidden else value, "variable_type": "file" if file else "env_var", "environment_scope": scope, "description": about, "masked": masked, "protected": protected, "hidden": hidden, "raw": False, **more}
def runner(i, about, kind, status="online", busy=False, tags=(), paused=False, **more):
    return {"id": i, "description": about, "name": "gitlab-runner", "paused": paused, "active": not paused, "is_shared": kind == "instance_type", "runner_type": kind, "online": status == "online", "status": status, "job_execution_status": "active" if busy else "idle",
            "created_at": "~-300d", "contacted_at": "~-1m" if status == "online" else "~-9d", "tag_list": list(tags), "run_untagged": not tags, "locked": kind == "project_type", "maximum_timeout": 3600, "access_level": "not_protected", "version": "19.7.0", "platform": "darwin" if "mac" in about.lower() else "linux", "architecture": "arm64",
            "maintenance_note": None, "projects": [{"id": 101, "name": "Planetarium", "path_with_namespace": "hoshi/planetarium"}] if kind == "project_type" else [], **more}
def guard(i, name, push, merge, force=False):
    words = {0: "No one", 30: "Developers + Maintainers", 40: "Maintainers"}
    step = lambda n, v: [{"id": n, "access_level": v, "access_level_description": words[v], "user_id": None, "group_id": None, "deploy_key_id": None}]
    return {"id": i, "name": name, "push_access_levels": step(i * 10, push), "merge_access_levels": step(i * 10 + 1, merge), "allow_force_push": force, "code_owner_approval_required": False, "inherited": False}
def hook(i, url, name, events, broken=False, **more):
    return {"id": i, "url": url, "name": name, "description": "", "enable_ssl_verification": True, "push_events_branch_filter": "", "alert_status": "temporarily_disabled" if broken else "executable", "disabled_until": "~3h" if broken else None, "token_present": True, "created_at": "~-120d", **{e: True for e in events}, **more}
def delivery(i, trigger, status, ago, took, data, answer="ok"):
    return {"id": i, "url": "https://chat.example/hooks/sky", "trigger": trigger, "request_headers": {"Content-Type": "application/json", "X-Gitlab-Event": trigger.removesuffix("s").replace("_", " ").title()}, "request_data": data, "response_headers": {"Content-Type": "text/plain"}, "response_body": answer, "response_status": status, "execution_duration": took, "created_at": ago}
def image(i, name, tags, ago):
    path = "hoshi/planetarium" + (f"/{name}" if name else "")
    return {"id": i, "name": name, "path": path, "project_id": 101, "location": f"registry.gitlab.example/{path}", "created_at": ago, "tags_count": tags, "status": None}
def image_tag(repo, name, ago, size, digest):
    path = "hoshi/planetarium" + ("/tiles" if repo == 1 else "")
    return {"_repo": repo, "name": name, "path": f"{path}:{name}", "location": f"registry.gitlab.example/{path}:{name}", "revision": digest * 8, "short_revision": digest, "digest": "sha256:" + digest * 8, "created_at": ago, "total_size": size}
def package(i, name, version, kind, ago, who="taro", tags=(), **more):
    return {"id": i, "name": name, "version": version, "package_type": kind, "status": "default", "created_at": ago, "last_downloaded_at": "~-2h", "project_id": 101, "project_path": "hoshi/planetarium", "tags": [{"name": t} for t in tags], "pipeline": None, **more}
def package_file(i, of, name, size, ago):
    return {"_package": of, "id": i, "package_id": of, "file_name": name, "size": size, "created_at": ago, "file_sha256": SHA(name.encode().hex().ljust(8, "0")[:8])}
def flag(name, about, active, strategies):
    return {"name": name, "description": about, "active": active, "version": "new_version_flag", "created_at": "~-60d", "updated_at": "~-2d", "strategies": [{"id": 10 * len(name) + i, "name": k, "parameters": p, "scopes": [{"id": 1, "environment_scope": s} for s in scopes], "user_list": None} for i, (k, p, scopes) in enumerate(strategies)]}

SETUP = {
    "releases": [
        release("v3.1.2", "3.1.2", "### Fixed\n\n- The compass no longer drifts after a call\n- The moon rises on time south of the equator\n\nThanks to @juno for the recordings.", "~-6d", "sora", C[2], [("Planetarium-3.1.2.ipa", "https://gitlab.example/api/v4/projects/101/packages/generic/planetarium/3.1.2/Planetarium-3.1.2.ipa", "package"), ("How to install", "https://hoshi.example/install", "runbook")]),
        release("v3.1.1", "3.1.1", "- Phases are right again in the Southern Hemisphere", "~-20d", "taro", C[1]),
        release("v3.1.0", "Moon", "## The moon\n\nPhases, craters and the terminator, drawn from a real map of heights.\n\n- Craters have names\n- The terminator moves as you watch\n- A quiet mode for the red light", "~-32d", "sora", C[1], [("Planetarium-3.1.0.ipa", "https://gitlab.example/api/v4/projects/101/packages/generic/planetarium/3.1.0/Planetarium-3.1.0.ipa", "package")]),
        release("v3.2.0", "Tiles", "The sky in tiles.", "~12d", "sora", C[0], upcoming_release=True)],
    "environments": [environment(31, "production", "production", "https://sky.hoshi.example", about="What everybody sees"), environment(32, "staging", "staging", "https://staging.hoshi.example"),
                     environment(33, "review/sky-tiles", "development", "https://sky-tiles.review.hoshi.example", stops="~20h"), environment(34, "review/iss-pass", "development", "https://iss-pass.review.hoshi.example", stops="~44h"),
                     environment(35, "review/moon-phase", "development", None, state="stopped"), environment(36, "docs", "other", "https://docs.hoshi.example")],
    "deployments": [deployment(48, "production", 31, "v3.1.2", C[2], "sora", "~-6d", tag=True), deployment(41, "production", 31, "v3.1.1", C[1], "taro", "~-20d", tag=True), deployment(39, "production", 31, "main", C[0], "taro", "~-21d", status="failed"), deployment(33, "production", 31, "v3.1.0", C[1], "sora", "~-32d", tag=True),
                    deployment(52, "staging", 32, "main", C[0], "mika", "~-40m"), deployment(51, "staging", 32, "main", C[1], "mika", "~-9h"), deployment(50, "staging", 32, "main", C[2], "sora", "~-2d"),
                    deployment(53, "review/sky-tiles", 33, "sky-tiles", C[0], "sora", "~-9m"), deployment(47, "review/iss-pass", 34, "iss-pass", C[1], "juno", "~-1d"), deployment(20, "review/moon-phase", 35, "moon-phase", C[1], "juno", "~-33d"), deployment(44, "docs", 36, "main", C[2], "ines", "~-3d")],
    "packages": [package(61, "planetarium", "3.1.2", "generic", "~-6d"), package(62, "@hoshi/sky-math", "2.4.0", "npm", "~-9d", tags=["latest"]), package(63, "example.hoshi.ephemeris", "1.8.3", "maven", "~-15d"), package(64, "star-catalog", "2026.12", "pypi", "~-18d"), package(65, "planetarium", "3.1.0", "generic", "~-32d")],
    "package_files": [package_file(1, 61, "Planetarium-3.1.2.ipa", 18_340_112, "~-6d"), package_file(2, 61, "Planetarium-3.1.2.dSYM.zip", 42_004_881, "~-6d"), package_file(3, 62, "sky-math-2.4.0.tgz", 48_210, "~-9d"), package_file(4, 63, "ephemeris-1.8.3.jar", 912_004, "~-15d"), package_file(5, 63, "ephemeris-1.8.3.pom", 2_104, "~-15d"),
                      package_file(6, 64, "star_catalog-2026.12-py3-none-any.whl", 7_204_118, "~-18d"), package_file(7, 65, "Planetarium-3.1.0.ipa", 18_102_400, "~-32d")],
    "images": [image(1, "tiles", 4, "~-240d"), image(2, "", 2, "~-300d")],
    "image_tags": [image_tag(1, "latest", "~-40m", 84_120_330, "9b7e51d0"), image_tag(1, "3.2.0-beta.4", "~-40m", 84_120_330, "9b7e51d0"), image_tag(1, "3.1.2", "~-6d", 82_004_112, "4c1f02ab"), image_tag(1, "3.1.1", "~-20d", 81_950_020, "77aa10fe"), image_tag(2, "latest", "~-2d", 41_200_500, "e01c9d3b"), image_tag(2, "main", "~-2d", 41_200_500, "e01c9d3b")],
    "members": [{"user": "sora", "level": 40, "from": "hoshi"}, {"user": "mika", "level": 50, "from": "hoshi"}, {"user": "taro", "level": 40}, {"user": "juno", "level": 30}, {"user": "ines", "level": 20, "expires": "~d+40"}],
    "invitations": [{"invite_email": "noor@observatory.example", "access_level": 30, "created_at": "~-2d", "expires_at": None, "created_by_name": "Sora Lindqvist"}],
    "askers": [{"id": 41, "username": "pavel", "name": "Pavel Aldrin", "avatar_url": None, "requested_at": "~-5h"}],
    "variables": [variable("APP_STORE_KEY", "", hidden=True, masked=True, protected=True, about="Signs what goes to the store"), variable("SKY_API", "https://api.hoshi.example", "production", about="Where the app asks for tiles"), variable("SKY_API", "https://staging-api.hoshi.example", "staging"),
                  variable("GOOGLE_MAP_TILES", "tls-41c0a7f2", masked=True), variable("EXPORT_OPTIONS", "<plist version=\"1.0\">\n<dict/>\n</plist>", file=True), variable("SENTRY_DSN", "https://sentry.hoshi.example/4", _in="hoshi", about="One for all of Hoshi")],
    "schedules": [{"id": 5, "description": "Nightly build", "ref": "refs/heads/main", "cron": "0 3 * * *", "cron_timezone": "Atlantic/Reykjavik", "next_run_at": "~7h", "active": True, "owner": P("sora"), "last_pipeline": {"id": 9103, "iid": 1835, "status": "success", "ref": "main", "sha": C[1]}, "variables": [{"key": "DEEP", "value": "yes", "variable_type": "env_var", "raw": False}]},
                  {"id": 6, "description": "Fresh star catalog", "ref": "refs/heads/main", "cron": "30 6 * * 1", "cron_timezone": "UTC", "next_run_at": "~3d", "active": True, "owner": P("taro"), "last_pipeline": {"id": 9076, "iid": 1830, "status": "failed", "ref": "main", "sha": C[2]}, "variables": []},
                  {"id": 7, "description": "Screens of every device", "ref": "refs/heads/red-light", "cron": "0 0 1 * *", "cron_timezone": "UTC", "next_run_at": "~20d", "active": False, "owner": P("juno"), "last_pipeline": None, "variables": []}],
    "triggers": [{"id": 3, "token": "glptt-41c0a7f29d3b", "description": "The site, when its texts change", "last_used": "~-3d", "expires_at": None, "owner": P("sora")}, {"id": 4, "token": "glptt-77aa", "description": "Star catalog", "last_used": None, "expires_at": None, "owner": P("taro")}],
    "runners": [runner(11, "Mac mini in the dome", "project_type", busy=True, tags=["macos", "xcode"]), runner(12, "Old Mac Pro", "project_type", status="offline", tags=["macos"]), runner(13, "hoshi-linux-1", "group_type", tags=["docker"], _in="*"), runner(14, "shared-linux", "instance_type", _in="*")],
    "protected_branches": [guard(1, "main", 40, 40), guard(2, "release/*", 0, 40), guard(3, "sky-*", 30, 30, True)],
    "protected_tags": [{"name": "v*", "create_access_levels": [{"id": 1, "access_level": 40, "access_level_description": "Maintainers"}]}],
    "hooks": [hook(21, "https://chat.example/hooks/sky", "Team chat", ["merge_requests_events", "pipeline_events", "note_events", "releases_events"]), hook(22, "https://dome.hoshi.example/gitlab", "Screen in the dome", ["pipeline_events", "deployment_events"], broken=True)],
    "deliveries": [delivery(901, "pipeline_hooks", "200", "~-9m", 0.21, {"object_kind": "pipeline", "object_attributes": {"id": 9214, "status": "success", "ref": "main"}}), delivery(900, "note_hooks", "200", "~-2h", 0.18, {"object_kind": "note", "user": {"username": "juno"}}), delivery(899, "merge_request_hooks", "502", "~-5h", 10.0, {"object_kind": "merge_request", "object_attributes": {"iid": 214, "action": "open"}}, "Bad Gateway")],
    "deploy_keys": [{"id": 51, "title": "Mac mini in the dome", "key": "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDemoDemoDemoDemoDemoDemoDemoDemoDemoDemoDemo dome", "fingerprint_sha256": "SHA256:4c1f02ab77aa10fe9b7e51d0e01c9d3b", "created_at": "~-200d", "expires_at": None, "can_push": True}, {"id": 52, "title": "Site builder", "key": "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDemoDemoDemoDemoDemoDemoDemoDemoDemoDemoSite site", "fingerprint_sha256": "SHA256:77aa10fe9b7e51d0e01c9d3b4c1f02ab", "created_at": "~-90d", "expires_at": None, "can_push": False}],
    "deploy_tokens": [{"id": 71, "name": "Cluster pulls images", "username": "gitlab+deploy-token-71", "expires_at": None, "scopes": ["read_registry"], "revoked": False, "expired": False}],
    "access_tokens": [{"id": 81, "name": "Release bot", "scopes": ["api"], "access_level": 40, "active": True, "revoked": False, "created_at": "~-40d", "last_used_at": "~-6d", "expires_at": "~d+20"}],
    "flags": [flag("new_sky_tiles", "The sky drawn in tiles", True, [("flexibleRollout", {"rollout": "35", "stickiness": "default", "groupId": "default"}, ["production"]), ("default", {}, ["staging"])]), flag("satellites", "The station and its passes", False, [("userWithId", {"userIds": "sora,juno"}, ["*"])]), flag("red_light", "Night colours for observers", True, [("default", {}, ["*"])])],
    "states": [{"id": 1, "name": "dome", "locked_at": None, "locked_by": None, "updated_at": "~-6d", "serial": 41}, {"id": 2, "name": "staging", "locked_at": "~-25m", "locked_by": "taro", "updated_at": "~-25m", "serial": 118}],
    "pages": {"url": "https://hoshi.gitlab-pages.example/planetarium", "is_unique_domain_enabled": False, "force_https": True, "primary_domain": None, "deployments": [{"created_at": "~-3d", "url": "https://hoshi.gitlab-pages.example/planetarium", "path_prefix": None, "root_directory": "public"}]},
    "domains": [{"domain": "docs.hoshi.example", "url": "https://docs.hoshi.example", "verified": True, "auto_ssl_enabled": True}],
    # over what a project's answer has anyway
    "project": {**{f"{k}_access_level": v for k, v in {"issues": "enabled", "repository": "enabled", "merge_requests": "enabled", "forking": "enabled", "builds": "enabled", "wiki": "enabled", "snippets": "enabled", "pages": "enabled", "container_registry": "enabled", "package_registry": "enabled", "releases": "enabled", "environments": "enabled", "feature_flags": "enabled", "infrastructure": "enabled", "monitor": "private", "analytics": "enabled", "requirements": "disabled", "security_and_compliance": "private"}.items()},
                "packages_enabled": True, "container_registry_enabled": True, "merge_method": "merge", "squash_option": "default_off", "remove_source_branch_after_merge": True, "only_allow_merge_if_pipeline_succeeds": True, "allow_merge_on_skipped_pipeline": False, "only_allow_merge_if_all_discussions_are_resolved": True, "printing_merge_request_link_enabled": True,
                "resolve_outdated_diff_discussions": False, "shared_runners_enabled": True, "group_runners_enabled": True, "ci_config_path": "", "build_timeout": 3600, "ci_default_git_depth": 20, "auto_cancel_pending_pipelines": "enabled", "auto_devops_enabled": False, "keep_latest_artifact": True, "public_jobs": True, "request_access_enabled": True, "lfs_enabled": True, "autoclose_referenced_issues": True, "emails_enabled": True, "ci_job_token_scope_enabled": False, "shared_with_groups": []},
    "group": {"request_access_enabled": True, "share_with_group_lock": False, "lfs_enabled": True, "emails_enabled": True, "mentions_disabled": False, "require_two_factor_authentication": False, "project_creation_level": "developer", "subgroup_creation_level": "maintainer", "default_branch": "main", "shared_runners_setting": "enabled", "auto_devops_enabled": None, "shared_with_groups": [], "path": "hoshi", "marked_for_deletion_on": None},
}

def happening(i, note, at, who="gitlab-bot", editable=True): return {"id": f"gid://gitlab/IncidentManagement::TimelineEvent/{i}", "_issue": 7000 + 13 + projects["hoshi/ephemeris"]["id"] * 10, "note": note, "occurredAt": at, "editable": editable, "author": {"name": people[who]["name"] if who in people else "GitLab"}}
HAPPENINGS = [happening(1, "**ines** created the incident", "~-52m", "ines", False), happening(2, "The server with orbits started to answer `503`", "~-49m", "ines"), happening(3, "**taro** changed the severity to **High**", "~-40m", "taro", False), happening(4, "Switched to the spare server, half of the answers are fresh", "~-25m", "taro")]
# ---- what scanners have found, in how good a state the instance is, and who has an account
def weakness(i, title, severity, kind, ago, file=None, line=None, state="DETECTED", about="", solution=None, ids=(), project="hoshi/ephemeris", package=None, image=None, scanner="Semgrep", **more):
    spot = {"file": file, "startLine": str(line) if line else None, "image": image, "operatingSystem": "debian:12" if image else None, "dependency": {"package": {"name": package[0]}, "version": package[1]} if package else None}
    return {"id": i, "title": title, "severity": severity, "state": state, "kind": kind, "detected": ago, "location": spot, "project": project, "about": about, "solution": solution, "scanner": scanner,
            "identifiers": [{"name": n, "url": u} for n, u in ids], "links": [], "gone": False, "reason": None, "comment": None, "issues": [], **more}
CWE = lambda n: (f"CWE-{n}", f"https://cwe.mitre.org/data/definitions/{n}.html")
WEAK = [
    weakness(71, "An orbit's name goes into a query as it is", "CRITICAL", "SAST", "~-3h", "src/orbits/search.rs", 42, ids=[CWE(89), ("OWASP A03:2021", "https://owasp.org/Top10/A03_2021-Injection/")],
             about="The word a person types is put right into the text of an SQL query. Somebody who writes `'; drop table orbits; --` changes the query itself.\n\n```rust\nlet sql = format!(\"select * from orbits where name like '%{}%'\", word);\n```", solution="Pass the word as a parameter: `sqlx::query(\"… where name like $1\").bind(format!(\"%{word}%\"))`."),
    weakness(72, "Memory is read after it is freed in the TLS handshake", "HIGH", "DEPENDENCY_SCANNING", "~-1d", "Cargo.lock", ids=[CWE(416)], package=("ring-tls", "0.21.4"), scanner="Trivy", about="A server that answers in an unusual order makes the client read memory that is no longer its own.", solution="Upgrade ring-tls to 0.21.7 or later."),
    weakness(73, "A key of the map service in the code", "HIGH", "SECRET_DETECTION", "~-2d", "Sources/App/Keys.swift", 7, project="hoshi/planetarium", scanner="Gitleaks", about="A key that looks like one of a map service was committed. Whoever reads the repository can use it.", solution="Revoke the key, make a new one and keep it in a CI/CD variable."),
    weakness(74, "An old zlib in the image", "MEDIUM", "CONTAINER_SCANNING", "~-4d", image="registry.gitlab.example/hoshi/ephemeris:latest", package=("zlib1g", "1:1.2.13"), scanner="Trivy", ids=[CWE(190)], about="A very long file name makes the size of a buffer overflow.", solution="Upgrade zlib1g to 1:1.2.13.dfsg-2."),
    weakness(75, "The answer lets any site read it", "MEDIUM", "SAST", "~-6d", "src/http/cors.rs", 18, state="CONFIRMED", ids=[CWE(942)], about="`Access-Control-Allow-Origin: *` goes with an answer that has a person's places in it.", issues=[["hoshi/ephemeris", 12]]),
    weakness(76, "A weak random number for a file's name", "LOW", "SAST", "~-9d", "Sources/Sky/Cache.swift", 63, project="hoshi/planetarium", ids=[CWE(338)], about="The name can be guessed. For a cache of tiles that is harmless."),
    weakness(77, "No limit on the size of an upload", "MEDIUM", "SAST", "~-20d", "src/http/upload.rs", 31, state="RESOLVED", ids=[CWE(770)], gone=True, about="One large file fills the disk."),
    weakness(78, "A test key in the code", "HIGH", "SECRET_DETECTION", "~-31d", "Tests/Fixtures/key.pem", 1, project="hoshi/planetarium", state="DISMISSED", scanner="Gitleaks", reason="USED_IN_TESTS", comment="Made for the tests, opens nothing."),
]
COMPONENTS = [{"name": n, "version": v, "package_manager": m, "dependency_file_path": f, "vulnerabilities": w, "licenses": [{"name": l}], "_in": where} for n, v, m, f, l, where, w in [
    ("ring-tls", "0.21.4", "cargo", "Cargo.lock", "ISC", "hoshi/ephemeris", [{"id": 72, "name": "Memory is read after it is freed in the TLS handshake", "severity": "high"}]), ("tokio", "1.44.1", "cargo", "Cargo.lock", "MIT", "hoshi/ephemeris", []), ("serde", "1.0.219", "cargo", "Cargo.lock", "Apache License 2.0", "hoshi/ephemeris", []),
    ("sqlx", "0.8.3", "cargo", "Cargo.lock", "MIT", "hoshi/ephemeris", []), ("swift-collections", "1.1.4", "swiftpm", "Package.resolved", "Apache License 2.0", "hoshi/planetarium", []), ("swift-numerics", "1.0.3", "swiftpm", "Package.resolved", "Apache License 2.0", "hoshi/planetarium", [])]]

def resident(i, username, name, created, seen, **more):
    return {"id": i, "username": username, "name": name, "state": "active", "avatar_url": None, "web_url": f"{HOST}/{username}", "email": f"{username}@hoshi.example", "created_at": created, "confirmed_at": created, "last_sign_in_at": seen, "current_sign_in_at": seen, "last_activity_on": "~d" + (seen[1:-1] if seen.endswith("d") else "-0") if seen else None,
            "is_admin": False, "external": False, "bot": False, "locked": False, "two_factor_enabled": True, "projects_limit": 100000, "can_create_group": True, "note": None, "using_license_seat": True, **more}
RESIDENTS = [resident(P("sora")["id"], "sora", P("sora")["name"], "~-2400d", "~-1h", is_admin=True), resident(P("mika")["id"], "mika", P("mika")["name"], "~-2300d", "~-3h"), resident(P("juno")["id"], "juno", P("juno")["name"], "~-2100d", "~-1d"),
    resident(P("taro")["id"], "taro", P("taro")["name"], "~-2700d", "~-2h", is_admin=True), resident(P("ines")["id"], "ines", P("ines")["name"], "~-1700d", "~-5d", two_factor_enabled=False),
    resident(41, "pavel", "Pavel Aldrin", "~-5h", None, state="blocked_pending_approval", two_factor_enabled=False), resident(42, "noor", "Noor Haddad", "~-1d", None, state="blocked_pending_approval", two_factor_enabled=False),
    resident(43, "observatory", "Observatory (contractor)", "~-200d", "~-12d", external=True, projects_limit=0, can_create_group=False, note="Reads the catalog until the end of the season"), resident(44, "leo", "Leo Marchetti", "~-900d", "~-300d", state="deactivated"),
    resident(45, "spam-star", "Buy A Star", "~-30d", "~-30d", state="banned", two_factor_enabled=False), resident(46, "release-bot", "Release bot", "~-400d", "~-1d", bot=True, two_factor_enabled=False, using_license_seat=False)]
ADMIN = {
    "counts": {"users": "1,204", "active_users": "1,131", "groups": "86", "projects": "2,310", "issues": "18,442", "merge_requests": "31,207", "notes": "240,118", "snippets": "412", "ssh_keys": "1,908", "milestones": "530", "forks": "318"},
    "workshop": {"queues": {"default": {"backlog": 12, "latency": 1.4}, "mailers": {"backlog": 0, "latency": 0}}, "processes": [{"hostname": "gitlab-1", "pid": 1693, "started_at": "~-6d", "queues": ["default", "mailers"], "concurrency": 20, "busy": 7}, {"hostname": "gitlab-2", "pid": 1702, "started_at": "~-6d", "queues": ["default", "mailers"], "concurrency": 20, "busy": 3}],
                 "jobs": {"processed": 48201377, "failed": 21044, "enqueued": 12, "dead": 3}},
    "migrations": [{"id": "118", "job_class_name": "BackfillNamespaceIdOnNotes", "table_name": "notes", "column_name": "id", "status": "active", "progress": 64.2, "created_at": "~-2d"}, {"id": "117", "job_class_name": "BackfillPipelineRef", "table_name": "p_ci_pipelines", "column_name": "id", "status": "paused", "progress": 12.0, "created_at": "~-2d"},
                   {"id": "116", "job_class_name": "FixEmptyDescriptions", "table_name": "issues", "column_name": "id", "status": "finished", "progress": 100.0, "created_at": "~-9d"}],
    "license": {"id": 1, "plan": "ultimate", "starts_at": "~d-200", "expires_at": "~d+165", "expired": False, "user_limit": 1500, "active_users": 1131, "maximum_user_count": 1160, "overage": 0},
    "residents": RESIDENTS,
    "memberships": {str(P(u)["id"]): [{"source_id": 10, "source_name": "Hoshi", "source_type": "Namespace", "access_level": l}, {"source_id": 104, "source_name": "Infrastructure", "source_type": "Project", "access_level": l}] for u, l in [("sora", 40), ("mika", 50), ("taro", 40), ("juno", 30), ("ines", 20)]},
    "announcements": [{"id": 1, "message": "Updates on Sunday from 9:00 to 10:00 UTC. Pushing and pipelines will wait.", "starts_at": "~-1d", "ends_at": "~2d", "broadcast_type": "banner", "theme": "indigo", "dismissable": True, "target_path": "", "target_access_levels": [], "active": True},
                      {"id": 2, "message": "New runners with Xcode 27 are here", "starts_at": "~-20d", "ends_at": "~-13d", "broadcast_type": "notification", "theme": "light", "dismissable": True, "target_path": "", "target_access_levels": [], "active": False}],
    "clients": [{"id": 1, "application_id": "9f2c" * 16, "application_name": "Grafana", "callback_url": "https://metrics.hoshi.example/login/gitlab", "confidential": True, "scopes": ["openid", "email"]}],
    "appearance": {"title": "Hoshi GitLab", "description": "Everything about the sky is made here.", "header_message": "", "footer_message": "", "message_background_color": "#6D2FDB", "message_font_color": "#FFFFFF", "email_header_and_footer_enabled": False, "new_project_guidelines": "", "profile_image_guidelines": "", "member_guidelines": "", "site_name": "", "pwa_name": ""},
    "settings": {"signup_enabled": True, "require_admin_approval_after_user_signup": True, "password_authentication_enabled_for_web": True, "require_two_factor_authentication": False, "two_factor_grace_period": 48, "user_default_external": False, "default_project_visibility": "private", "default_group_visibility": "private", "default_projects_limit": 100000, "can_create_group": True,
                 "restricted_visibility_levels": [], "after_sign_up_text": "", "home_page_url": "", "gravatar_enabled": True, "max_artifacts_size": 100, "default_artifacts_expire_in": "30 days", "shared_runners_enabled": True, "shared_runners_text": "", "auto_devops_enabled": False, "max_attachment_size": 100, "max_import_size": 0, "session_expire_delay": 10080,
                 "keep_latest_artifact": True, "import_sources": ["github", "git", "gitlab_project"], "admin_mode": False, "deletion_adjourned_period": 30, "email_confirmation_setting": "soft", "repository_size_limit": 0, "usage_ping_enabled": True, "version_check_enabled": True, "rate_limiting_response_text": "", "domain_allowlist": []},
    "audit": [{"id": 5, "author_id": P("taro")["id"], "entity_type": "Project", "event_name": "project_visibility_level_updated", "details": {"custom_message": "Changed visibility from public to private", "author_name": P("taro")["name"], "target_type": "Project", "target_details": "Infrastructure", "ip_address": "203.0.113.7", "entity_path": "hoshi/infrastructure"}, "created_at": "~-2h"},
              {"id": 4, "author_id": P("sora")["id"], "entity_type": "User", "event_name": "user_banned", "details": {"custom_message": "Banned user", "author_name": P("sora")["name"], "target_type": "User", "target_details": "Buy A Star", "ip_address": "203.0.113.12", "entity_path": "spam-star"}, "created_at": "~-1d"},
              {"id": 3, "author_id": P("mika")["id"], "entity_type": "Group", "event_name": "member_created", "details": {"custom_message": "Membership created", "author_name": P("mika")["name"], "target_type": "User", "target_details": "Ines Kowalczyk", "ip_address": "203.0.113.31", "entity_path": "hoshi"}, "created_at": "~-4d"}],
}
SETUP["variables"] += [variable("HTTPS_PROXY", "http://proxy.hoshi.example:3128", _in="instance", about="For runners inside the dome"), variable("REGISTRY_MIRROR", "https://mirror.hoshi.example", _in="instance")]
SETUP["hooks"] += [hook(29, "https://audit.hoshi.example/gitlab", "Journal", ["push_events", "repository_update_events"], _in="instance")]
SETUP["runners"] += [runner(17, "hoshi-shared-1", "instance_type", tags=["docker", "linux"], _in="instance"), runner(18, "hoshi-shared-2", "instance_type", status="stale", tags=["docker"], _in="instance")]
DUO = {"talks": [{"id": 3, "title": "Why does the sky blink", "updated": "~-2d", "messages": [["USER", "Why does the sky blink when I turn the phone?", "~-2d"], ["ASSISTANT", "Tiles that leave the screen are thrown away at once, so when you turn back they are read from the disk again. That takes about **40 ms**, which is two or three frames.\n\nKeep the last 32 tiles in memory:\n\n```swift\nprivate let kept = LRU<Tile.ID, MTLBuffer>(limit: 32)\n```", "~-2d"]]}]}

world = {"weak": WEAK, "components": COMPONENTS, "admin": ADMIN, "duo": DUO, "happenings": HAPPENINGS, "me": ME, "people": list(people.values()), "projects": list(projects.values()), "group": GROUP, "groups": GROUPS, "mrs": mrs, "issues": issues, "diffs": DIFFS, "talk": TALK, "commits": commits, "branches": branches, "todos": TODOS, "events": EVENTS, "labels": list(LABELS.values()), "milestones": MILESTONES, "epics": epics, "wiki": WIKI, "snippets": SNIPPETS, "boards": BOARDS, "family": FAMILY, "links": LINKS, "closing": CLOSING, "setup": SETUP,
         "flows": list(FLOWS.values()), "logs": {"612": LOG_FAIL, "": LOG_OK}, "trees": {p: tree(p) for p in ["", "Sources", "Sources/Sky", "Tests"]},
         "files": {k: {"file_name": k.split("/")[-1], "file_path": k, "size": len(v.encode()), "encoding": "base64", "content": base64.b64encode(v.encode()).decode(), "ref": "main", "blob_id": "b", "commit_id": SHA(BASE), "last_commit_id": SHA(BASE), "execute_filemode": False} for k, v in FILES.items()}}
text = json.dumps(world, ensure_ascii=False, separators=(",", ":"), sort_keys=True) + "\n"
if "--check" in sys.argv:
    if not OUT.exists() or OUT.read_text() != text: sys.exit("out of date, run tools/demo.py")
else:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(text)
print(f"{len(text) // 1024} KB")
