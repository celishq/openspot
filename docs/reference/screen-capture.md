# Screen capture

`openspot screen` writes each picture or recording to a file and prints its path. Your spot does the rest, such as a
copy or an upload. [The Mac](commands-mac.md#screen-shot) has each command. Here, Shot copies a picture:

```toml
title = "Shot"
icon = "camera.viewfinder"
uses = { screen = "Takes the picture.", clipboard = "Copies it." }
```

```sh
#!/bin/sh
file=$(openspot screen shot) || exit 1
[ -n "$file" ] || exit 0
openspot clipboard copy "$file" && openspot notify "Copied the picture."
```

## Sources

A source is one word that says what to capture. `openspot screen sources` prints each one as the id of an item, so your
spot can show them in its sheet and keep what people pick with `openspot setting`.

| Source                                  | Captures                                                  |
| --------------------------------------- | --------------------------------------------------------- |
| `display`, `display:<id>`               | A whole display.                                          |
| `window`, `window:front`, `window:<id>` | One window. `front` is the front window of the front app. |
| `area`, `area:<x>,<y>,<width>,<height>` | A part of one display.                                    |

- A source with no value lets people pick one of its kind. With no source, a drag picks an area, a click picks the
  window under the pointer, and a click where no window is picks the display. Escape cancels: the command prints nothing
  and ends with code 0.
- In an area, a number from 0 to 1, a percent or a fraction is a part of the main display, and any other number is
  points from its top left. So `area:0,0,1/2,1` is its left half. An area that doesn't lie on one display fails.
- A capture never shows a window of Openspot.

## Inputs

A recording takes inputs after its source:

| Input                   | Records                                                                          |
| ----------------------- | -------------------------------------------------------------------------------- |
| `mic`, `mic:<id>`       | A microphone, into the sound of the video. `mic` is the one that macOS uses now. |
| `system`                | The sound of the Mac, into the sound of the video, less Openspot's own sound.    |
| `camera`, `camera:<id>` | A camera, into its own file beside the video, such as `Talk.camera.mov`.         |

`--cursor` draws the pointer in a picture or a video.

## Events

`--events <file>` writes what the pointer and the keys do while it records, one JSON object on each line:

```json
{"type":"frame","width":1512,"height":982,"scale":2}
{"type":"move","t":0.016,"x":740.5,"y":402}
{"type":"down","t":1.2,"x":740.5,"y":402,"button":"left"}
{"type":"up","t":1.31,"x":740.5,"y":402,"button":"left"}
{"type":"key","t":2.04,"key":"s","modifiers":["cmd"]}
```

- The first line gives the size of the video in points and its pixels for each point. `t` is the second of the video,
  and `x` and `y` are points from its top left.
- A key needs Input Monitoring. The first recording with `--events` asks macOS for it, and until people allow it, the
  file has no keys.
- The file stops at 64 MB, and `screen record stop` says so.

## Files

- The extension of the file sets its format: `.png`, `.jpg` or `.heic` for a picture, and `.mp4` or `.mov` for a video.
- With no file, it goes to the folder where macOS keeps screenshots, with a name such as
  `Screenshot 2026-11-10 at 09.41.07.png` or `Screen Recording 2026-11-10 at 09.41.07.mp4`.
- `--format` names the format of a picture with no file. One that differs from the extension of a file fails.

## Pipes

With `-`, a picture goes to stdout, a PNG unless `--format` names another, and a recording streams there as fragmented
MP4 while it records:

```sh norun
set -o pipefail
openspot screen shot area - | pngquant - > small.png || exit 1
[ -s small.png ] || exit 0
openspot screen record start area mic - | ffmpeg -i - talk.webm
```

- A shell reports only the code of the last command, so start the script with `set -o pipefail`. Escape prints nothing,
  so check for empty output.
- `mic` and `system` go into a stream, and `--events` still writes its file. The camera needs a file, and a stream to a
  terminal fails.
- A view of your spot can show the stream as it records; see [`media play`](commands-show.md#media-play).

## Recordings and permissions

- One recording runs at a time. It goes on after the call that started it ends, until `openspot screen record stop` or,
  for a stream, until its reader quits. A stream cut at any point plays up to its last second.
- When macOS doesn't allow a capture, the command fails, with `link=` to its pane in System Settings: Screen Recording,
  Microphone or Camera. With `-`, that line goes to stderr, so the next command in the pipe gets no text.
