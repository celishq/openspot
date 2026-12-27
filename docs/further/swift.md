# Build a compiled spot

A spot can be a compiled program, such as one in Swift or Rust, when a script is too slow or you need a library of that
language. Openspot runs it as it runs a script, and `spot.toml` names the command that builds it.

Uptime says how long your Mac has been on, such as "Up for 52 hours".

`uptime.spot/spot.toml`:

```toml
main = "uptime"
build = "swiftc -O -target arm64-apple-macos15 uptime.swift -o uptime.arm64 && swiftc -O -target x86_64-apple-macos15 uptime.swift -o uptime.x86_64 && lipo -create uptime.arm64 uptime.x86_64 -output uptime"
macos = "15"
title = "Uptime"
icon = "clock.arrow.circlepath"
```

`uptime.spot/uptime.swift`:

```swift norun
import Foundation

let hours = Int(ProcessInfo.processInfo.systemUptime / 3600)
if CommandLine.arguments.dropFirst().first == "show" {
    print("item=uptime\ntitle=Up for \(hours) hours")
}
```

The command builds for Apple silicon and Intel, then joins the two with `lipo`, since a share ships a universal binary. A
longer one reads better in a Makefile, with `build = "make"`. In Rust, `cargo build --target` builds for each CPU, and `lipo`
joins them the same way.

`macos` names the oldest macOS the program runs on, the same as in `-target`; see
[The macOS a spot needs](../reference/spot-toml.md#the-macos-a-spot-needs).

## Build it after each edit

Loading a spot never runs `build`, so the panel never waits on a compiler. After each edit, build the spot, then run it as
the panel does:

```sh
openspot spot build uptime
openspot spot run uptime show
```

The build needs the language's own tools, such as Apple's Command Line Tools for `swiftc`, which `xcode-select --install`
installs. [The program](../reference/spot-toml.md#the-program) has the rules of `build`, of a share and of a fork.

## Call openspot from a program

To do more than print its answer, your program runs `openspot` commands, as a script does. Start each one with
`posix_spawn`, not `Process`: Openspot knows your run by its process group, and `Process` starts a group of its own
([The link](../reference/protocol.md#the-link)).

In Swift, copy [`openspot.swift`](https://github.com/celishq/openspot/blob/main/examples/shot.spot/sources/openspot.swift),
which every Swift spot of Openspot uses. Then `openspot(["notify", "Done"])` shows a toast, and
`openspot(["pipe", "in"]).output` gives the bytes that the call hands your action.

## See also

- [Draw your own view](views.md) draws a block in SwiftUI. A view is a file that Openspot builds, not a program.
- [Keep your spot running](staying.md) starts a program once and keeps it running.
