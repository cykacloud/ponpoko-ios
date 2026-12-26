# Contributing

Issues and pull requests are welcome on [GitHub](https://github.com/cykacloud/ponpoko-ios). For anything bigger than a
fix, open an issue first, so that nobody writes the same thing twice.

## Getting it running

```bash
brew install xcodegen
xcodegen generate
open Ponpoko.xcodeproj
```

Pick a simulator and run. **Look around first** on the first screen opens the app on
made-up data, with no account and no network.

## Where things are

| | |
|---|---|
| `Packages/PonpokoCore` | everything without a screen: the API, accounts and storage, Markdown and diffs, texts, the demo server |
| `Packages/PonpokoUI/Sources/Design` | colours, type, icons, small parts; knows no data |
| `Packages/PonpokoUI/Sources/Kit` | what every screen shares: the session, loading, navigation, rows |
| `Packages/PonpokoUI/Sources/Features` | a module for each part of the app; they don't know each other and meet only in `Place` |
| `App` | the app itself; `Root.swift` is the one file that knows which feature draws what |
| `common/texts` | every word of the interface, as JSON |

[`docs/architecture.md`](docs/architecture.md) says why it is so.

## What has to be green

```bash
scripts/test.sh     # seconds, no simulator
scripts/build.sh    # warnings are errors
scripts/taps.sh     # if a screen changed
```

If a screen changed, look at it: light and dark, a phone and an iPad, large text.
`scripts/look.sh` takes the pictures. Put one in the pull request.

## A few rules

- **It should feel like iOS.** System fonts, SF Symbols, system colours and controls. Something of our own appears only where the system has nothing.
- **No text in code.** Add a key to `common/texts/keys`, `en` and `ru`, and use it as `T.something`.
- **What can be lost asks first,** and what somebody else has changed is never overwritten silently.
- **No new dependency** without a word in the issue about why.
- **Tokens never reach a log,** an error message or a test.

Commits follow [Conventional Commits](https://www.conventionalcommits.org), in lower case: `fix: keep the place in a long log`.

## How a pull request lands

The repository on GitHub is a copy of the one we work in, so the green button isn't used. We take your commits over with
your name on them, they come back here with the next push, and the pull request is closed with a link to them.

## Licence

What you send is under [GPL-3.0](LICENSE), like the rest, together with the [permission for app stores](LICENSE-APP-STORE.md):
by opening a pull request you give it for your changes too. The code stays yours.
