# What your spot shows

These commands change the sheet of your spot, show a notification and show live media in your views:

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

Selects an item of your sheet once your next frame shows. When the search hides the item, it clears the search.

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

`openspot notify [--work] [--action <name>] [--item <id>] [--detail <words>] [--icon <icon>] [--view <blocks>] [--id <id>] [--timeout <time>] [--title <words>] <title>...`

Needs no use. Works in a read. Any spot can run it.

Shows a notification of the words, or of your `--view`.

| Flag               | Is                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------- |
| `--id <id>`        | Its id. A later notification of your spot with the same id changes it in place.       |
| `--work`           | A spinner in place of the icon, and no time limit.                                    |
| `--action <name>`  | The action of your spot that a click runs, in place of opening your spot.             |
| `--item <id>`      | What the action acts on, which it gets as `input.openspot.item`. Needs `--action`.    |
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
- A spot plays 8 at once. One more ends with code 1.
- It runs only in a run of a spot.

</details>
