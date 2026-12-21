# Switch between setups

A setup is your panel and your spots, arranged for one part of your life, such as Work or Personal. Switch to another
setup, and your whole panel changes at once.

## Make a setup

1. Search for Setups and press Return.
2. Press Return on New Setup…, and type its name.
3. To start with none of the spots you added, turn on Start empty. Otherwise the new setup starts as a copy of this one.
4. Press `⌘` Return.

You're now in the new setup. What you had before is a setup too, named Main, which you can rename.

## Switch to a setup

Search for the setup's name and press Return, or press Return on it in Setups. To go through your setups with a
shortcut, open the Settings of Setups with `⌘,`, and give Next Setup a key.

If a spot that the switch stops is running, such as a recording, Openspot asks first.

## What each setup keeps

Openspot saves each change into the setup you're in, and the other setups don't change.

| In each setup                                      | The same in every setup                           |
| -------------------------------------------------- | ------------------------------------------------- |
| Which spots are on, with their sizes and places    | The spots on your Mac, and what they keep         |
| Each spot's settings, secrets, actions and shortcuts | The panel's shortcut, and the one of Next Setup |
| The columns and the theme                          | Your account, stores, servers and permissions     |

- A spot you install is on in the setup you're in, and off in the others. To turn it on in another one, switch to it
  and turn on Use in the spot's Settings.
- A spot that's off has no card, no shortcut and does no work. Its timers wait until you switch back.
- When you move a spot to the Trash, it leaves every setup.
- What a spot keeps, such as your clipboard history, is the same in every setup, so a setup doesn't hide it.

If a spot's folder is gone from your Mac, Setups shows how many spots are missing. The other cards keep their places, and
the spot's card comes back when you install it again.

## Rename or delete a setup

In Setups, select the setup and press `⌘K`. Move to Trash waits behind a toast that you can undo. You can't delete the
setup you're in, so switch to another one first.

## Use setups from Terminal

```sh
openspot setup new Work
openspot setup list
openspot setup use Main
```

Each setup is a file in the `setups` folder of your config folder, except the one you're in, which is in `config.toml`.
[The panel and the app](../reference/commands-panel.md#setup-list) lists every command.
