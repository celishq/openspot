# Build a compiled spot

A spot can be a program in any language that compiles, such as Swift or Rust. You'll build Uptime: one row that says
how long your Mac has been on, such as "Up for 52 hours". It's written in Swift, and then in Rust.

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

```text
openspot spot build uptime
openspot spot run uptime show
```

Open Uptime, and its one row says how long the Mac has been on.

## How it works

Openspot runs a program as it runs a script. It runs `uptime show`, so the word is in `CommandLine.arguments[1]`, and
the inputs come on stdin as `key=value` lines. The program prints what to show.

Openspot builds no language itself. `build` is the command line that makes your program, and `main` names the program it
makes. `/bin/sh` runs it in the spot's folder. A share ships a universal binary, for Apple and Intel Macs, so the
line builds for each and joins them with `lipo`. A longer build reads better in a Makefile, with `build = "make"`:

```text
uptime.spot/
  spot.toml      build = "swiftc … && lipo -create … -output uptime"
  uptime.swift   ──── build ───▶  uptime   ◀── main, which Openspot runs
```

`spot build` and `openspot check` run `build` when a file of the folder is newer than the program. A load of the spot
never runs it, so the panel never waits on a compiler. The build needs the language's own tools, such as Apple's
Command Line Tools for `swiftc`; `xcode-select --install` installs them.

## Build it while you develop

Run `spot build` after each edit, before you run the spot again. An agent that writes a compiled spot does the same:

```text
edit uptime.swift  ─▶  openspot spot build uptime  ─▶  openspot spot run uptime show  ─▶  edit again
```

## The same spot in Rust

Only `spot.toml` and the source change. Cargo builds for each CPU, and `lipo` joins them:

```text
main = "uptime"
build = "cargo build --release --target aarch64-apple-darwin && cargo build --release --target x86_64-apple-darwin && lipo -create target/aarch64-apple-darwin/release/uptime target/x86_64-apple-darwin/release/uptime -output uptime"
title = "Uptime"
icon = "clock.arrow.circlepath"
```

`uptime.spot/src/main.rs`, beside a `Cargo.toml` that names the package `uptime`:

```text
use std::process::Command;
use std::time::{SystemTime, UNIX_EPOCH};

fn main() {
    if std::env::args().nth(1).as_deref() != Some("show") { return }
    let out = Command::new("sysctl").args(["-n", "kern.boottime"]).output().unwrap();
    let text = String::from_utf8_lossy(&out.stdout);
    let boot: u64 = text.split("sec = ").nth(1)
        .and_then(|s| s.split(',').next()).and_then(|s| s.trim().parse().ok()).unwrap_or(0);
    let now = SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_secs();
    println!("item=uptime\ntitle=Up for {} hours", (now - boot) / 3600);
}
```

## Share and fork it

A share sends the built program with its sources, so a Mac with no developer tools runs it. The program must be a
universal binary, for Apple and Intel: a share of a program built for one CPU type fails, and `openspot check` fails on a
program whose source is missing. When someone changes a spot you shared, their fork runs the same `build`, so it needs
the same tools.
[Share your spot](share.md) has the rest.

## Call openspot from a program

The link that tells Openspot which spot is asking is fd 11. Some process tools close it, such as Swift's `Process`, so an
`openspot` command that such a tool starts finds your spot by the token in `OPENSPOT_LINK` instead.

## Views

A view is not a program. It stays a SwiftUI file that Openspot builds, since it draws inside the app; see
[Draw your own view](views.md).

## Next

- [Draw your own view](views.md)
- [Keep your spot running](staying.md)
