Keeps the Mac awake. Open its sheet and pick how long: 30 minutes, 2 hours, until you turn it off, or while a process runs. Or type a time, such as `45`, `2h`, `1h 30m` or `1:30`, and press Return on the item it shows. While it is on,
the card shows the time left, counted down each minute, and Turn off is the first item. Stop in the card's ⌘K menu
turns it off too, and so does quitting Openspot.

**While a process runs…** lists what your shells started, one section per terminal app, with how long each has run and
its folder and git branch, and then the apps that run. Type to find one by its name, folder or command. An item whose
terminal has written nothing for a minute says how long it is quiet. Pick one, and the Mac stays awake until it ends,
or until its terminal stays quiet for 10 minutes, such as an agent that waits for you.

Turn off **Keep the display on** to let the screen sleep and lock while the Mac keeps working. It is on by default.

Turn on **Work with the lid closed** to keep the Mac working with its lid closed. A Mac with no lid doesn't show it. The first time, macOS asks you to
turn on Openspot in Login Items & Extensions, which lets Openspot's power helper keep the Mac awake. While it is on, the Mac never sleeps, even closed in a bag, so it can grow
hot and drain its battery.

It runs the `caffeinate` command of macOS while it is on, and `openspot power lid-closed` when you work with the lid
closed.

It sends nothing over the network.
