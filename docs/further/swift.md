# Build a compiled spot

A spot can be a compiled program, such as one in Swift or Rust, when a script is too slow or you need a library of that
language. Openspot runs it as it runs a script, and `spot.toml` names the command that builds it.

The examples on this page come from Uptime, a small Swift program that says how long your Mac has been on, such as "Up
for 52 hours".

## Build a Swift program

Uptime's `spot.toml` names the program in `main`, and the command line that makes it in `build`:

```toml
main = "uptime"
build = "swiftc -O -target arm64-apple-macos15 uptime.swift -o uptime.arm64 && swiftc -O -target x86_64-apple-macos15 uptime.swift -o uptime.x86_64 && lipo -create uptime.arm64 uptime.x86_64 -output uptime"
title = "Uptime"
icon = "clock.arrow.circlepath"
```

The line builds for Apple silicon and Intel, then joins the two with `lipo`, since a share ships a universal binary. A
longer build reads better in a Makefile, with `build = "make"`.

`uptime.swift` reads the word from `CommandLine.arguments[1]`:

```swift norun
import Foundation

let hours = Int(ProcessInfo.processInfo.systemUptime / 3600)
if CommandLine.arguments.dropFirst().first == "show" {
    print("item=uptime\ntitle=Up for \(hours) hours")
}
```

The build needs the language's own tools, such as Apple's Command Line Tools for `swiftc`. To install them, run
`xcode-select --install`. Then build the spot, and run it as the panel does:

```sh
openspot spot build uptime
openspot spot run uptime show
```

[The program](../reference/spot-toml.md#the-program) has the rules of `build`, of a share and of a fork.

## Build it while you develop

A script picks up your edit at its next run. A program doesn't, until you build it again. Loading a spot never runs
`build`, so the panel never waits on a compiler. After each edit, run `spot build` before you run the spot again. An
agent that writes a compiled spot works the same way:

```text
edit uptime.swift  ─▶  openspot spot build uptime  ─▶  openspot spot run uptime show  ─▶  edit again
```

## Build a Rust program

Uptime could just as well be written in Rust. Only `spot.toml` and the source change. Cargo builds for each CPU, and
`lipo` joins them:

```toml
build = "cargo build --release --target aarch64-apple-darwin && cargo build --release --target x86_64-apple-darwin && lipo -create target/aarch64-apple-darwin/release/uptime target/x86_64-apple-darwin/release/uptime -output uptime"
```

## Call openspot from a program

Uptime only prints its answer. To do more, your program runs `openspot` commands as a script does, such as with Swift's
`Process`. Each one carries the link of its call; see [The link](../reference/protocol.md#the-link).

## Serve later calls in Swift

`$OPENSPOT_SWIFT` is the Swift helper of Openspot. Add it to the files that `build` compiles, and your program can
[keep running](serving.md) and answer each later word:

```toml
build = "swiftc -O main.swift \"$OPENSPOT_SWIFT\" -o uptime"
```

`Openspot.calls` hands each call to your program as a `Call`, with its `id`, its `arguments` and `value(_:)` of its inputs.
`Openspot.start`, `Openspot.frame` and `Openspot.end` print the answer of a call, and `Openspot.openspot` runs an `openspot` command.
In the handler of a call, the command carries that call's link. Later, such as when a call ends after other calls came,
pass its id, as in `Openspot.openspot(["notify", "Saved"], for: call.id)`, until its `end`.

## See also

- [Draw your own view](views.md) draws a block in SwiftUI. A view is a file that Openspot builds, not a program.
- [Keep your spot running](serving.md) starts a program once and keeps it running.
