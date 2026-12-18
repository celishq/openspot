# Draw your own view

Classes cover most looks. When they can't draw what you need, such as bars of your own, a small SwiftUI file can. A view
runs inside Openspot, so a crash in it quits Openspot. Use one only when classes can't do the job.

The examples on this page come from Cups this week, a spot that draws a bar for each day's cups of coffee, in your accent
colour, with a cup that pulses.

## Draw a block in SwiftUI

Cups this week is a script plus one file that draws. Name the SwiftUI file in `views` of `spot.toml`:

```toml
main = "cups.sh"
title = "Cups this week"
icon = "chart.bar"
views = ["week.swift"]
```

The file's name becomes a new kind of block, so `week.swift` gives `week=`. Your script prints that block like any
other, with `parent` and `class`:

```sh
#!/bin/sh
case "$1" in
  show)
    cat <<EOF
frame=
class=gap-inner

week=chart
value=3
value=1
value=2
class=h-16
EOF
    ;;
esac
```

`week.swift` holds one `struct SpotView` with `let spot: SpotInput`, and no code at the top level:

```swift
import SwiftUI

struct SpotView: View {
    let spot: SpotInput

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(spot.all("value").enumerated()), id: \.offset) { _, cups in
                RoundedRectangle(cornerRadius: 4)
                    .fill(spot.accent)
                    .frame(width: 28, height: 16 * CGFloat(Int(cups) ?? 0))
            }
            Spacer()
            Image(systemName: "cup.and.saucer.fill")
                .symbolEffect(.pulse, isActive: spot.isShown)
        }
        .padding(spot.inset)
    }
}
```

![Cups this week: three bars of 3, 1 and 2 cups in the accent colour, and a cup at the end](../images/cups-week.png)

`spot.all("value")` gives each `value=` line of `week=chart`, so three bars show. The view fills the room its classes
give it. A view's name follows the rules of [Names](../reference/spot-toml.md#names).

## Read the block and the theme

`spot` holds the view's block, the theme and the state of its card:

| Member                                                 | Is                                                                     |
| ------------------------------------------------------ | ---------------------------------------------------------------------- |
| `spot["key"]`, `spot.all("key")`                       | The last value of a key of the view's block, and each value.          |
| `spot.send(value)`                                     | Runs the action of the block's id, such as `cups.sh chart`, with `value` as `input.openspot.value`. `[actions]` declares it. |
| `spot.answers`                                         | A count that changes each time an answer of your script reaches the view. |
| `spot.isShown`                                         | Whether the view shows now. Move only while it's true.                 |
| `spot.isOnSolid`                                       | Whether its card is solid, as while it runs. `spot.ink` then turns to the ink on solid. |
| `spot.close()`                                         | Closes the sheet, float or window the view is in.                      |
| `spot.size`, `spot.card`                               | The size of the view's room, and the size of its card, such as `.wide`. |
| `spot.accent`, `spot.ink`, `spot.secondary`            | The accent, the colour of words, and the opacity of a second line.     |
| `spot.inset`, `spot.corner`, `spot.font`               | The space a card keeps inside its edge, its corner, and its fonts.     |
| `spot.theme`                                           | Every value of the theme, such as `spot.theme.color.good`.             |
| `spot.items`, `spot.selection`                         | Each item of the frame, and the id of the selected one.                |
| `spot.media(path)`, `spot.media(name)`                 | An image or a video of your spot's folder, or the live media of a name. |
| `spot.loop(period:fill:path:)`, `spot.loop(period:stroke:width:path:)` | A shape that moves in a loop, drawn by macOS while the view shows. |
| `spot.tip(text)`, `spot.tipDelay`                      | A tip that shows on hover, and how long it waits.                      |
| `spot.columnGap`, `spot.rowGap`, `spot.columns`        | The gaps between cards, and how many columns a window holds.           |
| `SpotMetric(spot, value:, detail:, mark:, onSolid:)`   | A big number with its detail and an SF Symbol, laid out for the card's size. |

To have your editor check each member, run `openspot types cups`. It writes `Openspot.swift` beside the views.

## Show live media

A view can show video as your program makes it, with no file. Pipe fragmented MP4 of H.264 or HEVC, or PNG or JPEG
pictures one after another, to [`openspot media play`](../reference/commands-show.md#media-play) with a name, and draw it with
`spot.media("<name>")`. Here, a view shows the screen as it records:

```sh norun
openspot screen record start display - | openspot media play screen &
```

```swift
import SwiftUI

struct SpotView: View {
    let spot: SpotInput

    var body: some View {
        spot.media("screen")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
```

ffmpeg writes such video too:

```sh norun
ffmpeg -re -i talk.mov -c:v libx264 -an -f mp4 -movflags frag_keyframe+empty_moov+default_base_moof - | openspot media play talk &
```

The view fits the newest picture in its room. It moves only while it shows, and while it doesn't, Openspot stops
reading, so the program that pipes the video waits.

## Take a click in a sheet

On a card, a view only draws. In a sheet, it takes clicks and keys, so Cups this week could add a cup when you click a
day.
To run an action from a click, call `spot.send` with a value, and declare the action of the block's id in `[actions]`.

A view that asks people for an action's outputs, such as a picker, ends that call with `spot.send`; see
[The answer](../reference/protocol.md#the-answer).

## Keep a view to drawing

A view only draws what its block gives it. Openspot checks each view before it builds it, and a view fails to build
when it:

- imports a module other than SwiftUI, Foundation, Observation or CoreGraphics
- reads or writes a file, such as with `FileManager` or `contentsOf`
- reaches a site, opens a link or a window, or uses the clipboard, such as with `URLSession`, `Link` or `openURL`
- starts a program, or reads the settings or the notifications of another app
- touches memory directly, such as with `unsafeBitCast` or `withUnsafeBytes`, or calls a function by its name, such as
  with `dlsym` or `@_silgen_name`

To show a picture, have your spot print it as base64 and make an `NSImage(data:)` of it. Your spot's program does the
rest, within what its `spot.toml` names.

## Fix a view that fails to build

To read why a view fails to build, run `openspot check`, or look
in your spot's log. [`views`](../reference/spot-toml.md#views) says when Openspot builds a view, and what shows while it
fails.

## See also

- [Lay out a sheet](../show/a-layout.md) places a view among other blocks.
- [Classes](../reference/classes.md) lists the looks that need no view.
