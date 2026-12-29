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

## What each command needs

| Command           | Use  | In a read | Who      |
| ----------------- | ---- | --------- | -------- |
| `route push`      | None | Fails     | Any spot |
| `route back`      | None | Fails     | Any spot |
| `route close`     | None | Fails     | Any spot |
| `select`          | None | Works     | Any spot |
| `spot open`       | None | Fails     | Any spot |
| `spot push`       | None | Fails     | Any spot |
| `spot pop`        | None | Fails     | Any spot |
| `notify`          | None | Works     | Any spot |
| `notify --remove` | None | Works     | Any spot |
| `media play`      | None | Works     | Any spot |

## The sheet

<details>
<summary><code>route push</code> — Pushes another sheet of your spot.</summary>

### route push

`openspot route push <route> [--title <words>] [--replace] [--query <text>]`

- `<route>` is any name you choose.
- `--replace` takes the place of the sheet that shows, with no motion. The sheet keeps what it shows until your spot answers, unless an answer [carried](blocks.md#sheets-an-answer-carries) the new one.
- `--query` types the text in its field.

</details>

<details>
<summary><code>route back</code> — Goes back one sheet, or to the first.</summary>

### route back

`openspot route back [--root]`

`--root` goes to the first.

</details>

<details>
<summary><code>route close</code> — Takes each sheet of your spot off.</summary>

### route close

`openspot route close`

The sheet that opened it shows again, or the panel.

</details>

<details>
<summary><code>select</code> — Selects an item of your sheet.</summary>

### select

`openspot select <item>`

It takes effect once your next frame shows. When the search hides the item, it clears the search.

</details>

<details>
<summary><code>spot open</code> — Opens the panel on a spot.</summary>

### spot open

`openspot spot open <id> [--select] [--query <text>]`

- It starts a new flow. `--select` only selects the spot's card on the panel.
- `--query` types the text in the field of its sheet, and `show` gets it as `input.openspot.query`.
- An `openspot.spot.install` handler opens nothing while a sheet or a form shows.

</details>

<details>
<summary><code>spot push</code> — Pushes a spot over the flow that shows.</summary>

### spot push

`openspot spot push <id> [page] [--replace] [--title <words>]`

`page` names a sheet of the spot. When no sheet shows, it opens the panel on the spot.

For a spot that you don't have and the Store does, it opens the spot's page in the Store. A run that no person started
fails instead.

</details>

<details>
<summary><code>spot pop</code> — Goes back one sheet of a spot.</summary>

### spot pop

`openspot spot pop <id> [--all]`

`--all` goes to its first sheet.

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
- The newest shows, and up to 20 wait in line.
- It stays while the pointer is over it, and its time starts again when the pointer leaves. A click closes it.

<details>
<summary><code>notify</code> — Shows a notification.</summary>

### notify

`openspot notify [--work] [--failure] [--action <name>] [--item <id>] [--detail <words>] [--icon <icon>] [--view <blocks>] [--id <id>] [--timeout <time>] [--sound <sound>] [--title <words>] <title>...`

| Flag               | Is                                                                                                           |
| ------------------ | ------------------------------------------------------------------------------------------------------------ |
| `--id <id>`        | Its id. A later notification of your spot with the same id changes it in place.                              |
| `--work`           | A spinner in place of the icon, until `--remove` or your spot's next notification, whatever its `--timeout`. |
| `--failure`        | A warning sign in place of your spot's icon, for what didn't work. Not with `--work`.                        |
| `--action <name>`  | The action of your spot that a click runs, in place of opening your spot.                                    |
| `--item <id>`      | What the action acts on, which it gets as `input.openspot.item`. Needs `--action`.                           |
| `--detail <words>` | A second, quieter line. Without it, the first sentence is the title and the rest is the detail.              |
| `--icon <icon>`    | An SF Symbol, an emoji, a [logo](logos.md) or an image file of your spot, in place of your spot's icon.      |
| `--title <words>`  | The title, in place of the words at the end.                                                                 |
| `--view <blocks>`  | [Blocks](blocks.md) to draw in place of the words.                                                           |
| `--timeout <time>` | How long it stays, such as `90s` or `10m`: 5 seconds by default, and 24 hours at most.                       |
| `--sound <sound>`  | The sound it plays: `default`, a macOS sound, such as `Basso`, or an audio file of your spot. Without it, it's silent. |

- Put the flags before the words.
- `--sound` needs `sound = {}` under [`[settings]`](spot-toml.md#settings). `default` is the sound people chose in Settings. A sound
  you name plays in its place, but never over what they chose for your spot, and never when their Sound is None.
- The sound ends when the notification leaves. One that repeats stops after 5 minutes.
- A run that fails shows the same warning sign as `--failure`.

</details>

### notify with a view

`--view` draws your blocks. Here's `backup.blocks` from above:

```ini
number=done
value=72
max=100
variant=ring
```

- It may use your spot's [views](../further/views.md), and a `notification:` class applies only there.
- With no words and no `--view`, `notify` draws the [frame](blocks.md) on stdin. Its head takes `title`, `detail`,
  `icon` and `class`, and a flag wins over its key.
- A button in it does nothing, because a click on the notification is one act.

<details>
<summary><code>notify --remove</code> — Takes a notification away.</summary>

### notify --remove

`openspot notify --remove <id>`

</details>

### Write a message

A notification or a failure line says what happened and what to do next, in one or two calm sentences.

- The title says what happened, and the detail adds one fact or the next step.
- Say what still worked, and the step that fixes the rest.
- Put each key in backticks.
- Keep it under 90 characters. A failure line of an attachment source shows in two lines at most.

| Instead of                    | Write                                                                                  |
| ----------------------------- | -------------------------------------------------------------------------------------- |
| `Oops! Something went wrong.` | `Openspot cannot find a screenshot.`                                                   |
| `Error 1: osascript failed.`  | ``Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in Accessibility.`` |

## Live media

<details>
<summary><code>media play</code> — Plays the video on stdin as live media.</summary>

### media play

`openspot media play <name>`

Each view of your spot that draws `spot.media("<name>")` shows the video as it comes. Here, a spot shows the screen as
it records:

```sh norun
openspot screen record start display - | openspot media play screen &
```

- Stdin holds fragmented MP4 with H.264 or HEVC video, or PNG or JPEG pictures one after another. Openspot shows the
  first video track, and skips sound.
- ffmpeg writes the MP4 with `-f mp4 -movflags frag_keyframe+empty_moov+default_base_moof`, and pictures with
  `-f image2pipe`, such as `-f image2pipe -c:v mjpeg`. `-re` sends a file at its own speed.
- A view skips a picture it has no time to draw. While no view shows the media, Openspot doesn't read stdin, so the
  program that writes it waits. A view that shows again starts at the last full picture.
- It ends when stdin ends or your spot's run ends, and the view then shows nothing. With `&`, it's your spot's job; see
  [How a run ends](protocol.md#how-a-run-ends).
- A picture or a part of the video over 16 MB, video of another codec, or bytes of another kind end it with code 1. So
  does a ninth live media of one spot.
- A name has no dot and no slash. A new `media play` of a name ends the one before it.

</details>
