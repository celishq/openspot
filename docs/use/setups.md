# Switch between setups

A setup is your panel and your spots, arranged for one part of your life, such as Work or Personal. Switch to another
setup, and your whole panel changes at once.

## Make a setup

1. Search for Setups and press Return.
2. Press `⌘` Return for New Setup, and type its name.
3. In Start with, choose a copy of this setup or none of the spots you added.
4. Press `⌘` Return.

You're now in the new setup, and Setups shows it checked. What you had before is a setup too, named Main, which you can rename.

## Switch to a setup

Search for the setup's name and press Return, or press Return on it in Setups. To go through your setups with a
shortcut, open the Settings of Setups with `⌘,`, and give Next Setup a key. With no setups yet, it opens Setups.

If a spot that the switch stops is running, such as a recording, or waits for your answer, Setups names it and asks first. To go on, press Switch
Anyway.

## What each setup keeps

Openspot saves each change into the setup you're in, and the other setups don't change.

| In each setup                                      | The same in every setup                           |
| -------------------------------------------------- | ------------------------------------------------- |
| Which spots are on, with their sizes and places    | The spots on your Mac, and what they keep         |
| Each spot's settings, secrets, actions and shortcuts | The panel's shortcut, and the one of Next Setup |
| The columns and the theme                          | Your account, stores, servers and permissions     |

- A spot you install is on in the setup you're in, and off in the others. To turn it on in another one, switch to it
  and turn on Use in the spot's Settings. If it needs another spot that's off, Openspot offers to turn that on too.
- A spot that's off has no card, no shortcut and does no work. Its timers wait until you switch back.
- When you move a spot to the Trash, it leaves every setup.
- What a spot keeps, such as your clipboard history, is the same in every setup, so a setup doesn't hide it.

If a spot's folder is gone from your Mac, Setups shows how many spots are missing. The other cards keep their places, and
the spot's card comes back when you install it again. In Setups, press `⌘K` and choose Get Missing Spots or Remove
Missing Spots.

## Share a setup

1. In Setups, select the setup, press `⌘K` and choose Share.
2. Turn off each spot you don't want to send.
3. Press Choose Folder…, and pick where the file goes.

The file, such as `Work.setup`, holds the layout, the theme, the shortcuts and each spot that didn't come with Openspot,
signed by you. It leaves out your settings, secrets and what your spots keep. A secret written in the code of a spot you
made goes with it, so check the code first.

## Add a setup from a file

Open the file. Openspot shows the panel, who signed each spot, where it comes from and what it can do. Then press Add
Setup. The setup lands beside yours, and your panel stays as it is until you switch.

- A spot that the Store has from the same author comes from the Store, and gets updates. Any other comes from the file,
  and gets none.
- If you have another spot with the same name, choose Keep Both or Replace Mine.
- A spot that can't be checked is left out, and its place on the panel stays empty.

## Rename or delete a setup

In Setups, select the setup, press `⌘K` and choose Rename or Move to Trash. Move to Trash waits behind a toast that you can undo. You can't delete the
setup you're in, so switch to another one first.

When you delete all but one setup, that one becomes your plain panel again. It keeps its spots and settings, and loses its name.

## Use setups from Terminal

```sh
openspot setup new Work
openspot setup list
openspot setup use Main
```

To share a setup and add one, run:

```sh norun
openspot setup share Work
openspot spot add Work.setup --yes
```

Each setup is a file in the `setups` folder of your config folder, except the one you're in, which is in `config.toml`.
[The panel and the app](../reference/commands-panel.md#setup-list) lists every command.
