# Find what you copied

Clipboard hands what you just copied to a spot, and keeps your copies so you can paste them again later. It's off
until you turn it on. While it's off, Openspot never reads your clipboard.

To turn it on, open the Hub, select Clipboard, which is marked Off, and turn on Use Clipboard. To stop it, turn it off
again. What it kept stays in the Timeline until Keep history ends.

Once it's on, Clipboard works in two places:

- In the panel, what you copied in the last 2 minutes shows beside the search field. To hand it to a spot, press Tab; see
  [Hand what you work on to a spot](hand-to-a-spot.md).
- In any app, `⌥⌘V` lists your copies under your text cursor.

To use only the first, set Keep history to Never.

Two places list your copies. Clipboard lists only what you copied. The Timeline lists what you copied, and what your
spots kept.

## Get back a copy

To get back a recent copy, press `⌥⌘V` in any app, or search for Clipboard and press Return. The float opens
under your text cursor.

Your nine newest copies show newest first. The copy before your last one is selected, so Return puts it back on the
clipboard. To find an older copy, type its words, or open the Timeline.

- The peek of the selected copy opens beside the list. To close it, press `⌘P`.
- To paste as you type, hold `⌥⌘` and press `V` until the copy you want is selected, then let go to paste it. After
  the last item, the next press goes back to the first. Press `⌥⌘V` once to keep the float open.
- To see older copies, choose the last item, Older in Timeline. It opens the Timeline window with only your copies.
- To see copies in the panel's results, turn on Show in search in Clipboard's Settings. The three copies that
  best match your search show there.

| Key        | Does                                                                  |
| ---------- | --------------------------------------------------------------------- |
| Return     | Copies the copy.                                                      |
| `⌘` Return | Pastes the copy into the app you were in.                             |
| `⌘⌫`       | Forgets the copy. Click the toast that appears to put it back.        |
| `⌘1`–`⌘9`  | Copies the copy with that number. Hold `⌘` to see the numbers.        |

## Look back in the Timeline

To see what you copied, and what your spots kept, over the last week, open the Timeline. To open it, press `⇧⌘Y` in the
panel, type `/timeline`, or search for Timeline and press Return. It opens in a window of its own. The first time,
it says what it keeps and how it keeps it safe; to go on, press Return. To see only what one
spot kept, press `⌘Y` on its card.

- The sidebar lists each entry, newest first, under a heading for each day. To find one, type in its search field. To
  see only one spot's entries, choose it in the filter menu at the top of the sidebar.
- The preview shows the selected entry: its text, image or files, then its app, its time and its kind.
- To move through the entries, press `↑` or `↓`. To copy the selected entry, press Return, or click Copy.
- To choose several entries, click them with `⌘` or `⇧`. They show as a stack, and Copy copies them all, one per line.
- To delete entries, select them and press `⌫`, or choose Delete in their Control-click menu. To put them back, press
  `⌘Z`.
- To lock the Timeline at once, click the lock in its toolbar. To see it again, click View Timeline and use Touch ID.

## Go back to a session

A session is one stretch of what you did in the panel, which Openspot keeps with its sheets and the text you typed. To
step back through your sessions, press `⇧⌘[`. A session of the same sheet moves up instead of showing twice.

## See why a spot failed

When a spot fails, the Timeline keeps what went in and out of it, and how it ended. To see the failures, click the warning
sign on a card, or its failure message.

- The warning sign opens the Timeline window with only that spot's entries. To copy a failure, press Return.
- A failure that repeats stays one entry.
- To fix the spot, press `⌘K` on a failure. Its menu copies a prompt that asks your coding agent to fix the spot, or edits the spot.

## Change the Timeline

- To choose how long your copies stay, set Keep history in Clipboard's Settings. It's 30 days by default.
- To stop keeping for a while, choose Pause Timeline for an Hour in its `⌘K` menu. Resume Timeline starts it again.
- To delete what you just copied or did, choose Delete the Last 15 Minutes in its `⌘K` menu. To keep it, click the toast
  before its ring empties.

## What the Timeline keeps

Clipboard keeps each copy, even while the panel is closed. It keeps nothing that a password manager copied.

- A copied secret, such as an API key, a token, a card number or an IBAN, shows masked, never shows in a search, and
  goes after an hour.
- To change the key of the float, set Float in Clipboard's Settings.
- To see where a copy came from, set Keep a picture of in its Settings to The window or The whole screen. It's None by
  default. Openspot asks for Screen Recording the first time.
- To choose how long it keeps a copy, set Keep history in its Settings: from Never to 365 days, 30 days by default.
  Never keeps no new copy. Keep for in the Timeline's Settings ends it sooner when it's shorter.
- It locks when Openspot starts and after 15 minutes that you don't look. To see your copies again, click View Timeline,
  or press Return on Your Timeline is locked in Clipboard, and use Touch ID or your login password.
- It encrypts each copy with a key that only your Mac keeps, so other apps and your backups can't read it. A long text,
  a picture and a file stay as they are for now.
- It keeps its own copy of a picture, or of a file up to 25 MB, so the entry still pastes after you delete the file.
- The same text copied again, from any app, moves its entry to the top instead of adding another one.
- Each copy shows the icon of the app you copied it from. A copied picture shows itself, and a copied colour, such as
  `#ff3b30`, shows a square of that colour.

### When a new copy shows up

macOS doesn't tell apps when the clipboard changes, so Openspot checks for new copies. It checks every half second
while the panel shows, every quarter of a second while you use the Mac, and every 10 seconds after half a minute with no
key press or click. It checks at once when another app comes to the front, and not at all while the screen sleeps or is
locked.
