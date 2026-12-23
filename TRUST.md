# Trust in Openspot

Your data can leak only when one spot both reads it and sends it. So Openspot lets a spot read your things or send to
the internet, but not both, unless it names each folder it reads and each site it sends to. You see that before you add
it.

## What each level means

Openspot works out each spot's level from its `spot.toml`, and the sandbox holds the spot to it. The level shows first
when you review a spot, on its page and on its tile in the Store.

| Level                       | What it means                                                                              |
| --------------------------- | ------------------------------------------------------------------------------------------ |
| Stays on Your Mac           | It can't send anything. It may read what it names, such as a folder, your clipboard or your screen, and says when. |
| Sends Only What You Give It | It can reach the internet, or only the sites it names. It can't read your files.           |
| ⚠︎ Shares Your Data         | It reads what it names and sends it to the sites it names.                                 |
| 🛡 Full Access              | It runs outside the sandbox and can do everything you can. Install it only if you trust the developer. |

Only Shares Your Data and Full Access carry a mark in the Store, so a mark always means a real risk.
`openspot check spots` fails on a spot that reads and can reach any site, so a spot that shares your data always names
where it goes.

A spot has Full Access when it names `full-access`, when it may back up or restore Openspot or install an update, or when
Openspot can't check [its own view](docs/further/views.md).

## What you give a spot

What you type, select, drop or paste into a spot, and a file or folder you pick in its Settings, counts as neither
reading nor sending. A spot that sends gets it, so give a spot only what you'd send to its site.

A spot that you added signs to the servers it names with your account, with no prompt, since you saw each one when you
added it. A program in Terminal signs with no prompt too.

A spot never gains power through another spot. Openspot refuses a call through a binding, and drops an event, between two
spots that together would read and send.

## What the levels don't cover

The levels guard what leaves your Mac. They don't guard against a spot that harms your Mac. A spot that stays on your
Mac can still delete files in a folder it may write to, start programs and read the files of the system.

A spot that shows its own window can make it look like another app's. Type a password only into a window you trust.

Openspot can't check a program it can't show as text, such as a compiled spot. The review says so, and says that such a
file can do everything you can.

## How Openspot holds a spot to its level

- **The sandbox** limits what each spot reads, writes and reaches. A use the spot didn't name fails. See
  [The sandbox](docs/reference/sandbox.md).
- **The review** shows what a spot can do, from its code, before you add it or take an update that asks for more. See
  [Check a spot before you add it](docs/use/review.md).
- **The signature** names who made each version, and shows that its files are the ones they signed. See
  [Who made a spot](docs/use/review.md#who-made-a-spot).

Openspot doesn't stop you with questions in daily use. When a spot needs a permission from macOS, such as Screen
Recording, it asks when you press the spot; see [Let a spot use what it needs](docs/use/change-settings.md#let-a-spot-use-what-it-needs).
