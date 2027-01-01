# What is common

Nothing here belongs to iOS: an app on another system reads the same files and makes its own code of them.

| file | what it is | who makes Swift of it |
| --- | --- | --- |
| `texts/` | every word of the interface, by language; `keys` says what each is for | `tools/texts.py` |
| `server.json` | since which version a GitLab can do something, and the oldest one the app works with | `tools/common.py` |
| `actions.json` | commands of a comment, for a server that doesn't tell its own | `tools/common.py` |
| `colors.json` | colours of code, changes, a terminal, people without a picture, and the app's icons | `tools/common.py`, `tools/app_icons.py` |

In `actions.json` a `value` is what goes after the command, as GitLab writes it: `@user` offers people, `~label` labels,
`%milestone` milestones. `on` says where the command works. In `server.json` a feature that isn't listed is there always.
