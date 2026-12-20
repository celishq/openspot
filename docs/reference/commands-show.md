# What your spot shows

These commands change the sheet of your spot, show a notification, ask a person and show live media in your views:

```sh
openspot route push details --title Details
openspot select build-42
openspot notify Saved.
```

| Noun     | Does                                        |
| -------- | ------------------------------------------- |
| `route`  | Moves through the sheets of your spot.      |
| `select` | Selects an item of your sheet.              |
| `spot`   | Opens, pushes and pops the sheet of a spot. |
| `notify` | Shows and removes notifications.            |
| `alert`  | Puts an alert on the Alerts card.           |
| `media`  | Plays live media.                           |

## The sheet

<details>
<summary><code>route push</code> — Pushes another sheet of your spot.</summary>

### route push

`openspot route push <route> [--title <words>] [--replace] [--query <text>]`

Needs no use. Fails in a read. Any spot can run it.

Pushes another sheet of your spot over the sheet.

- `<route>` can be any name.
- `--replace` takes the place of the sheet that shows.
- `--query` types the text in its field.

</details>

<details>
<summary><code>route back</code> — Goes back one sheet, or to the first.</summary>

### route back

`openspot route back [--root]`

Needs no use. Fails in a read. Any spot can run it.

Goes back one sheet, or with `--root` to the first.

</details>

<details>
<summary><code>route close</code> — Takes each sheet of your spot off.</summary>

### route close

`openspot route close`

Needs no use. Fails in a read. Any spot can run it.

Takes each sheet of your spot off, back to the sheet that opened it or to the panel.

</details>

<details>
<summary><code>select</code> — Selects an item of your sheet.</summary>

### select

`openspot select <item>`

Needs no use. Works in a read. Any spot can run it.

Selects an item of your sheet once your next frame shows.

</details>

<details>
<summary><code>spot open</code> — Opens the panel on a spot.</summary>

### spot open

`openspot spot open <id> [--select] [--query <text>]`

Needs no use. Fails in a read. Any spot can run it.

Opens the panel on a spot, as a new flow.

- `--select` only selects its card on the panel.
- `--query` types the text in the field of its sheet, and `show` gets it as `input.openspot.query`.
- An `openspot.spot.install` handler opens nothing while a sheet or a form shows.

</details>

<details>
<summary><code>spot push</code> — Pushes a spot over the flow that shows.</summary>

### spot push

`openspot spot push <id> [page] [--replace] [--title <words>]`

Needs no use. Fails in a read. Any spot can run it.

Pushes a spot, or a sheet of it, over the flow that shows, or opens the panel on it when no sheet shows.

</details>

<details>
<summary><code>spot pop</code> — Goes back one sheet of a spot.</summary>

### spot pop

`openspot spot pop <id> [--all]`

Needs no use. Fails in a read. Any spot can run it.

Goes back one sheet of a spot that shows, or with `--all` to its first sheet.

</details>

## A notification

A notification shows your spot's words even when the panel is closed.

```sh
openspot notify Saved.
openspot notify --id upload --action open-uploads --detail "Click to see them." Uploading 3 files.
openspot notify --id backup --view "$(cat backup.blocks)"
openspot notify --remove upload
```

- It doesn't show for a card people can see.
- By default, up to 20 wait in line, and the newest shows.
- Each leaves 5 seconds after it shows.
- While the pointer is over it, it stays, and its time starts again when the pointer leaves.
- A click closes it.

<details>
<summary><code>notify</code> — Shows a notification.</summary>

### notify

`openspot notify [--work] [--action <name>] [--detail <words>] [--icon <icon>] [--view <blocks>] [--id <id>] [--timeout <time>] [--title <words>] <title>...`

Needs no use. Works in a read. Any spot can run it.

Shows a notification of the words, or of your `--view`. [`alert`](#alert) takes the same title, detail, icon, view, id and time.

| Flag               | Is                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------- |
| `--id <id>`        | Its id. A later notification of your spot with the same id changes it in place.       |
| `--work`           | A spinner in place of the icon, and no time limit.                                    |
| `--action <name>`  | The action of your spot that a click runs, in place of opening your spot.             |
| `--detail <words>` | A second, quieter line.                                                               |
| `--icon <icon>`    | An SF Symbol, an emoji, a [logo](logos.md) or an image file of your spot, in place of your spot's icon.   |
| `--title <words>`  | The title, in place of the words at the end.                                          |
| `--view <blocks>`  | [Blocks](blocks.md) to draw in place of the words.                                    |
| `--timeout <time>` | How long it stays, such as `90s` or `10m`, and 24 hours at most. It's 5 seconds by default. |

- Put the flags before the words, which are the title.
- With no `--detail`, the first sentence is the title and the rest is the detail.
- `--work` lasts until `--remove` or your spot's next notification, whatever its `--timeout`.
- A failure shows a warning sign in place of your spot's icon.

</details>

### notify with a view

`--view` draws your blocks. Here's `backup.blocks` from above:

```ini
number=done
value=72
max=100
variant=ring
```

- It may use your spot's [views](../further/views.md).
- With no words and no `--view`, `notify` draws the [frame](blocks.md) on stdin. Its head takes `title`, `detail`, `icon` and
  `class`, and a flag wins over its key.
- A button in it does nothing, because a click on the notification is one act.
- A `notification:` class applies only there.

<details>
<summary><code>notify --remove</code> — Takes a notification away.</summary>

### notify --remove

`openspot notify --remove <id>`

Needs no use. Works in a read. Any spot can run it.

Takes your notification with the id away.

</details>

## An alert

<details>
<summary><code>alert</code> — Puts an alert on the Alerts card, and waits for the answer when it has buttons.</summary>

### alert

`openspot alert [--approve <words>] [--reject <words>] [--form <blocks>] [--from <name>] [--detail <words>] [--icon <icon>] [--view <blocks>] [--id <id>] [--timeout <time>] [--title <words>] [<title>]`

Needs no use. Fails in a read. Any spot can run it.

Shows an alert on the Alerts card, first on the panel. Any program can run it, such as a coding agent or a script.

With buttons, the alert asks: the command waits, then prints the button that the person pressed.

```sh norun
openspot alert --from deploy.sh --timeout 10m \
  --title "Promote build 412 to production?" --detail "14 commits, 2 migrations." \
  --approve Promote --reject Cancel
```

```text
button=approve
```

With no buttons, the alert only tells: the command ends at once with `0` and prints nothing. The alert stays until the
person dismisses it with `⌫` or its time runs out.

```sh norun
openspot alert --from CI --title "Nightly build passed" --detail "412 tests in 6 minutes."
```

| Flag                  | Is                                                                                 |
| --------------------- | ---------------------------------------------------------------------------------- |
| `--title <words>`     | What it asks or tells. It's always needed. One quoted title with no flag does the same. |
| `--detail <words>`    | A second, quieter text.                                                            |
| `--icon <icon>`       | An SF Symbol, an emoji, a [logo](logos.md) or an image file, beside the words of the default view.     |
| `--approve <words>`   | The title of the main button, which Return presses. It answers `button=approve`.   |
| `--reject <words>`    | The title of the other button, which `⌫` presses. It answers `button=reject`, and needs `--approve`. |
| `--form <blocks>`     | The [fields](blocks.md#fields) to fill in, with their options. They open in a sheet. |
| `--view <blocks>`     | The whole card, in place of the default view.                                      |
| `--id <id>`           | Its id. A later call with the same id changes it in place.                         |
| `--timeout <time>`    | How long it stays, such as `90s`, `10m` or `2h`, and 24 hours at most. It's `1h` by default, or `24h` with no buttons. |
| `--from <name>`       | Who sends it, which the default view and the sheet show. An alert from a spot always takes the spot's name. |

- [`alert list`](#alert-list), [`alert answer`](#alert-answer) and [`alert close`](#alert-close) let a spot draw and
  answer alerts, as the Alerts spot does.
- When you stop a command that waits, its alert leaves. One with no buttons outlives its command, but not a
  quit of Openspot.
- It ends with `0` for an answer, `4` when the person closes the alert, and `5` when the time runs out.
  [How a command ends](commands.md#how-a-command-ends) has the other codes.
- An alert with buttons goes before one without.
- Up to 20 alerts wait, and the next one fails. One with buttons takes the place of the oldest one without.
- It makes no sound. It shows a notification only while the Alerts card is off the panel. To call the person to the
  panel, run [`notify`](#notify) too.

</details>

### alert with a form

`--form` takes `field` blocks, and needs `--approve`, which sends them:

```sh norun
openspot alert --title "Two contacts have the same email" --approve Send --form "
field=answer
type=choice

option=merge
parent=answer
title=Merge them

option=keep
parent=answer
title=Keep both
"
```

It prints the button, then each field that holds something:

```text
button=approve
answer=merge
```

- Each button opens the form, and Save sends that button with the fields.
- With a choice or a `required=true` field, only `--approve` has a key.

### alert with a view

`--view` draws the card from your [blocks](blocks.md) alone, buttons too:

```sh norun
openspot alert --id deploy --title "Promote build 412?" --view "
text=head
class=font-title
value=Promote build 412?

number=errors
title=Error rate
value=12
max=100
unit=%
variant=bar

box=row
class=flex-row gap-2

button=reject
parent=row
title=Reject

button=approve
parent=row
title=Approve
"
```

- It holds its own buttons, up to three, in place of `--approve` and `--reject`. The last one is the main one, which
  Return presses, and with two or three, `⌫` presses the first.
- It takes `text`, `number`, `picture`, `box` and `button` blocks, with the [classes](classes.md) of a card. A button
  takes `title`, `icon`, `class` and `parent`, and the hint shows its key.
- It takes no `item`, switch, slider or SwiftUI view.
- The card is one to four rows tall, more for more blocks. What doesn't fit is cut.
- To send what a script prints, write `--view "$(./card.sh)"`.

### alert again with the same id

To change an alert while it shows, such as when the error rate moves, send it again with its `--id`:

```sh norun
openspot alert --id deploy --title "Promote build 412?" --view "$(./card.sh)"
```

- The later call gives the whole alert again. It ends at once, and the first call keeps waiting and gets the answer.
- With no `--timeout`, the time left stays as it was.
- When no call waits for the alert and the later one gives it buttons, the later one waits.
- The alerts of a spot have ids of their own. Programs outside a spot share theirs.

<details>
<summary><code>alert --remove</code> — Takes an alert away.</summary>

### alert --remove

`openspot alert --remove <id>`

Needs no use. Works in a read. Any spot can run it.

Takes your alert with the id away. A call that waits for its answer ends with `1`.

</details>

<details>
<summary><code>alert list</code> — Prints each alert that waits on the panel.</summary>

### alert list

`openspot alert list [--json]`

Needs `app`. Works in a read. Any spot can run it.

Prints each alert as an item, in the order the Alerts card shows them, with every fact its card needs:

```text
item=3f2a9c4e-8b1d-4e5f-9a7c-2d6b8e1f0a3c
title=Promote build 412 to production?
detail=14 commits, 2 migrations.
from=deploy.sh
waits=true
due=2026-12-20T15:40:00Z
left=540
button.reject=Cancel
shortcut.reject=backspace
button.approve=Promote
shortcut.approve=return
```

- `item` is the id that `alert answer` and `alert close` take.
- `waits=true` marks an alert that asks, `due` is when its time runs out, and `left` the seconds until then.
- Each `button.<id>` gives a button's title, in order, and `shortcut.<id>` its key.
- `icon` comes with `--icon`, `question=true` with a choice or a `required=true` field, `view` with `--view`, and
  `form` with `--form`, each as the alert's blocks.
- `notify=true` marks an alert from a [sender](#alert-sender-add) that notifies.
- `openspot.alert.change` reaches each spot that lists it in [`[on]`](spot-toml.md#on) when an alert comes, changes
  or leaves.

</details>

<details>
<summary><code>alert answer</code> — Answers an alert by its button.</summary>

### alert answer

`openspot alert answer <id> <button> [<field>=<value>...]`

Needs `app`. Fails in a read. Any spot can run it.

Answers the alert with the id, as a press of the button does, with the values of its form. The program that waits gets
the button and the fields, and the alert leaves.

- Only the first answer counts. A later one fails with `1`.
- It fails with `1` when the alert has no such button or field, or a `required=true` field is empty.

</details>

<details>
<summary><code>alert close</code> — Closes an alert with no answer.</summary>

### alert close

`openspot alert close <id>`

Needs `app`. Fails in a read. Any spot can run it.

Closes the alert with the id. The program that waits ends with `4`, and an alert with no buttons is dismissed.

</details>

<details>
<summary><code>alert sender add</code> — Makes a sender that sends you alerts from anywhere.</summary>

### alert sender add

`openspot alert sender add <name>`

Needs `app`. Fails in a read. Any spot can run it.

Makes a sender of your account with the name, and prints its token once, with the address that takes its alerts:

```text
token=7f3c…
url=https://api.openspot.sh/alerts/7f3c…
```

- Anything that has the token can send you an alert, so keep it as a secret. The server keeps only its hash.
- Once your account has a sender, this Mac reads its alerts when you open the panel and every minute.
- It fails with `1` when a sender already has the name, or when Openspot has no account.

</details>

<details>
<summary><code>alert sender list</code> — Prints each sender of your account.</summary>

### alert sender list

`openspot alert sender list [--json]`

Needs `app`. Works in a read. Any spot can run it.

Prints each sender as an item: `item=` its name, `made=` and `used=`, when it last sent, in ISO 8601, and `notify=true`
or `false`.

</details>

<details>
<summary><code>alert sender remove</code> — Revokes a sender.</summary>

### alert sender remove

`openspot alert sender remove <name>`

Needs `app`. Fails in a read. Any spot can run it.

Revokes the sender with the name. Its alerts leave, and its token answers `410` from then on.

</details>

<details>
<summary><code>alert sender notify</code> — Turns the notification of a sender on or off.</summary>

### alert sender notify

`openspot alert sender notify <name> on|off`

Needs `app`. Fails in a read. Any spot can run it.

With `on`, each alert of the sender shows a notification while the panel is closed. A new sender notifies.

</details>

## Live media

<details>
<summary><code>media play</code> — Plays video on stdin as live media.</summary>

### media play

`openspot media play <name>`

Needs no use. Works in a read. Any spot can run it.

Plays the video on stdin, as it comes, as the live media `<name>`, in each view of your spot that draws `spot.media("<name>")`. Here, a spot
shows the screen as it records:

```sh norun
openspot screen record start display - | openspot media play screen &
```

- Stdin holds fragmented MP4, or PNG or JPEG pictures one after another. Openspot tells them apart by the first bytes.
- Fragmented MP4 holds H.264 or HEVC video. `openspot screen record start display -` writes it, and so does ffmpeg with
  `-f mp4 -movflags frag_keyframe+empty_moov+default_base_moof`. Openspot shows the first video track, and skips sound.
- ffmpeg writes pictures with `-f image2pipe`, such as `-f image2pipe -c:v mjpeg`.
- The view shows each picture of the video as it arrives, and skips one it has no time to draw. Give ffmpeg `-re`
  to send a file at its own speed.
- While no view of the media shows, Openspot doesn't read stdin, so the program that writes it waits. A view that
  shows again starts at the last full picture of the video.
- It ends when stdin ends or when your spot's run ends, and the view then shows nothing. Started with `&`, it's your
  spot's job; see [How a run ends](protocol.md#how-a-run-ends).
- A picture or a part of the video over 16 MB, video of another codec, or bytes of another kind end it with code 1.
- A name has no dot and no slash. A new `media play` of a name ends the live media that played under it.
- It runs only in a run of a spot.

</details>
