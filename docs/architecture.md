# How it is built

Two local packages and a thin app around them.

```
App                      Root.swift: tabs, and which feature draws which place
Packages/PonpokoUI       screens (iOS only)
  Design                 colours, type, icons, small parts
  Kit                    session, loading, navigation, rows, Markdown and diffs drawn
  Editor                 the code editor, over Runestone and tree-sitter
  Features/*             Home, Inbox, Reviews, Issues, Planning, Projects, Code, Wiki, Snippets, Pipelines, Search, Settings, Welcome
Packages/PonpokoCore     no screens; builds and tests on a Mac in seconds
  GitLabAPI              requests, models, live updates, versions of GitLab
  Vault                  accounts, the Keychain, kept screens, change sets, copies of projects, the outbox
  Markup                 Markdown, diffs, code colours, logs, three-way merge
  Texts                  generated from common/texts
  Demo                   a made-up GitLab that answers in place of a server
```

## Places

Features don't import each other. A screen that wants to show a pipeline says
`NavigationLink(value: Place.pipeline(project, id))`, and `Destination` in `App/Root.swift` knows who draws it. A link
from GitLab becomes a `Place` by the same rules, so everything that can be opened by a finger can be opened by a link.

## Talking to GitLab

REST for most things, GraphQL where a screen would need many requests or where REST has nothing (conflicts, reactions).
`Endpoint` describes a request, `GitLab` sends it: it renews an expired sign-in once for all, and takes a short wait when
the server asks for one. A write is never repeated by itself. An error arrives as a `Failure` with words for a person.

Instances differ. `Server.has(_:)` says what the version at hand can do, and a screen asks it before showing a button.

## Changing code

Edits don't go to the server one by one. They gather in a `ChangeSet`, one for each branch of each project, saved on the
device. A commit sends them all together with `last_commit_id` for each file, so the server refuses if somebody has
been there. Then the app takes the new version, merges the two against the one you started from, and asks about places
where both have changed the same lines. Nothing is thrown away until the commit has gone through.

## Without a connection

Every screen keeps its last answer and shows it at once, with a line saying how old it is. A project can be taken along as
an archive, read and searched on the device. Comments and finished to-dos go into the `Outbox` and are sent when there is
a connection.

## The demo server

`Demo` implements the same API over made-up data and takes changes. The app's demo, the pictures and the tap tests all
use it, so no test needs a network, an account or somebody's real project.

## Tests

`scripts/test.sh` covers the core. `scripts/taps.sh` goes through the app in the simulator. `SandboxTests` run against a
real GitLab when `PONPOKO_URL`, `PONPOKO_TOKEN` and `PONPOKO_SANDBOX` (the number of a project) are set; they write, so give them a project
made for that.
