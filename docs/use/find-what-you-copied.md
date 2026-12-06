# Find what you copied

The Timeline lists what you copied and what your spots kept, newest first.

To open it, press `⇧⌘Y` in the panel, type `/timeline`, or search for Timeline and press Return. Clipboard History opens
it with `spot:clipboard` typed, for your copies alone.

- The last six hours show one entry a row.
- Older entries fold into a row for each part of today (Night, Morning, Afternoon and Evening), each day of this week,
  Last week, and each week before. Each such row shows how many copies it holds and the apps they came from. `⌘P` on it
  lists its newest entries, and Return opens them all.
- A search lists every entry that matches, one a row, the best match first inside each day.
- The Timeline keeps each entry for as long as Keep for in its Settings says, 30 days by default.

| Key        | Does                                                                  |
| ---------- | --------------------------------------------------------------------- |
| Return     | Copies the entry.                                                     |
| `⌘` Return | Pastes the entry into the app you were in.                            |
| `⌘⌫`       | Forgets the entry. Click the message that shows to put it back.       |
| `⌘K` Pin   | Keeps the entry above the rest, under Pinned, for as long as you like. Unpin lets Keep for take it again. |
| `⌘1`–`⌘9`  | Copies the entry of that number. Hold `⌘` to see the numbers.         |

Tab on an entry hands it to a spot that takes it, such as Translate for a text. Its `⌘K` menu lists the same spots after
Copy, Paste and Forget.

## Narrow the list

Type a word to keep only some entries:

| Word                         | Keeps                                                          |
| ---------------------------- | -------------------------------------------------------------- |
| `spot:notes`                 | The entries of one spot.                                       |
| `since:2h`                   | The entries of the age, such as `30m`, `2h` or `7d`, or today.  |
| `sort:oldest`, `sort:newest` | Every entry, listed by time in that order, also as you search. |
| `is:session`                 | Your sessions, which no other words list. It is the same as `tag:session`. |
| `tag:work`, `-tag:work`      | The entries of a tag, or every entry without it.                |
| `on:2026-11-26`              | The entries of a day, a part of it, such as `2026-11-26-morning`, or a week, such as `2026-W48`. |

- A word works as you type it. `spot:cli` already keeps Clipboard, and `is:s` your sessions.
- A word that can't be right yet, such as `since:2`, keeps everything until you finish it.
- While you type a word such as `spot:`, the Timeline lists what it can become under Filters. Return types the one you
  pick.
- Delete the word to see every entry again.

## Go back to a session

`is:session` lists your sessions, and Recent Sessions opens the Timeline with it typed. Return on a session opens it
again as it was, with its pages and its text. `⇧⌘[` goes back from there. A session of the same page moves up instead of
showing twice.

## See why a spot failed

When a spot fails, the Timeline keeps its stdin, stdout, stderr and exit code.

- Click the warning sign on a card, or its failure message, to see the failures.
- Failures show only under `spot:<id>` or `tag:failure`. Return copies one.
- A failure that repeats stays one entry.
- `⌘K` on one copies a prompt for AI to fix the spot, or edits it.

## What the Timeline keeps

- The Clipboard spot keeps each copy, also while the panel is closed. It keeps nothing that a password manager copied.
- It keeps a picture, and a file of up to 25 MB, as a copy, so the entry still pastes after you delete the file.
- A copy shows the icon of the app you copied it from. A copied picture shows itself, and a copied colour, such as
  `#ff3b30`, shows a square of itself.
- macOS tells no app when the clipboard changes, so Openspot looks for a new copy. It looks each half second while the
  panel shows, each second while you use the Mac, and each 10 seconds after half a minute with no key or click. It looks
  at once when another app comes to the front, and not at all while the screen sleeps or is locked.

## Change the Timeline

- The Timeline's Settings set Keep for, and the hours at which the morning, the afternoon and the evening start: 5:00,
  12:00 and 17:00 by default.
- Show in search adds the three newest entries that hold your words under the other results of the panel's search.
- Its `⌘K` menu holds Pause Timeline for an Hour and Resume Timeline.
- To keep no copy, turn off Keep history in the Settings of Clipboard.
