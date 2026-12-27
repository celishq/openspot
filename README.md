<div align="center">
  <img src="app/Shell/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="160" alt="Openspot icon">
  <h1>Openspot</h1>
  <p><strong>The controls, widgets and shortcuts you wish your Mac had, written by your coding agent.</strong></p>
  <p>
    <a href="https://openspot.sh">Website</a> ·
    <a href="https://openspot.sh/store">Store</a> ·
    <a href="https://github.com/celishq/openspot/releases/latest">Download</a> ·
    <a href="https://openspot.sh/docs">Documentation</a> ·
    <a href="GLOSSARY.md">Glossary</a> ·
    <a href="CONTRIBUTING.md">Contributing</a> ·
    <a href="#roadmap">Roadmap</a>
  </p>
</div>

<br>

<!-- Demo video: replace the picture below with the video link from GitHub's editor. -->
<p align="center"><img src="docs/images/panel.png" width="469" alt="The Openspot panel: a search field over an Agents card with usage limits and tasks, the System card, and small cards for the weather, Focus, coffee and the date"></p>

## About

Openspot puts the shallow work of your day on one panel: a check on your pull requests, a switch for your lamps, the
server you forgot on :3000. To open it, press `⌃Space` in any app.

Your coding agent can write a tool for you. On a Mac, that tool usually becomes an app: it asks for its own permissions,
needs a paid account before you can share it, and an Xcode build each time you change it. With Openspot, you ask your
agent, and the tool appears on your panel. To change it, ask again. To share it, send one file.

## Features

- **Made for agents.** A spot is text in and text out, so your coding agent can write it and check it from the terminal.
- **Any language.** Shell, JavaScript, Swift, Rust, or anything else that prints lines.
- **Liquid Glass for free.** You get native cards, search and keyboard navigation, with no UI code. On macOS 15, the
  cards are frosted.
- **The Mac as commands.** A spot reads the clipboard, calendar, screen and windows through `openspot`, and reaches only
  what it declares.
- **One set of permissions.** You grant them once, to Openspot, not to each tool.
- **Live edits.** Save the file, and the panel shows the change.
- **Easy sharing.** Share a spot as one signed file, with no developer account or notarization. Install spots from the
  [Store](https://openspot.sh/store), or import them from a folder or a public GitHub repository.

## Download

1. Download the [latest release](https://github.com/celishq/openspot/releases/latest). It needs macOS 15 or later.
   Translation needs macOS 26.
2. Open the disk image and drag Openspot to Applications.
3. Open it and press `⌃Space`.

Or install it with Homebrew:

```sh
brew install --cask celishq/tap/openspot
```

## Documentation

- [Your first spot](docs/first-spot.md) builds Ports, a list of the programs that listen on a port.
- [How Openspot works](SPOTS.md) maps what a spot can do, one goal at a time.
- [Use Openspot](MANUAL.md) shows the panel, its keys, the Store and themes.
- [Trust in Openspot](TRUST.md) says why a spot can read your things or send to the internet, but not both.
- [Glossary](GLOSSARY.md) gives each word of Openspot its one meaning.

The same pages, except the glossary, are at [openspot.sh/docs](https://openspot.sh/docs).

## Security

Your data can leak only when one spot both reads it and sends it. So a spot reads your things or sends to the internet,
but not both, unless it names each folder it reads and each site it sends to. A sandbox blocks every call a spot didn't
declare. No sandbox stops everything, so every spot ships as source you can read before you add it.
[Trust in Openspot](TRUST.md) has the details.

## Contributing

Fixes and new spots are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) shows how to build the app and what to run before
you open a pull request.

## Roadmap

Openspot is in beta, and any feedback is valuable.

|  #  | Step                                                    | Status |
| :-: | ------------------------------------------------------- | :----: |
|  1  | A native launcher whose tools are executables           |   ✅   |
|  2  | The macOS APIs as a CLI, with more APIs coming          |   🚧   |
|  3  | Signed spots, with an account that outlives its key     |   ✅   |
|  4  | Per-spot permissions, enforced by Openspot              |   ✅   |
|  5  | Any spot in any place: panel, menu bar, window, float   |   ✅   |
|  6  | Imports from a folder or GitHub                         |   ✅   |
|  7  | A stable protocol                                       |   ✅   |
|  8  | A store on Nostr                                        |   ✅   |
|  9  | macOS 15                                                |   🚧   |

The [protocol](docs/reference/protocol.md#versions) is frozen at version 1, so a spot you write today keeps working. A
minor version only adds. Only a major version may break a spot.

Spots are signed with Nostr keys, and the Store is a Nostr relay, so no one company decides what you can share. To add
another relay, open Settings › Servers.

## License

MIT. See [LICENSE](LICENSE). The core will stay free.
