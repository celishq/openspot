# Trust in Openspot

Your data can leak only when one spot both reads it and sends it. So a spot names what it reads and where it sends, and
Openspot tells you once, before you add it. After that, everything it named works without a prompt.

## What each level means

Openspot works out each spot's level from its `spot.toml`, and the sandbox holds the spot to it. The level shows first
when you review a spot, on its page and on its tile in the Store.

| Level                       | What it means                                                                              |
| --------------------------- | ------------------------------------------------------------------------------------------ |
| Sees Only What You Give It  | It reads nothing of yours. It can open links, and may send what you give it to the internet or to the sites it names. |
| Stays on Your Mac           | It reads what it names, such as a folder, your clipboard or your screen, and can't send it. |
| ⚠︎ Shares Your Data         | It reads what it names, and sends it to the sites it names or opens links that can carry it. |
| 🛡 Full Access              | It runs outside the sandbox and can do everything you can. Install it only if you trust the developer. |

Only Shares Your Data and Full Access carry a mark in the Store. Before you add a spot that shares your data, its page
says how in one sentence, such as "Can read your calendars and send what it reads to example.com, only when you use it."

A spot has Full Access when it names `full-access`, when it may back up or restore Openspot or install an update, or when
Openspot can't check [its own view](docs/further/views.md).

## What you give a spot

What you type, select, drop or paste into a spot, and a file or folder you pick in its Settings, counts as neither
reading nor sending. So does your clipboard, when a spot gets it only as you press a button for it. A spot that sends gets it, so give a spot only what you'd send to its site.

A spot that you added authorizes as you to the servers it names, with no prompt, since you saw each one when you added
it. A program in Terminal does so with no prompt too.

Two spots that work together can share your data even when neither does alone. The first time that could happen, Openspot
holds the call and asks you. Click the toast to let the two work together. It doesn't ask about them again.

## What the levels don't cover

The levels guard what leaves your Mac. They don't guard against a spot that harms your Mac. A spot that stays on your
Mac can still delete files in a folder it may write to, start programs and read the files of the system.

A spot that shows its own window can make it look like another app's. Type a password only into a window you trust.

Openspot can't check a program it can't show as text, such as a compiled spot. The review says so, and says that such a
file can do everything you can.

A spot that stays on your Mac can still write a web page and open it in your browser, and that page can send what the spot
put in it.

## See also

- [Check a spot before you add it](docs/use/review.md) says what the review shows, and who made a spot.
- [Let a spot use what it needs](docs/use/change-settings.md#let-a-spot-use-what-it-needs) allows a permission from macOS.
- [The sandbox](docs/reference/sandbox.md) lists what each spot can reach.
