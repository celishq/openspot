<div align="center">
  <img src="app/Shell/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="160" alt="Openspot icon">
  <h1>Openspot</h1>
  <p><strong>The controls, widgets and shortcuts you wish your Mac had, written by your coding agent.</strong></p>
  <p>
    <a href="https://github.com/celishq/openspot/releases/latest">Download</a> ·
    <a href="PROTOCOL.md">Documentation</a> ·
    <a href="CONTRIBUTING.md">Contributing</a> ·
    <a href="#roadmap-and-status">Roadmap</a>
  </p>
</div>

<br>

<!-- Demo video: replace the picture below with the video link from GitHub's editor. -->
<p align="center"><img src="docs/images/panel.png" width="469" alt="The Openspot panel: a search field over an Agents card with usage limits and tasks, the System card, and small cards for the weather, Focus, coffee and the date"></p>

## About

If you use coding agents, you've probably started making small tools for yourself, like something that watches your
pull requests or a controller for the lamps in your room. On macOS, each of those quietly turns into an app, and that's
where it gets annoying, with permission prompts for every new one, a paid Apple developer account just to send it to a
friend, and another Xcode build whenever you want to change a line.

Openspot is the launcher we built so these tools don't have to be apps. Each tool (we call them spots) is just an
executable that prints a few lines of plain text, and Openspot turns that into native UI on a panel you open with a
hotkey, with cards, lists, buttons and search results that look like they belong on a Mac. When a script needs more, it
can bring its own SwiftUI view, and when it needs the system, the `openspot` command gives it the screen, the
clipboard, calendars, windows and more as we add them.

If this sounds a bit like [SwiftBar](https://github.com/swiftbar/SwiftBar) or [Hammerspoon](https://github.com/Hammerspoon/hammerspoon), it is, and we've used both a lot. SwiftBar showed us how far you can
get with stdout, but it lives in the menu bar, and Hammerspoon gives you the macOS APIs, but in Lua and mostly in one
big config. Openspot sits somewhere in between.

## Features

- Write a spot in whatever you like (shell, Python, Swift, Go) and check its output right in the terminal
- Liquid Glass, keyboard navigation and search come with every spot, with no UI code
- Agents are good at writing spots, since a spot is just a CLI with text in and text out
- Permissions live with Openspot, so a new tool doesn't mean a new round of prompts
- Hot reload, so a change shows up a few seconds after you save
- A spot is one signed file you can drop in a chat, with no Apple developer account or notarization involved
- The Store shows the spots you have and installs new ones from a folder or a public GitHub repository
- The Timeline keeps what you copied and what your spots keep, so you can search back through your day

## Download

1. Download the [latest release](https://github.com/celishq/openspot/releases/latest). It needs macOS 26 or later.
2. Open the disk image and drag Openspot to Applications.
3. Open it and hit `⌃Space`. That's it.

Or install it with Homebrew:

```text
brew install --cask celishq/tap/openspot
```

## Your first spot

A spot is just a script that prints a few lines, and Openspot draws them. Here's a small one that lists whatever is
listening on a port and kills the process when you pick it, which comes in handy when something is sitting on
:3000. Save it as `~/.config/openspot/spots/ports.spot/ports.sh`, with this `spot.toml` beside it, run
`chmod +x` on the script, and search for Ports in Openspot:

```toml
title = "Ports"
icon = "network"
```

```sh
#!/bin/sh
. "$OPENSPOT_SH"
[ "$1" = press ] && kill "$(value item)"
lsof -nP -iTCP -sTCP:LISTEN | awk 'NR > 1 && !seen[$2]++ {
  sub(/.*:/, ":", $9)
  printf "item=%s\ntitle=%s\ndetail=%s\n\n", $2, $9, $1
}'
```

<p align="center"><img src="docs/images/ports.png" width="385" alt="The sheet of Ports: four rows, :3000 node, :5432 postgres, :8080 python3 and :6379 redis-server"></p>

That's most of the model. [How Openspot works](PROTOCOL.md) maps the rest (lists, buttons, cards, your own SwiftUI
views) one goal at a time, with a reference of every rule, and [Use Openspot](MANUAL.md) shows the keys, the places and
the themes that you choose.

## Security

Each spot names what it uses in its `spot.toml`, and Openspot holds it to that. A call of the `openspot` command that
the spot didn't declare fails. Every spot also runs in a sandbox through `sandbox-exec`, which keeps it off the network
and out of your files unless it declares them. We know `sandbox-exec` is deprecated, but Bazel, Nix and Codex CLI still
rely on the same Seatbelt sandbox. The sandbox stops nothing else, so a spot can still read your files and start
programs. That's why every spot ships as source, so you or your agent can read it before you add it.
[TRUST.md](TRUST.md) says what Openspot shows you about a spot, and what a spot can and can't reach.

## Contributing

Fixes and new spots are very welcome. Please skim [CONTRIBUTING.md](CONTRIBUTING.md) before you open a pull request,
it's short and it explains how to build the app and what to run before you push.

## Roadmap and Status

Openspot is in beta, and we use it every day, but the protocol is still a draft, so a word may still change what it
means until it's stable.

|  #  | Step                                                    | Status |
| :-: | ------------------------------------------------------- | :----: |
|  1  | A native launcher whose tools are executables           |   ✅   |
|  2  | The macOS APIs as a CLI, with more APIs coming          |   🚧   |
|  3  | Signed spots, with an account that outlives its key     |   ✅   |
|  4  | Per-spot permissions, enforced by Openspot              |   ✅   |
|  5  | Any spot in any place: panel, menu bar, window, float   |   ✅   |
|  6  | A store of folders and GitHub repositories              |   ✅   |
|  7  | A stable protocol                                       |   🚧   |
|  8  | A store on Nostr                                        |   🚧   |
|  9  | macOS before 26                                         |   ❌   |

#### A stable protocol

The [protocol](PROTOCOL.md) is at version 3.0, with a typed `spot.toml`, handlers named for what happens, and a view
tree of blocks and classes. It's still a draft. Once it's stable, only a major version is allowed to break a spot.

#### A store on Nostr

Spots are already signed with Nostr keys, and a store is going to live on Nostr too, because we don't want to be the
ones who decide what people can share. You'll be able to run your own relays.

## License

MIT, see [LICENSE](LICENSE). The core will stay free.
