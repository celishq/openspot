# Timeline and sessions

`draft` · `openspot help timeline` and `openspot help session` print this page. It holds what `openspot timeline` and
`openspot session` do beyond [Keep a timeline](../remember/timeline.md).

```sh
openspot timeline list --search "since:7d tag:work" --limit 5
openspot timeline list --fold 6h
```

| Command                                               | Does                                                                          |
| ----------------------------------------------------- | ----------------------------------------------------------------------------- |
| `openspot timeline add [<key>=<value>...]`            | Adds an entry and prints its id. It needs `timeline` in `[uses]`, and works in a show. |
| `openspot timeline get <id>`                          | Prints the whole value of an entry: its text, its link, or the path of each file on a line. |
| `openspot timeline list [flags]`                      | Prints an item for each entry of your spot's timeline, newest first. Each item holds the entry's `kind`, `what` it holds, such as `3 lines`, and `look`, the icon to show. |
| `openspot timeline forget <id>`                       | Takes an entry out of the timeline.                                           |
| `openspot timeline restore <id>`                      | Brings back an entry forgotten in the last 10 minutes.                        |
| `openspot timeline tag <id> <tag>`, `untag <id> <tag>` | Adds a tag to an entry, or takes it away.                                    |
| `openspot timeline keep <days>`                       | Sets how many days every timeline keeps.                                      |
| `openspot timeline pause <age>`, `resume`             | Adds nothing for the age, or ends the pause.                                  |
| `openspot session open <id>`                          | Opens a session again, as it was.                                             |
| `openspot session back [<steps>]`, `forward [<steps>]` | Goes to the session before or after.                                         |

<details>
<summary><b>List</b> — The filters of <code>timeline list</code>.</summary>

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

Each word is read as the start of its value while no space follows the last word. A word that can't be right yet is
left out.

Two kinds of entry list only when a word asks for them. A failed run of a spot is tagged `failure`, and lists only under
`tag:failure` or `spot:<id>` of its spot. A session is tagged `session`, and lists only under `is:session`,
`tag:session` or `spot:openspot`.

</details>

<details>
<summary><b>Fold</b> — How <code>--fold</code> groups the older entries.</summary>

## Fold

`--fold <age>` works when the words only pick a spot or a kind. It prints the entries of the age, then the older ones in
a group for each part of today, such as `2026-11-26-morning`, each day before it this week, and each week before that.
Each group is a block `group=<span>` with its `size`, `at`, `count` and `sessions`, a `spot=<id>:<count>` line for each
spot, and its three most common `icon=` lines. Its newest 8 entries follow it.

The night starts at 0:00, the morning at 5:00, the afternoon at 12:00 and the evening at 17:00. `--parts 5,12,17` sets
the hours at which the morning, the afternoon and the evening start, for the groups and for `on:`.

</details>

<details>
<summary><b>Tags</b> — The tags that Openspot sets, and the one that keeps an entry.</summary>

## Tags

Keep for never removes an entry tagged `pinned`. Openspot sets `failure` and `session` itself, so a `tag` or an
`untag` of them fails with exit code 2.

</details>

<details>
<summary><b>Keep and pause</b> — How long Openspot keeps entries, and how to pause it.</summary>

## Keep and pause

Openspot keeps each entry for as long as Keep for in the Settings of Timeline says, 30 days by default, then drops it
with its day. By default, a file of up to 25 MB on the disk of the home folder is kept as a copy, and `file=` of the
entry names the copy. A larger file, a folder, or a file on another disk keeps only its path. The timeline stays within
2 GB in all by default, and past that its oldest entries go first.

`timeline keep`, `pause` and `resume` change every timeline. Only the person and Openspot's own spots can run them.

</details>

<details>
<summary><b>Sessions</b> — How a kept session becomes an entry.</summary>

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

</details>
