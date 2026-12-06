# Find what you copied

Clipboard History lists only what you copied. The Timeline lists what you copied and what your spots kept.

## Get back a copy

To open Clipboard History, search for Clipboard History and press Return. To open it from any app, set its key in
Settings › Clipboard History; it has none at first.

- Your copies show newest first, under a heading for each day, with your pinned copies on top.
- The copy before your last one is selected, so Return puts it back on the clipboard.
- The peek of the selected copy opens beside the list. Press `⌘P` to close it.
- The last item, Older in Timeline, opens your copies in the Timeline, grouped by day and week.
- Its keys are those of the Timeline below.
- Show in search, in its Settings, adds the three copies that best match your search to the panel's results.

## Find anything in the Timeline

To open the Timeline, press `⇧⌘Y` in the panel, type `/timeline`, or search for Timeline and press Return.

- Entries from the last six hours show as one item each.
- Older entries are grouped into an item for each part of today (Night, Morning, Afternoon and Evening), each day of this
  week, Last week, and each week before. Each group shows how many copies it holds and the apps they came from. Press
  `⌘P` on it to see its newest entries, or Return to open them all.
- When you search, each match shows as its own item, with the best match first within each day.
- The Timeline keeps each entry as long as Keep for in its Settings says, 30 days by default.

| Key        | Does                                                                  |
| ---------- | --------------------------------------------------------------------- |
| Return     | Copies the entry.                                                     |
| `⌘` Return | Pastes the entry into the app you were in.                            |
| `⌘⌫`       | Forgets the entry. Click the message that appears to put it back.     |
| `⌘K` Pin   | Keeps the entry above the rest, under Pinned, as long as you like. Unpin lets Keep for take it again. |
| `⌘1`–`⌘9`  | Copies the entry with that number. Hold `⌘` to see the numbers.       |

Press Tab on an entry to hand it to a spot that takes it, such as Translate for text. Its `⌘K` menu lists the same spots
after Copy, Paste and Forget.

## Narrow the list

To keep only some entries, type a filter:

| Word                         | Keeps                                                          |
| ---------------------------- | -------------------------------------------------------------- |
| `spot:notes`                 | The entries of one spot.                                       |
| `since:2h`                   | The entries of that age, such as `30m`, `2h` or `7d`, or today. |
| `sort:oldest`, `sort:newest` | Every entry, by time in that order, also as you search.        |
| `is:session`                 | Your sessions, which no other filter lists. Same as `tag:session`. |
| `tag:work`, `-tag:work`      | The entries with a tag, or every entry without it.             |
| `on:2026-11-26`              | The entries of a day, a part of it, such as `2026-11-26-morning`, or a week, such as `2026-W48`. |

- A filter works as you type it. `spot:cli` already keeps Clipboard, and `is:s` your sessions.
- A filter that can't be right yet, such as `since:2`, keeps everything until you finish it.
- While you type a filter such as `spot:`, the Timeline lists what it can become under Filters. Press Return to choose
  one.
- Delete the filter to see every entry again.

## Go back to a session

`is:session` lists your sessions, and Recent Sessions opens the Timeline with it typed. Press Return on a session to
open it again as it was, with its sheets and text. Press `⇧⌘[` to go back from there. A session of the same sheet moves up
instead of showing twice.

## See why a spot failed

When a spot fails, the Timeline keeps its stdin, stdout, stderr and exit code.

- To see the failures, click the warning sign on a card, or its failure message.
- Failures show only under `spot:<id>` or `tag:failure`. Press Return to copy one.
- A failure that repeats stays one entry.
- Press `⌘K` on a failure to copy a prompt that asks AI to fix the spot, or to edit the spot.

## What the Timeline keeps

- The Clipboard spot keeps each copy, even while the panel is closed. It keeps nothing that a password manager copied.
- It keeps its own copy of a picture, or a file up to 25 MB, so the entry still pastes after you delete the file.
- The same text copied again, from any app, moves its entry to the top instead of adding another one.
- Each copy shows the icon of the app you copied it from. A copied picture shows itself, and a copied colour, such as
  `#ff3b30`, shows a square of that colour.
- macOS doesn't tell apps when the clipboard changes, so Openspot checks for new copies. It checks every half second
  while the panel shows, every quarter of a second while you use the Mac, and every 10 seconds after half a minute with no key press
  or click. It checks at once when another app comes to the front, and not at all while the screen sleeps or is locked.

## Change the Timeline

- In the Timeline's Settings, set Keep for, and the hours when morning, afternoon and evening start: 5:00, 12:00 and
  17:00 by default.
- Show in search adds the three newest entries that match your search below the panel's other results.
- Its `⌘K` menu holds Pause Timeline for an Hour and Resume Timeline.
- To keep no copies, turn off Keep history in Clipboard's Settings.
