# Build a compiled spot

A spot can be a program in any language that compiles, such as Swift or Rust. You'll build Uptime in Swift: one item
that says how long your Mac has been on, such as "Up for 52 hours".

## Make the folder

`uptime.spot/spot.toml`:

```text
main = "uptime"
build = "swiftc -O -target arm64-apple-macos15 uptime.swift -o uptime.arm64 && swiftc -O -target x86_64-apple-macos15 uptime.swift -o uptime.x86_64 && lipo -create uptime.arm64 uptime.x86_64 -output uptime"
title = "Uptime"
icon = "clock.arrow.circlepath"
```

`uptime.spot/uptime.swift`:

```text
import Foundation

let hours = Int(ProcessInfo.processInfo.systemUptime / 3600)
if CommandLine.arguments.dropFirst().first == "show" {
    print("item=uptime\ntitle=Up for \(hours) hours")
}
```

Build it, then run it as the panel does:

```sh
openspot spot build uptime
openspot spot run uptime show
```

Open Uptime, and its one item says how long the Mac has been on.

## How it works

Openspot runs a program as it runs a script: `uptime show`, with the word in `CommandLine.arguments[1]` and the inputs
on stdin.

`build` is the command line that makes your program, and `main` names the program it makes. A share ships a universal
binary, so the line builds for Apple and Intel and joins them with `lipo`. A longer build reads better in a Makefile,
with `build = "make"`. [The program](../reference/spot-toml.md#the-program) has the rules of `build`, of a share and
of a fork.

The build needs the language's own tools, such as Apple's Command Line Tools for `swiftc`. To install them, run
`xcode-select --install`.

## Build it while you develop

Loading the spot never runs `build`, so the panel never waits on a compiler. Run `spot build` after each edit, before
you run the spot again. An agent that writes a compiled spot does the same:

```text
edit uptime.swift  ─▶  openspot spot build uptime  ─▶  openspot spot run uptime show  ─▶  edit again
```

## Rust

Only `spot.toml` and the source change. In Rust, Cargo builds for each CPU, and `lipo` joins them:

```text
build = "cargo build --release --target aarch64-apple-darwin && cargo build --release --target x86_64-apple-darwin && lipo -create target/aarch64-apple-darwin/release/uptime target/x86_64-apple-darwin/release/uptime -output uptime"
```

## Call openspot from a program

The link to Openspot is fd 11. Some process tools close it, such as Swift's `Process`. Then an `openspot` command that
such a tool starts finds your spot by the token in `OPENSPOT_LINK`.

A view isn't a program. It stays a SwiftUI file that Openspot builds; see [Draw your own view](views.md).

## Next

- [Draw your own view](views.md)
- [Keep your spot running](staying.md)
