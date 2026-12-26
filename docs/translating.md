# Translating

Every word of the app is in `common/texts`:

```
keys/reviews.json    what each text is for, and its longest length if it has one
en/reviews.json      English, always complete
ru/reviews.json      other languages, may miss some: English is shown in their place
```

## A new language

1. Copy `common/texts/en` to a folder named by the language's code: `de`, `ja`, `pt-BR`.
2. Translate the values. Leave the keys and everything in `{braces}` as they are.
3. Run `tools/texts.py`. It checks the texts and says how much is done.
4. Look at the app in your language: `scripts/shots.sh -l de`.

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
