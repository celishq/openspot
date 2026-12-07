<div align="center">
  <img src="app/Shell/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="160" alt="Openspot icon">
  <h1>Openspot</h1>
  <p><strong>A new way to work with your Mac: one layer for all your shallow work, built by your coding agent.</strong></p>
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

Openspot is a new way to work with your Mac.

Much of a day at a computer is shallow work. You check a build, read a usage limit, turn on Focus, find what you copied
an hour ago, or stop a server you forgot. Each one takes seconds, yet each one sends you to another app, tab or menu,
and away from the work that matters.

Openspot is the layer for all of it. To open it, press `⌃Space` in any app. What you check and switch during the day
is on one panel, and the app you were in stays where it was.

Each card on the panel is a spot. A spot is a script that prints a few lines of text, and Openspot draws those lines
as native cards, lists and buttons. When a spot needs more, it can draw its own SwiftUI view, or reach your screen,
clipboard and calendar through the `openspot` command.

We made Openspot because our coding agents could now write any tool we asked for, but on a Mac each tool became an
app. Each app asked for its own permissions, needed a paid developer account to share, and needed an Xcode build for
every change.

With Openspot, a tool stays a script. Your agent writes it, you can read it, and when you save a change, you see it on
the panel. To share it, you send one signed file.

## Install

1. Download the [latest release](https://github.com/celishq/openspot/releases/latest). It needs macOS 26 or later.
2. Open the disk image, and drag Openspot to Applications.
3. Open Openspot, and press `⌃Space`.

To install it with Homebrew, run:

```text
brew install --cask celishq/tap/openspot
```

## Documentation

- [Your first spot](docs/first-spot.md) builds Ports, a list of the programs that listen on a port.
- [How Openspot works](SPOTS.md) maps what a spot can do, one goal at a time.
- [Use Openspot](MANUAL.md) shows the panel, its keys, the Store and themes.
- [Trust in Openspot](TRUST.md) shows what Openspot tells you about a spot before and after it runs.
- [Glossary](GLOSSARY.md) gives each word of Openspot its one meaning.

## Security

Each spot declares what it uses, and Openspot blocks every call it didn't declare. A sandbox keeps each spot off the
network and out of your files unless it asks. No sandbox stops everything, so every spot ships as source you can read
before you add it.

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
