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
| `raise`  | Puts an alert on top of the panel.          |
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
openspot notify --id backup < backup.frame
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

`openspot notify [--id <id>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] <title>...`

Needs no use. Works in a read. Any spot can run it.

Shows a notification of the words, or of the frame on stdin.

| Flag               | Is                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------- |
| `--id <id>`        | Its id. A later notification of your spot with the same id changes it in place.       |
| `--work`           | A spinner in place of the icon, and no time limit.                                    |
| `--action <name>`  | The action of your spot that a click runs, in place of opening your spot.             |
| `--detail <words>` | A second, quieter line.                                                               |
| `--icon <icon>`    | An SF Symbol, an emoji or an image file of your spot, in place of your spot's icon.   |

- Put the flags before the words, which are the title.
- With no `--detail`, the first sentence is the title and the rest is the detail.
- `--work` lasts until `--remove` or your spot's next notification.
- A failure shows a warning sign in place of your spot's icon.

</details>

### notify with a frame

With no words, `notify` draws the frame on stdin, as `show` prints it. Here's `backup.frame` from above:

```ini
frame=
title=Backup at 72%

number=done
value=72
max=100
variant=ring
```

- It may use your spot's [views](../further/views.md).
- Its head takes `title`, `detail`, `icon` and `class`, and a flag wins over its key.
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
<summary><code>raise</code> — Puts an alert on top of the panel, and waits for the answer when it has buttons.</summary>

### raise

`openspot raise [--timeout <time>] [--from <name>]`

Needs no use. Fails in a read. Any spot can run it.

Shows the frame on stdin as an alert on top of the panel. Any program can run it, such as a coding agent or a script.
The card shows only what the program sends, in the default view or in one of its own.

With buttons, the alert asks: the command waits, then prints what the person answered.

```sh norun
openspot raise --from deploy.sh --timeout 10m <<'FRAME'
frame=
title=Promote build 412 to production?
detail=14 commits, 2 migrations.

field=comment
title=Comment

button=reject
title=Reject

button=approve
title=Approve
FRAME
```

It prints the button, then each field that holds something:

```text
button=approve
comment=Ship it
```

With no buttons, the alert only tells: the command ends at once with `0` and prints nothing. The alert stays until the
person dismisses it with `⌫` or its time runs out.

```sh norun
openspot raise --from CI <<'FRAME'
frame=
title=Nightly build passed
detail=412 tests in 6 minutes.
FRAME
```

With words and buttons alone, the alert takes the default view: the sender, the title, the detail, then the buttons. To
draw the whole card yourself, give the head a `class`. The card then shows your blocks alone:

```sh norun
openspot raise --from deploy.sh <<'FRAME'
frame=
title=Promote build 412?
class=gap-3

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
FRAME
```

| Flag               | Is                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------- |
| `--timeout <time>` | How long the alert stays, such as `90s`, `10m` or `2h`, and 24 hours at most. It's `1h` by default, or `24h` with no buttons. |
| `--from <name>`    | Who raises it, which the default view and the sheet show. An alert from a spot always takes the spot's name. |

- The head takes `title`, which it needs, `detail` and `class`. With a `class`, only the sheet shows the title and the detail.
- It takes up to three buttons, each with a `title`. The last one is the main button, which Return presses.
  With two or three, `⌫` presses the first one, so put the answer that says no there.
- A view of your own takes `text`, `number`, `picture`, `box` and `button` blocks, with the [classes](classes.md) of a
  card. A button there also takes `icon`, `class` and `parent`, and the foot of the panel shows its key.
- The card is as tall as what it shows, from one row to four. What doesn't fit is cut.
- It takes fields with their options, and each field needs a button, which sends it. A click on the words opens the
  fields in a sheet. With a choice or a `required=true` field, each button opens the sheet too, and only the main one has a key.
- It takes no `item`, switch, slider or SwiftUI view.
- `panel key` and `panel press` can't answer or dismiss an alert.
- An alert with buttons lives as long as the command. When you stop the command, the alert leaves the panel. One with no
  buttons outlives its command, but not a quit of Openspot.
- It ends with `0` for an answer, `4` when the person closes the alert, and `5` when the time runs out.
  [How a command ends](commands.md#how-a-command-ends) has the other codes.
- An alert with buttons goes before one without.
- The panel holds up to 20 alerts, and the next one fails. One with buttons takes the place of the oldest one without.
- It makes no sound and shows no notification. To call the person to the panel, run [`notify`](#notify) too.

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
