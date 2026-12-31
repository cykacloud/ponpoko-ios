# Translating

The easy way is [translate.cyka.cloud](https://translate.cyka.cloud): no Git, no JSON. Every text there says what it is for,
shows English and any other language you read beside it, and tells you at once when a placeholder is lost or the words won't
fit. Anybody who is signed in may suggest a text or vote for one; a curator of the language approves it.

- **See it before anybody approves it.** On the page of a language press "In the app" and open the link on the phone: the whole
  app speaks with what has been suggested so far.
- **It reaches people without a release.** An approved language is packed and signed by the portal. Those who chose it in
  Settings → Language have the new words within a day. The app keeps the portal's public key inside, and takes no pack that
  isn't signed with it, is for another app or is older than what it has: `Pack.swift` and `Tongues` in `Texts`.
- **What isn't translated yet** is shown in English.
- Your name stands in the app under the language, if you want it there.

English and Russian live here in the repository, and come back from the portal as one merge request. The rest of this page is
about them.

## Where the words are

Every word of the app is in `common/texts`:

```
keys/reviews.json    what each text is for, and its longest length if it has one
en/reviews.json      English, always complete
ru/reviews.json      other languages, may miss some: English is shown in their place
```

Run `tools/texts.py` after a change. It checks the texts and makes the code the app takes them from.

## Numbers

A text that depends on a number has a form for each case of your language:

```json
"compare.commits": { "one": "{count} commit", "other": "{count} commits" }
"compare.commits": { "one": "{count} коммит", "few": "{count} коммита", "many": "{count} коммитов", "other": "{count} коммита" }
```

The names are those of [CLDR](https://www.unicode.org/cldr/charts/latest/supplemental/language_plural_rules.html): `zero`, `one`, `two`, `few`, `many`, `other`. `other` is always there.

## Tone

- Short. Most texts sit on a button or in a row.
- As iOS speaks in your language: the same words for Settings, Share, Done.
- GitLab's own words for GitLab's things, as its translation has them.
- To the person, not about the program: "Nothing to review", not "No items found".
