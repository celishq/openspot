<div align="center">
  <img src="app/Shell/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="160" alt="Openspot icon">
  <h1>Openspot</h1>
  <p><strong>The controls, widgets and shortcuts you wish your Mac had, written by your coding agent.</strong></p>
  <p>
    <a href="https://github.com/celishq/openspot/releases/latest">Download</a> ·
    <a href="SPOTS.md">Documentation</a> ·
    <a href="GLOSSARY.md">Glossary</a> ·
    <a href="CONTRIBUTING.md">Contributing</a> ·
    <a href="#roadmap">Roadmap</a>
  </p>
</div>

<br>

<!-- Demo video: replace the picture below with the video link from GitHub's editor. -->
<p align="center"><img src="docs/images/panel.png" width="469" alt="The Openspot panel: a search field over an Agents card with usage limits and tasks, the System card, and small cards for the weather, Focus, coffee and the date"></p>

## About

Your coding agent makes it easy to write a small tool for yourself, like a watcher for your pull requests or a switch
for your lamps. On a Mac, that tool usually becomes an app. And each app asks for its own permissions, needs a paid
developer account to share, and needs an Xcode build for every change.

With Openspot, your tools stay scripts. Each one is a spot: a program that prints a few lines of text. Openspot turns
those lines into native cards, lists and buttons on a panel that opens with a key. Need more? A spot can draw its own
SwiftUI view, or reach your screen, clipboard and calendar through the `openspot` command.

Openspot sits between [SwiftBar](https://github.com/swiftbar/SwiftBar) and
[Hammerspoon](https://github.com/Hammerspoon/hammerspoon). It takes plain text, like SwiftBar. It reaches the Mac's
APIs, like Hammerspoon. And it shows a panel, not a menu bar item or a Lua config.

## Features

- **Any language.** Write a spot in what you know, and check its output in the terminal.
- **Liquid Glass for free.** Get keyboard navigation and search too, with no UI code.
- **Made for agents.** A spot is text in and text out, so your coding agent can write it.
- **One set of permissions.** Grant them once, to Openspot, not to each tool.
- **Live edits.** See a change a few seconds after you save it.
- **Easy sharing.** Share a spot as one signed file, with no developer account or notarization.
- **Many sources.** Install spots from the Store, a folder or a public GitHub repository.
- **Your day, searchable.** The Timeline keeps what you copied and what your spots kept.

## Download

1. Download the [latest release](https://github.com/celishq/openspot/releases/latest). It needs macOS 26 or later.
2. Open the disk image and drag Openspot to Applications.
3. Open it and press `⌃Space`.

Or install it with Homebrew:

```text
brew install --cask celishq/tap/openspot
```

## Your first spot

This spot lists the programs that listen on a port, like a server you forgot on :3000. Press an item to stop it. Save
these two files in `~/.config/openspot/spots/ports.spot/`:

```toml
main = "ports.sh"
title = "Ports"
icon = "network"
```

```sh
#!/bin/sh
case "$1" in
  show)
    lsof -nP -iTCP -sTCP:LISTEN | tail -n +2 | sort -u -k2,2 |
      while read -r name pid _ _ _ _ _ _ address _; do
        printf 'item=%s\ntitle=:%s\ndetail=%s\n\n' "$pid" "${address##*:}" "$name"
      done
    ;;
  press)
    pid=$(sed -n 's/^input.openspot.item=//p')
    kill "$pid"
    ;;
esac
```

Run `chmod +x` on `ports.sh`, press `⌃Space`, and search for Ports.

<p align="center"><img src="docs/images/ports.png" width="385" alt="The sheet of Ports: four items, :3000 node, :5432 postgres, :8080 python3 and :6379 redis-server"></p>

[Your first spot](docs/first-spot.md) explains each line. [How Openspot works](SPOTS.md) maps all else a spot can do,
one goal at a time. [Use Openspot](MANUAL.md) shows the keys, the Store and the themes.

## Security

Each spot declares what it uses, and Openspot blocks every call it didn't declare. A sandbox keeps each spot off the
network and out of your files unless it asks. No sandbox stops everything, so every spot ships as source you can read
before you add it. [Trust in Openspot](TRUST.md) has the details.

## Contributing

Fixes and new spots are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) shows how to build the app and what to run before
you open a pull request.

## Roadmap

Openspot is in beta, and we use it every day.

|  #  | Step                                                    | Status |
| :-: | ------------------------------------------------------- | :----: |
|  1  | A native launcher whose tools are executables           |   ✅   |
|  2  | The macOS APIs as a CLI, with more APIs coming          |   🚧   |
|  3  | Signed spots, with an account that outlives its key     |   ✅   |
|  4  | Per-spot permissions, enforced by Openspot              |   ✅   |
|  5  | Any spot in any place: panel, menu bar, window, float   |   ✅   |
|  6  | A store of folders and GitHub repositories              |   ✅   |
|  7  | A stable protocol                                       |   ✅   |
|  8  | A store on Nostr                                        |   🚧   |
|  9  | macOS before 26                                         |   ❌   |

The [protocol](docs/reference/protocol.md#versions) is frozen at version 1, so a spot you write today keeps working. A
minor version only adds. Only a major version may break a spot.

Spots are already signed with Nostr keys. The store will move to Nostr too, so no one company decides what you can
share. You'll be able to run your own relays.

## License

MIT. See [LICENSE](LICENSE). The core will stay free.
