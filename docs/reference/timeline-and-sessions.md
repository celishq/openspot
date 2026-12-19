# Timeline and sessions

`draft` · `openspot help timeline` and `openspot help session` name this page. It holds what `openspot timeline` and
`openspot session` do beyond [Keep a timeline](../remember/timeline.md).

```sh
openspot timeline list --search "since:7d tag:work" --limit 5
```

| Command                                               | Does                                                                          |
| ----------------------------------------------------- | ----------------------------------------------------------------------------- |
| `openspot timeline add [<key>=<value>...]`            | Adds an entry and prints its id. It needs `timeline` in `[uses]`, and works in a show. |
| `openspot timeline get <id>`                          | Prints the whole value of an entry: its text, its link, or the path of each file on a line. |
| `openspot timeline list [flags]`                      | Prints an item for each entry of your spot's timeline, newest first. Each item holds the entry's `kind`, `what` it holds, such as `3 lines`, and `look`, the icon to show. |
| `openspot timeline forget <id>`                       | Takes an entry out of the timeline.                                           |
| `openspot timeline restore <id>`                      | Brings back an entry forgotten in the last 10 minutes.                        |
| `openspot timeline tag <id> <tag>`, `untag <id> <tag>` | Adds a tag to an entry, or takes it away.                                    |
| `openspot timeline pause <age>`, `resume`             | Adds nothing for the age, or ends the pause.                                  |
| `openspot session open <id>`                          | Opens a session again, as it was.                                             |
| `openspot session back [<steps>]`, `forward [<steps>]` | Goes to the session before or after.                                         |

## List

- `--within 1d` keeps the entries of the last day.
- `--search cafe` keeps the entries that hold each word, the best match first inside each day.
- `--order oldest` lists them by time, oldest first, also with a search. `--order newest` is the default.
- `--after <id>` lists the ones after that entry, for a next page, and `--limit 5` the first five.
- `--about <id>` stands for the word `spot:<id>`.
- `--spot <id>` reads the timeline of another spot, and `--all` every timeline. Both need `spots` in `[uses]`.
- A text of more than 16 KB, by default, prints its first 16 KB in `text=`. `timeline get` prints the whole text.

The words of `--search` take the place of flags:

| Word                                       | Keeps                                                      |
| ------------------------------------------ | ---------------------------------------------------------- |
| `spot:notes`                               | The entries of one spot, as `--about` does.                |
| `since:7d`, `since:today`                  | The entries of the age, as `--within` does.                |
| `sort:oldest`                              | Every entry in that order, as `--order` does.              |
| `tag:work`, `-tag:work`                    | The entries of a tag, or every entry without it.           |
| `is:session`                               | The sessions, as `tag:session` does.                       |
| `on:2026-11-26`, `on:2026-11-26-morning`, `on:2026-W48` | The entries of a day, a part of a day, or a week. |

The night starts at 0:00, the morning at 5:00, the afternoon at 12:00 and the evening at 17:00.

Each word is read as the start of its value while no space follows the last word. A word that can't be right yet is
left out.

Two kinds of entry list only when a word asks for them. A failed run of a spot is tagged `failure`, and lists only under
`tag:failure` or `spot:<id>` of its spot. A session is tagged `session`, and lists only under `is:session`,
`tag:session` or `spot:openspot`.

## Tags

A tag only marks an entry for search, and a tagged entry ends with the others. Openspot sets `failure` and `session`
itself, so a `tag` or an `untag` of them fails with exit code 2.

## Keep and pause

Openspot keeps each entry for as long as its `keep=` says, such as Keep history in the Settings of Clipboard History,
or 30 days when it says nothing, then drops it with its day. By default, a file of up to 25 MB on the disk of the home folder is kept as a copy, and `file=` of the
entry names the copy. A larger file, a folder, or a file on another disk keeps only its path. The timeline stays within
2 GB in all by default, and past that its oldest entries go first.

Openspot encrypts each entry and its peek with a key that only this Mac keeps, in the Keychain, so another app or a
backup reads none of them. A long text and a kept file stay as they are, since spots read them by their path.

The timeline locks at launch and after 15 minutes with no read, and on [`timeline lock`](commands-keep.md#timeline-lock).
While it's locked, a read fails with exit code 3, so a sheet shows a row whose Return runs
[`timeline unlock`](commands-keep.md#timeline-unlock), which asks for Touch ID.

`timeline pause`, `resume` and `delete` change every timeline. Only the person and Openspot's own spots can run them.

## Sessions

Openspot writes each session the person keeps as an entry of the spot `openspot`, which
`openspot timeline list --all --search is:session` prints. A session entry carries:

- `tag=session`;
- `action=session open <id>`, so a press on its item opens it again;
- `session.spot`, its spot, `session.route`, the sheet it showed, `session.steps`, the sheets of its flow, and
  `session.text`, what the person typed.

`openspot session open <id>` opens the session as it was: its sheets, the sheet it showed and its text. It asks the spot
again and runs no action. `session back` and `session forward` go to the session before or after, as `⇧⌘[` and `⇧⌘]`
do, and past the newest one to the panel.
