# What your spot shows

These commands change the sheet of your spot and show a notification:

```sh
openspot route push details --title Details
openspot select build-42
openspot notify Saved.
```

## The sheet

### route push

`openspot route push <route> [--title <words>] [--replace] [--query <text>]`

Pushes another sheet of your spot over the sheet. Fails in a read.

- `<route>` can be any name.
- `--replace` takes the place of the sheet that shows.
- `--query` types the text in its field.

### route back

`openspot route back [--root]`

Goes back one sheet, or with `--root` to the first. Fails in a read.

### route close

`openspot route close`

Takes each sheet of your spot off, back to the sheet that opened it or to the panel. Fails in a read.

### select

`openspot select <item>`

Selects an item of your sheet once your next frame shows. Works in a read.

### spot open

`openspot spot open <id> [--select] [--query <text>]`

Opens the panel on a spot, as a new flow, or its window. Fails in a read.

- `--select` only selects its card on the panel.
- `--query` types the text in the field of its sheet, and `show` gets it as `input.openspot.query`.
- An `openspot.spot.install` handler opens nothing while a sheet or a form shows.

### spot push

`openspot spot push <id> [page] [--replace] [--title <words>]`

Pushes a spot, or a sheet of it, over the flow that shows, or opens the panel on it when no sheet shows. Fails in a
read.

### spot pop

`openspot spot pop <id> [--all]`

Goes back one sheet of a spot that shows, or with `--all` to its first sheet. Fails in a read.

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

### notify

`openspot notify [--id <id>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] <title>...`

Shows a notification of the words, or of the frame on stdin. Works in a read.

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

### notify --remove

`openspot notify --remove <id>`

Takes your notification with the id away.
