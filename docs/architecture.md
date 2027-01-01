# How it is built

Two local packages, a thin app around them, three extensions and an app for the watch beside it.

```
App                      Root.swift: tabs, and which feature draws which place
Widgets                  widgets, the followed pipeline's card, buttons of Control Centre
Share                    the form in the system's share sheet
Files                    a project as a folder in the system's Files
Watch                    the app on the watch, built when WATCH is YES
Shared                   what the app and the extensions both compile: names in intents, texts the system reads itself
Packages/PonpokoUI       screens (iOS only)
  Signs, Glance          icons, colours and small views light enough for an extension
  Design                 colours, type, icons, small parts
  Kit                    session, loading, navigation, rows, Markdown and diffs drawn
  Editor                 the code editor, over Runestone and tree-sitter
Packages/Runestone       the text view of the editor, with folding added: see its README
  Features/*             Home, Inbox, Reviews, Issues, Planning, Projects, Code, Wiki, Snippets, Pipelines, Delivery, Scans, Insights, Manage, Assistant, Search, Settings, Welcome
Packages/PonpokoCore     no screens; builds and tests on a Mac in seconds
  GitLabAPI              requests, models, live updates, versions of GitLab
  Vault                  accounts, the Keychain, kept screens, change sets, copies of projects, the outbox
  Rounds                 what happens outside the app: news, glimpses for widgets, the way back into a screen
  Markup                 Markdown, diffs, code colours, what folds, logs, three-way merge
  Folders                what the system's Files asks for, answered from Rounds
  Texts                  generated from common/texts
  Demo                   a made-up GitLab that answers in place of a server
```

## Places

Features don't import each other. A screen that wants to show a pipeline says
`NavigationLink(value: Place.pipeline(project, id))`, and `Destination` in `App/Root.swift` knows who draws it. A link
from GitLab becomes a `Place` by the same rules, so everything that can be opened by a finger can be opened by a link.

Each tab has a `Router`, and `Way` shows it. In a wide window a tab that is a list becomes two columns: the list has a
`Router` of its own that puts what it is asked for into its neighbour, so rows and links don't know about it. `Helm` knows
the tabs of one window, and gathers the `Command`s that the menus, the hot keys, ⌘K and the search all offer.

## Talking to GitLab

REST for most things, GraphQL where a screen would need many requests or where REST has nothing (conflicts, reactions).
`Endpoint` describes a request, `GitLab` sends it: it renews an expired sign-in once for all, and takes a short wait when
the server asks for one. A write is never repeated by itself. An error arrives as a `Failure` with words for a person.

Instances differ. `Server.has(_:)` says what the version at hand can do, and a screen asks it before showing a button.
What depends on the person (running the instance, GitLab Duo) is asked for at sign-in and again at every start, and kept in
`Server` too. What depends on the plan shows itself in the answer: an empty field of GraphQL means a row that isn't there.

Settings are read as a dictionary (`Setup`), not as a model: what a server or a tier doesn't have isn't in it, and the row
isn't there. Tokens that come along with them are dropped at once. Variables, hooks, tokens, schedules and runners are the
only lists that aren't kept on the device: they hold other people's secrets.

Many things are changed one by one, a few at a time (`Deed` in `GitLabAPI`): GitLab has no request that does it across projects.
First each of them is asked for anew, so what is shown before sending is what will happen, and one that is already so isn't
touched. A saved filter (`Sieve`) is the same query a list makes, kept with a name in `Preferences`.

## Changing code

Edits don't go to the server one by one. They gather in a `ChangeSet`, one for each branch of each project, saved on the
device. A commit sends them all together with `last_commit_id` for each file, so the server refuses if somebody has
been there. Then the app takes the new version, merges the two against the one you started from, and asks about places
where both have changed the same lines. Nothing is thrown away until the commit has gone through.

## The editor

[Runestone](https://github.com/simonbs/Runestone) draws the text and tree-sitter colours it. Runestone can't hide lines, so
a copy of 0.5.2 lives in `Packages/Runestone` with folding added; it takes the place of the one the grammars ask for,
because both have the same name. What folds is decided by `Folds` in `Markup`: from the indent, which works for any language,
and from the headings of a Markdown page. A fold that is written into opens by itself, so an edit never reaches lines
nobody sees.

## Comments that do something

A comment can hold quick actions, `/assign` or `/label`. While one is written, `Unfinished` says what is at the cursor and
`Hinter` finds how to finish it; which commands there are comes from the server, since it depends on the version, the plan and
the person. When a comment is nothing but commands, GitLab makes no note and answers with a summary instead: `Spoken` tells
the two apart.

## Without a connection

Every screen keeps its last answer and shows it at once, with a line saying how old it is. A project can be taken along as
an archive, read and searched on the device, and its open issues and merge requests go into the same bag with their talk and
changes: `Suitcase` asks the very questions a screen would ask, under the names the screens keep them by (`Asked`), so a
screen finds them there without knowing about the bag. Comments, reviews and finished to-dos go into the `Outbox` and are
sent when there is a connection.

## Outside the app

The app and its extensions share an App Group: a folder and a part of the Keychain. `Outpost` opens them for an extension,
which then asks GitLab itself; the last answers lie there as `Glimpses`, so a widget has something to show without a
connection. A tap leads back through a `Door`, an address like `ponpoko://section?name=inbox`. Where the group is missing,
because the app was signed without it, the app keeps working by itself and says why widgets can't.

All but `Markup` of the core is one dynamic library that lies in the app once and serves the app and both extensions; linked
into each of them it would be downloaded three times. `scripts/ipa.sh` refuses a build whose library didn't get in: such an
app wouldn't start.

`Courier` looks for new to-dos when iOS wakes the app, tells about each of them once, and takes back what has been dealt with
elsewhere. A followed pipeline is asked about for as long as the system lets the app run.

GitLab makes no to-do of a pipeline that fails on a default branch, so `Courier` asks about those itself, in the twenty most
active projects, with one request. `Quiet` in `Vault` decides which news may be heard at what hour: the rest is still shown,
without a sound. A Focus mode is a `SetFocusFilterIntent` that names an account; `Memory` keeps it, so what runs in the
background knows it too.

GitLab can also push by itself. That needs a right in the signature and a server that was set up for it, so it is a part of
its own, off by default: see [pushes.md](pushes.md).

`Folders` is a replicated file provider. A `Cabinet` in `Rounds` answers it: what lies in a folder is one request for a tree,
and a file is asked for only when somebody opens it. The app says only which projects stand there (`Drawer`); everything is for
reading, so nothing ever goes back.

## The watch

Its app asks GitLab by itself, without the phone. The phone tells it who is signed in, the colour and the language
(`Roster` in `Vault`), and lends a key when the watch asks for one. A key goes only as an answer to a message between the
two devices, so none of them waits in a queue, and a sign-in through the browser is lent without the part that renews it: two
devices renewing one would sign each other out. Half of the watches count in 32 bits and the numbers on gitlab.com have long
outgrown them, so the watch has small models of its own (`Wrist`).

## What an app for Android would share

`common/` holds what isn't Swift: texts, the quick actions of comments, which version of GitLab can do what, and colours.
`tools/common.py` writes it out as code, and CI refuses a change made on one side only.

## Settings between devices

`Cloud` in `Kit` keeps the look, tabs, the home screen, queries and filters in iCloud's small store. It needs a right that only a
paid Apple account has, so the `.ipa` comes without it and the switch isn't there. Build the app with `ICLOUD=YES xcodegen generate` and
your own team to have it. Accounts, keys, the lock and notifications are never put in it.

## Languages

English and Russian are in the app. Any other language is a pack from translate.cyka.cloud: a file of texts signed there,
whose signature is checked before a word of it is used and again each time it is read. `Speech` in `Rounds` keeps it in the
App Group, so the widgets speak the same language, and what a pack lacks is said in English. See
[translating.md](translating.md).

## The model on the device

`Pocket` in `Kit` asks Apple's model, `Errand` says what to read and what to write. It gets a few thousand letters at most
(the end of a log, a fair part of every file), is never asked to decide anything, and what it writes is either marked as
such or stands in a field a person still has to send. Where the device has no such model, the buttons aren't there. A
log can hold anything, so nothing the model says is ever run or sent by itself.

## Formulas and diagrams

A formula becomes MathML (`Formula` in `Markup`), and `Press` in `Kit` prints it into a picture with a web view nobody
sees. A Mermaid diagram is drawn by the page that GitLab itself keeps for that, `/-/sandbox/mermaid`: it is opened without a
token and with nothing kept on the disk, and the app takes the finished drawing out of it. Mermaid is therefore not in the
download. PlantUML and Kroki are drawn by the server, if its administrator has switched them on.

## Pictures that move

WebP, GIF, APNG and AVIF are played frame by frame from the file (`Film` in `Kit`) and only while they are on the screen: a film of
five hundred frames would take gigabytes of memory unpacked. Reduce Motion and the system's switch for animated images
leave the first frame and a button. WebP is taken apart by ourselves (`WebPFilm` in `Markup`): in iOS 26 the system draws every
frame of it from the very first one, so a long film grows slower as it goes.

## Speed

Markdown, logs and changes are read off the main thread, and once. Whatever runs for each line of a log or each row of a
list is written by hand: Swift's regular expressions took forty seconds for a log that is now read in a third of one.

## The demo server

`Demo` implements the same API over made-up data and takes changes. The app's demo, the pictures and the tap tests all
use it, so no test needs a network, an account or somebody's real project.

## Releases

A tag builds the `.ipa` on GitHub's own machine (`.github/workflows/release.yml`), and `actions/attest` signs which commit and
workflow it came from. The key lives for minutes and belongs to nobody, so there is nothing to steal and nothing to keep.

## Tests

`scripts/test.sh` covers the core. `scripts/taps.sh` goes through the app in the simulator, and `scripts/audit.sh` asks the system what is wrong there for VoiceOver, for large targets and for contrast. `SandboxTests` run against a
real GitLab when `PONPOKO_URL`, `PONPOKO_TOKEN` and `PONPOKO_SANDBOX` (the number of a project) are set; they write, so give them a project
made for that. `PONPOKO_ADMIN_URL` and `PONPOKO_ADMIN_TOKEN` do the same for what an administrator sees, on a GitLab nobody needs.

The oldest GitLab the app promises is 17.0, and it is started from its own image (`gitlab/gitlab-ce:17.0.0-ce.0`) before a big release: the same
tests are run against it, and every page is opened on it. What a server doesn't have yet is known in one place, `Server.since`; what only
answers otherwise is asked twice where it is asked, as `flow` does with the number of a pipeline.
