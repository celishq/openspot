# Find things in the search

Type part of a name in the panel, and the search finds your apps, your spots and what they hold, such as your links.

## Give something an alias

An alias is a short word of yours that puts one thing first, such as `gh` for your GitHub link.

1. Search for the spot or the item, and select it.
2. Press `⌘K`, and choose Set Alias….
3. Type the word, and press Return.

To change or remove your aliases, search for Aliases. To hand text to a spot by its alias, type `/` before it, such as
`/cal lunch`.

## Type what goes in a gap

A gap is a name in braces, such as `{query}`, in a link or a snippet of yours. To fill it from the search, type the name or
the alias, then the text.

For example, keep `https://github.com/search?q={query}` in Links with the name GitHub and the alias `gh`. Then type
`gh openspot`, and press Return.

With no text, or with more gaps, a form asks for the rest. Openspot fills `{date}` and `{clipboard}` for you.

## Use a slash command

To start a spot with some words, type its slash command, such as `/translate good morning`. Tab completes the command.

To rename or remove one, change `commands` in the config file; see [Spots](../reference/config.md#spots).

## Hide something from the search

To hide an item, select it, press `⌘K`, and choose Hide from Search. The item stays in its own spot. To bring it back, click
Show in Search in Settings › General.

To hide a whole spot, turn off Find by name under Search in its Settings. To hide only what it holds, turn off Find its items.

## Order the search

A match in a title shows above a match in other words. Among equal matches, you choose which spot comes first. To put Links
and then Files first, run:

```sh norun
openspot search order links files
```
