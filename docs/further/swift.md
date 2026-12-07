# Build a compiled spot

A spot can be a program in any language that compiles, such as Swift or Rust.

Openspot runs a program as it runs a script. The word comes as its first argument, and the inputs come on stdin.
Openspot compiles no language itself, so `spot.toml` names the command that builds your program.

## Build a Swift program

Uptime is one item that says how long your Mac has been on, such as "Up for 52 hours". Its `spot.toml` names the
program in `main`, and the command line that makes it in `build`:

```text
main = "uptime"
build = "swiftc -O -target arm64-apple-macos15 uptime.swift -o uptime.arm64 && swiftc -O -target x86_64-apple-macos15 uptime.swift -o uptime.x86_64 && lipo -create uptime.arm64 uptime.x86_64 -output uptime"
title = "Uptime"
icon = "clock.arrow.circlepath"
```

A share ships a universal binary, so the line builds for Apple silicon and Intel, then joins the two with `lipo`. A
longer build reads better in a Makefile, with `build = "make"`.

`uptime.swift` reads the word from `CommandLine.arguments[1]`:

```text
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

Loading a spot never runs `build`, so the panel never waits on a compiler. After each edit, run `spot build` before you
run the spot again. An agent that writes a compiled spot works the same way:

```text
edit uptime.swift  ─▶  openspot spot build uptime  ─▶  openspot spot run uptime show  ─▶  edit again
```

## Build a Rust program

Only `spot.toml` and the source change. Cargo builds for each CPU, and `lipo` joins them:

```text
build = "cargo build --release --target aarch64-apple-darwin && cargo build --release --target x86_64-apple-darwin && lipo -create target/aarch64-apple-darwin/release/uptime target/x86_64-apple-darwin/release/uptime -output uptime"
```

## Call openspot from a program

Your program reaches Openspot through file descriptor 11, and each `openspot` command it starts takes it. Some process
tools close it, such as Swift's `Process`. An `openspot` command that such a tool starts then finds your spot by the
token in `OPENSPOT_LINK`. [The link](../reference/protocol.md#the-link) has each variable a program gets.

## See also

- [Draw your own view](views.md) draws a block in SwiftUI. A view is a file that Openspot builds, not a program.
- [Keep your spot running](staying.md) starts a program once and keeps it running.
