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

Uptime only prints its answer. To do more, your program runs `openspot` commands as a script does. Start each one with
`posix_spawn`, not `Process`: Openspot knows your run by its process group, and `Process` starts a group of its own
([The link](../reference/protocol.md#the-link)). Each Swift spot of Openspot runs `openspot` with this function:

```swift norun
import Foundation

/// Runs `openspot` with these words in this program's process group, hands it the bytes on its stdin, and gives back its
/// status, what it printed and its errors.
func openspot(_ words: [String], input: Data = Data()) -> (status: Int32, output: Data, errors: Data) {
    var ends: [[Int32]] = [[0, 0], [0, 0], [0, 0]]
    guard ends.indices.allSatisfy({ pipe(&ends[$0]) == 0 }) else { return (1, Data(), Data()) }
    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    for (fd, end) in [ends[0][0], ends[1][1], ends[2][1]].enumerated() { posix_spawn_file_actions_adddup2(&actions, end, Int32(fd)) }
    for end in ends.joined() { posix_spawn_file_actions_addclose(&actions, end) }
    let arguments = (["openspot"] + words).map { strdup($0) } + [nil]
    var process: pid_t = 0
    let spawned = posix_spawnp(&process, "openspot", &actions, nil, arguments, environ)
    posix_spawn_file_actions_destroy(&actions)
    arguments.forEach { free($0) }
    [ends[0][0], ends[1][1], ends[2][1]].forEach { close($0) }
    let given = FileHandle(fileDescriptor: ends[0][1], closeOnDealloc: true)
    let printed = FileHandle(fileDescriptor: ends[1][0], closeOnDealloc: true)
    let failed = FileHandle(fileDescriptor: ends[2][0], closeOnDealloc: true)
    guard spawned == 0 else { return (127, Data(), Data("Openspot cannot run `openspot`.\n".utf8)) }
    var errors = Data()
    let reading = DispatchGroup()
    DispatchQueue.global().async(group: reading) { errors = failed.readDataToEndOfFile() }
    try? given.write(contentsOf: input)
    try? given.close()
    let output = printed.readDataToEndOfFile()
    reading.wait()
    var status: Int32 = 0
    waitpid(process, &status, 0)
    return (status & 0x7f == 0 ? (status >> 8) & 0xff : 128 + status & 0x7f, output, errors)
}
```

For example, `openspot(["notify", "Done"])` shows a toast, and `openspot(["pipe", "in"]).output` gives the bytes that
the call hands your action.

## See also

- [Draw your own view](views.md) draws a block in SwiftUI. A view is a file that Openspot builds, not a program.
- [Keep your spot running](staying.md) starts a program once and keeps it running.
