# Draw your own view

A view is a SwiftUI file that draws a block of its own kind.

Use a view only for a look that [classes](../reference/classes.md) can't give, such as bars of your own. A view runs
inside Openspot, so only Swift draws one, and a crash in it quits Openspot.

## Draw a block in SwiftUI

Cups this week draws a bar for each day's cups of coffee, in your accent colour, with a cup that pulses. Name the file
in `views` of `spot.toml`:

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
    printf 'frame=\nclass=gap-inner\n\nweek=chart\nvalue=3\nvalue=1\nvalue=2\nclass=h-16\n'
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
give it. A view's name has no dot, so a kind that Openspot adds later, such as `chart.line`, never takes it.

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
| `spot.media(path)`                                     | An image or a video of your spot's folder.                              |
| `spot.loop(period:fill:path:)`, `spot.loop(period:stroke:width:path:)` | A shape that moves in a loop, drawn by macOS while the view shows. |
| `spot.tip(text)`, `spot.tipDelay`                      | A tip that shows on hover, and how long it waits.                      |
| `spot.columnGap`, `spot.rowGap`, `spot.columns`        | The gaps between cards, and how many columns a window holds.           |
| `SpotMetric(spot, value:, detail:, mark:, onSolid:)`   | A big number with its detail and an SF Symbol, laid out for the card's size. |

To have your editor check each member, run `openspot types cups`. It writes `Openspot.swift` beside the views.

## Take a click in a sheet

On a card, a view only draws. In a sheet, it takes clicks and keys. To run an action from a click, call `spot.send`
with a value, and declare the action of the block's id in `[actions]`.

A view that asks people for an action's outputs, such as a picker, ends that call with `spot.send`. The action's next
run answers [`out=`](../reference/protocol.md#the-answer).

## Fix a view that fails to build

Openspot builds the file with Apple's Command Line Tools the first time the view shows, and again when it changes. When
a view fails to build, its block shows its title and detail instead. The fault goes to `openspot check` and your
spot's log.

## See also

- [Lay out a sheet](../show/a-layout.md) places a view among other blocks.
- [Classes](../reference/classes.md) lists the looks that need no view.
