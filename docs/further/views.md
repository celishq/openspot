# Draw your own view

When classes can't draw what you need, such as bars of your own, a small SwiftUI file can. A view runs inside Openspot,
so a crash in it quits Openspot. Use one only when classes can't do the job.

Cups this week draws a bar for each day's cups of coffee in your accent colour, with a cup that pulses.

`cups.spot/spot.toml`:

```toml
main = "cups.sh"
title = "Cups this week"
icon = "chart.bar"
views = ["week.swift"]
```

`cups.spot/cups.sh`:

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

`cups.spot/week.swift`:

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

The file's name becomes a new kind of block, so `week.swift` draws `week=`. `spot` holds the block, the theme and whether the
view shows. Move only while `spot.isShown` is true. [Views](../reference/blocks.md#views) lists each member, and what a view
may not do, such as read a file or reach a site.

To have your editor check each member, run `openspot types cups`, which writes `Openspot.swift` beside the views. When a view
fails to build, `openspot check` says why.

A view is built for macOS 26. To let it run on an older one, set [`macos`](../reference/spot-toml.md#the-macos-a-spot-needs).

## Take a click in a sheet

On a card, a view only draws. In a sheet, it takes clicks and keys. To run an action from a click, call `spot.send(value)`,
and declare the action of the block's id, here `[actions.chart]`.

## Show live media

A view can show video as your program makes it, with no file. Pipe the video to
[`openspot media play`](../reference/commands-show.md#media-play) with a name:

```sh norun
openspot screen record start display - | openspot media play screen &
```

Then draw it by that name:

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

## See also

- [Lay out a sheet](../show/a-layout.md) places a view among other blocks.
- [Classes](../reference/classes.md) lists the looks that need no view.
