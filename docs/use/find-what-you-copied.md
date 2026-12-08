# Find what you copied

Openspot keeps what you copy, so you can paste it again later.

Two places list it. Clipboard History lists only what you copied. The Timeline lists what you copied, and what your
spots kept.

## Get back a copy

You copied a link an hour ago, and three other things since. To get it back, open Clipboard History.

To open Clipboard History, search for Clipboard History and press Return. To open it from any app, set its shortcut in
Settings › Clipboard History; it has none at first.

Your copies show newest first, under a heading for each day, with your pinned copies on top. The copy before your last
one is selected, so Return puts it back on the clipboard.

- The peek of the selected copy opens beside the list. To close it, press `⌘P`.
- To see older copies, choose the last item, Older in Timeline. It opens your copies in the Timeline, grouped by day and
  week.
- Clipboard History takes the same keys as [the Timeline](#find-anything-in-the-timeline).
- To see copies in the panel's results, turn on Show in search in Clipboard History's Settings. The three copies that
  best match your search show there.

## Find anything in the Timeline

When what you want isn't a recent copy, such as something a spot kept, look in the Timeline. To open the Timeline, press
`⇧⌘Y` in the panel, type `/timeline`, or search for Timeline and press Return.

Entries from the last six hours show as one item each. Older entries are grouped into an item for each part of today
(Night, Morning, Afternoon and Evening), each day of this week, Last week, and each week before. Each group shows how
many copies it holds and the apps they came from. To see its newest entries, press `⌘P` on it. To open them all, press
Return.

When you search, each match shows as its own item, with the best match first within each day.

| Key        | Does                                                                  |
| ---------- | --------------------------------------------------------------------- |
| Return     | Copies the entry.                                                     |
| `⌘` Return | Pastes the entry into the app you were in.                            |
| `⌘⌫`       | Forgets the entry. Click the toast that appears to put it back.       |
| `⌘K` Pin   | Keeps the entry above the rest, under Pinned, as long as you like. Unpin lets Keep for take it again. |
| `⌘1`–`⌘9`  | Copies the entry with that number. Hold `⌘` to see the numbers.       |

To hand an entry to a spot that takes it, such as Snippets for text, press Tab on it. Its `⌘K` menu lists the same spots
after Copy, Paste and Forget.

## Narrow the list

A month of copies makes a long list. To keep only some entries, type a filter:

| Filter                       | Keeps                                                          |
| ---------------------------- | -------------------------------------------------------------- |
| `spot:notes`                 | The entries of one spot.                                       |
| `since:2h`                   | The entries of that age, such as `30m`, `2h` or `7d`, or today. |
| `sort:oldest`, `sort:newest` | Every entry, by time in that order, also as you search.        |
| `is:session`                 | Your sessions, which no other filter lists. Same as `tag:session`. |
| `tag:work`, `-tag:work`      | The entries with a tag, or every entry without it.             |
| `on:2026-11-26`              | The entries of a day, a part of it, such as `2026-11-26-morning`, or a week, such as `2026-W48`. |

- A filter works as you type it, so `spot:cli` already keeps Clipboard, and `is:s` your sessions.
- A filter that can't be right yet, such as `since:2`, keeps everything until you finish it.
- While you type a filter such as `spot:`, the Timeline lists what it can become under Filters. To choose one, press
  Return.
- To see every entry again, delete the filter.

## Go back to a session

Sometimes you want back more than a copy: the sheet you were on, and the text you typed in it. A session is one stretch
of what you did in the panel, which Openspot keeps with its sheets and text. To list your sessions, type `is:session`,
or choose Recent Sessions, which opens the Timeline with it typed.

To open a session again as it was, press Return on it. To go back from there, press `⇧⌘[`. A session of the same sheet
moves up instead of showing twice.

## See why a spot failed

When a spot fails, the Timeline keeps what went in and out of it, and how it ended. To see the failures, click the warning
sign on a card, or its failure message.

- Failures show only under `spot:<id>` or `tag:failure`. To copy one, press Return.
- A failure that repeats stays one entry.
- To fix the spot, press `⌘K` on a failure. Its menu copies a prompt that asks your coding agent to fix the spot, or edits the spot.

## Change the Timeline

- To choose how long the Timeline keeps an entry, set Keep for in its Settings. It's 30 days by default.
- To choose when morning, afternoon and evening start, set their hours in the same place: 5:00, 12:00 and 17:00 by
  default.
- To see entries in the panel's results, turn on Show in search. The three newest entries that match your search show
  below the other results.
- To stop keeping for a while, choose Pause Timeline for an Hour in its `⌘K` menu. Resume Timeline starts it again.
- To keep no copies at all, turn off Keep history in Clipboard's Settings.

## What the Timeline keeps

The Clipboard spot keeps each copy, even while the panel is closed. It keeps nothing that a password manager copied.

- It keeps its own copy of a picture, or of a file up to 25 MB, so the entry still pastes after you delete the file.
- The same text copied again, from any app, moves its entry to the top instead of adding another one.
- Each copy shows the icon of the app you copied it from. A copied picture shows itself, and a copied colour, such as
  `#ff3b30`, shows a square of that colour.

### When a new copy shows up

macOS doesn't tell apps when the clipboard changes, so Openspot checks for new copies. It checks every half second
while the panel shows, every quarter of a second while you use the Mac, and every 10 seconds after half a minute with no
key press or click. It checks at once when another app comes to the front, and not at all while the screen sleeps or is
locked.
