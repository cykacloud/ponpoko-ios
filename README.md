<div align="center">

<img src="assets/banner.svg" width="100%" alt="Ponpoko: your GitLab, on iPhone and iPad" />

**A native GitLab client for iPhone, iPad and Apple Watch.**

gitlab.com and any GitLab of your own, several accounts at once.<br>
SwiftUI, no trackers, no server in between.

[releases](https://github.com/cykacloud/ponpoko-ios/releases) · [docs](docs) · [contributing](CONTRIBUTING.md) · [GPL-3.0](LICENSE)

<br><br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/screens-dark.webp" />
  <img src="assets/screens-light.webp" width="100%" alt="The home screen, a merge request, its changes, the code editor and analytics" />
</picture>

</div>

## What it does

| | |
|---|---|
| **Merge requests** | read the changes with colours, in one column or two, or only what was pushed after your review, changed pictures side by side or under a curtain, comment on a line or edit it right there, collect a review and send it whole, even without a connection, start from the project's template, see whose approval CODEOWNERS still asks for, approve, merge, resolve conflicts, take a place in a merge train |
| **Code** | browse, search, blame, compare; a real editor that knows over twenty languages and folds what you don't need; a file's past on a slider; changes to many files go out as one commit |
| **Pipelines** | live jobs and logs that jump to the first error, a failed job next to the last one that passed, retry, run by hand or with variables; results of tests and files the jobs have left; `.gitlab-ci.yml` checked by your GitLab before you commit it |
| **Inbox** | to-dos with swipes, put off until later or brought back, comments and reactions, translated on the device if you need; one inbox for all your accounts if you like |
| **Many at once** | mark issues, merge requests or to-dos and change their labels, assignee, milestone or state together, seeing first what will change |
| **Filters** | a set of conditions with a name, on the home screen, in a tab and in a widget |
| **Issues** | statuses, designs with comments on their places, incidents with their timeline, links, subtasks, time, dates and weight, one filter everywhere; `/` in a comment offers the quick actions your GitLab knows; a branch or a merge request started from an issue |
| **Planning** | boards with dragging, milestones and iterations with a burndown, epics, as far as the group's plan has them |
| **Shipping** | releases with notes built from commits, environments with a way back to an earlier version, who may deploy and when deploys are frozen, errors of the running app, packages and container images |
| **Settings** | of projects and groups: members, variables, schedules, runners, protected branches, webhooks, tokens, feature flags, mirrors, deploy freezes, Pages, Terraform states |
| **Security** | vulnerabilities by severity with a fix beside them, what a pipeline's scanners found, dependencies |
| **Analytics** | time to merge, pipelines, DORA, value streams, languages and people, by week, month or year |
| **Your own instance** | people, projects, settings, appearance, announcements, background jobs, the audit log; Ponpoko registered for everybody with one tap |
| **Help** | GitLab Duo where your GitLab has it; Apple's model on the device explains a failed job, sums up a long talk, suggests a commit message |
| **Projects and groups** | a tree that opens in place to any depth, with search and pins; every part of a path is a way there |
| **Service Desk** | letters from people in a list of their own, answered by email, with notes only your team sees |
| **Pages as they are meant** | pictures that move, videos and sound, tables of contents, footnotes, formulas, Mermaid, PlantUML and Kroki diagrams; SVG, PDF, CSV and Jupyter notebooks opened as they look |
| **Wikis and snippets** | read, write and edit, with highlighting |
| **Queries** | GLQL, written by you or started from a ready one; answers stand on the home screen, in a widget and inside pages |
| **Outside the app** | widgets, a followed pipeline on the lock screen and in the Dynamic Island, notifications you can answer, quiet hours and a filter for Focus modes, the share sheet, repositories as folders in the Files app, Siri and Shortcuts, Spotlight, Control Centre |
| **Apple Watch** | to-dos, reviews with an Approve button, pipelines; the account comes from the iPhone |
| **You** | your status, picture, SSH and GPG keys and addresses; what you did today or this week, ready to copy for a stand-up |
| **iPad** | lists with their pages beside them, ⌘K to open anything, menus and hot keys, several windows, links to drag |
| **Offline** | what you have opened stays readable, a project can be taken along: its files, open issues and merge requests with all that is said in them; comments and reviews wait for a connection |
| **Yours** | tabs, cards of the home screen, swipes, colours, code fonts and themes, those of VS Code too, app icons; settings travel in a file, or [through iCloud](docs/architecture.md#settings-between-devices) if you build the app yourself |
| **In your language** | English and Russian inside the app, others [translated by people](https://translate.cyka.cloud) and chosen in Settings; no new version is needed for them |
| **For everybody** | VoiceOver, the largest letters, changes in colours that colour-blind people tell apart |

**Nothing gets overwritten.** Before a commit the app checks whether somebody has
changed the same files since you opened them. If they have, it merges what it can
and asks about the rest.

**Your token stays with you.** It lives in the Keychain of the device, where only the app
and its parts can read it, and goes only to your GitLab. If you put Ponpoko on your Apple Watch, the iPhone lends it the key straight from hand to hand. The app has no analytics and no server of ours. Besides your GitLab it
asks GitHub whether there is a newer version, and loads pictures from where pages and
avatars point to. If you choose a language made by people, it comes from translate.cyka.cloud, signed, and the app
looks there once a day whether it has changed. Diagrams are drawn by a page of your GitLab, opened without your token. Explanations and summaries are written by Apple's model on the device itself,
and only GitLab Duo, when you ask it, answers on your GitLab.

**Notifications without a server.** Push would need somebody in the middle who sees your
work. Instead iOS wakes the app now and then, and it asks your GitLab itself. News can
come late: from minutes to a few hours, as the system decides. If you sign the app with a paid Apple account
and run your own GitLab 19.3 or later, it can [send pushes itself](docs/pushes.md).

## Install

The app isn't in the App Store. Each [release](https://github.com/cykacloud/ponpoko-ios/releases) has an unsigned
`.ipa` that you sign with your own Apple ID or certificate:

| | |
|---|---|
| **AltStore, SideStore** | add the source `https://github.com/cykacloud/ponpoko-ios/releases/latest/download/source.json`, updates come by themselves |
| **Sideloadly and others** | give them the `.ipa` |
| **Xcode** | build it yourself, see below |

It needs iOS 26 or later.

`Ponpoko-<version>-watch.ipa` is the same app with the one for Apple Watch inside. Take it if your signing tool installs
apps for the watch: not all of them do. It needs watchOS 26.

**The `.ipa` is built from this code, and you can check it.** From 1.0.1 on, GitHub signs a statement of
which commit and which workflow each file came from. The [GitHub CLI](https://cli.github.com) compares it with the file you have:

```bash
gh attestation verify Ponpoko-1.0.1.ipa --repo cykacloud/ponpoko-ios
```

Do it before you sign the app: signing changes the file.

Widgets, the share sheet and the folder in Files are extensions: they are signed along with the app and need its
App Group, `group.cloud.cyka.ponpoko`. Most signing tools do that by themselves. With a free
Apple ID each extension counts as one more app, and if the tool offers to leave them out,
everything else works without them.

## Build

Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
xcodegen generate && open Ponpoko.xcodeproj
```

| | |
|---|---|
| `scripts/build.sh` | builds for the simulator and prints only what is wrong |
| `scripts/test.sh` | the tests of everything without a screen, on the Mac itself |
| `scripts/taps.sh` | goes through the app as a person does, on made-up data |
| `scripts/shots.sh` | pictures of every screen |
| `scripts/audit.sh` | what the system finds wrong with every screen for people who don't see it well |
| `scripts/watch.sh` | pictures of the app on the watch; it is built when `WATCH=YES` is in the environment |
| `scripts/ipa.sh` | the unsigned `.ipa`, and the one with the watch if asked |

The demo on the first screen works without any account, so you can try most of the
app, and work on it, without a GitLab at hand.

## Languages

English and Russian come with the app. Every other language is made at [translate.cyka.cloud](https://translate.cyka.cloud):
suggest a text, vote for somebody else's, see your words in the app before anybody approves them.
Once a language is approved the app downloads it, without waiting for a release. [How it works](docs/translating.md).

## Licence

The code is under [GPL-3.0](LICENSE), with [one permission added](LICENSE-APP-STORE.md) so that
the project can also publish the app in stores. The name Ponpoko and its icon are not
part of that: a fork needs its own.

Ponpoko is an independent, unofficial client for GitLab™. It is not made, sponsored
or endorsed by GitLab Inc. GITLAB is a trademark of GitLab Inc. in the United States
and other countries and regions.
