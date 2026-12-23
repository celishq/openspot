# Contribute to Openspot

Fixes and new spots are welcome. For a large change, open an issue first.

## Add a spot

Add one spot folder, with its `spot.toml` and scripts, to [`store`](store). The Store offers it, and the app doesn't ship
it. [`core`](core) holds only the spots that come with the app. [How Openspot works](SPOTS.md) shows how, one
goal at a time. Its reference gives every rule.

## Change the app

You need macOS 26, Xcode with its Metal Toolchain, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodebuild -downloadComponent MetalToolchain
cd app && xcodegen generate
open Openspot.xcodeproj
```

A Debug build keeps its spots and config in `.temp/openspot`, so it doesn't change yours. To reset them, run
`make dev-state`.

Each `make` target builds into `.temp/dd` of its checkout, so the Debug app is
`.temp/dd/Build/Products/Debug/Openspot Nightly.app`, and a removed worktree takes its build with it. `make help` lists
the targets. To build the Debug app and open it, run `make run`, and to quit it, run `make quit`.

To try the app as fast as a release, without a release, run `make preview`. It builds the Debug app as optimized as a
release, into `.temp/preview`, and opens it. It keeps the name, the permissions and the state of the Debug app, so it
doesn't change your installed Openspot, and only one of the two runs at a time. It talks to the production store and
registry; `make preview TO=local` talks to the local ones. `make build` and `make run` take `TO` too.

A Debug build is signed ad hoc, so macOS asks again for each permission after every build. To keep your permissions
across builds, run `make dev-sign` once. It signs the build with your Apple Development certificate. To take all the
permissions back, run `make dev-revoke`.

The default store is a relay store. A Debug build reads a local one, the relay at `ws://localhost:8787` and Blossom
at `http://localhost:8788`, asks the handle registry at `http://localhost:8789`, and makes its channels on the API at
`http://localhost:8792`. A release build uses `relay.openspot.sh`, `blossom.openspot.sh`, `openspot.sh` and
`api.openspot.sh`. The config wins over the build, and `OPENSPOT_RELAY`, `OPENSPOT_BLOSSOM` and `OPENSPOT_REGISTRIES` win
over the config. No variable sets the API.
[Choose the servers of Openspot](docs/use/change-settings.md#choose-the-servers-of-openspot) says how to change the config.

`store/` holds the source of the spots the project publishes. To publish each of them to the local store, which also
fills it for a test, sign in a test account with `make account AS=alice`, then run:

```text
make store-publish TO=local
```

It quits the Debug app, builds it for that store, then signs and publishes each spot with `openspot spot publish --store`.
It prints one line for each spot, keeps each spot's output in `.temp/publish-store`, and fails if any spot fails. The
Debug app asks for Touch ID to sign. `TO=production` publishes to the production store with the installed app, as its
account, with no build, and publishes nothing when the signature of a spot in `store/` is missing or out of date. Sign
them first with `make store-sign TO=production`, and commit the result.

Write a failing test first, then the code that passes it. Before you open a pull request, make sure this passes:

```sh
make verify
```

## Extend the protocol

Extend the [protocol](SPOTS.md) so an old spot never sees a word it didn't ask for.

| To add               | Add                                                                       |
| -------------------- | ------------------------------------------------------------------------- |
| A thing that happens | An event `<noun>.<verb>`, a key of `[on]` and a handler of its name.      |
| A place to show      | A variant `<place>:`.                                                     |
| A look or a layout   | A class.                                                                  |
| A thing to draw      | A kind `<kind>=`, which an older Openspot skips and reports.              |
| A detail of a kind   | A key, or a `type` value.                                                 |
| A power of the Mac   | A noun, `openspot <noun> <verb>`, with its events and its `uses` word.    |
| A complex look       | Nothing. A spot draws it with a [view](docs/further/views.md).            |

## Follow the rules

- [`AGENTS.md`](AGENTS.md) has the repo conventions.
- [`SPOTS.md`](SPOTS.md) and the pages it maps teach how to write a spot, and hold the spot contract.
- [`MANUAL.md`](MANUAL.md) shows how to use Openspot.

If your change differs from these pages, change them first.

By contributing, you agree that your work is under the [MIT License](LICENSE).
