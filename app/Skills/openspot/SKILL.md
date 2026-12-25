---
name: openspot
description: Builds, changes and fixes spots, the small tools on the panel of Openspot, a launcher for the Mac. Use it when the person asks for a spot, names a spot of theirs, or wants something to show or run in Openspot, such as "make a spot that shows my open pull requests". Do not use it for other code, scripts or Mac apps.
allowed-tools: Edit(~/.config/openspot/spots/**) Read(~/.config/openspot/spots/**) Read(~/.config/openspot/checks/**) Read(//Applications/Openspot.app/Contents/Resources/core/**) Bash(openspot guide *) Bash(openspot prompt *) Bash(openspot check spot *) Bash(openspot spot list) Bash(openspot spot log *) Bash(openspot spot new *) Bash(openspot panel top *) Bash(openspot spot open *) Bash(chmod +x *) Bash("/Applications/Openspot.app/Contents/Helpers/openspot" guide *) Bash("/Applications/Openspot.app/Contents/Helpers/openspot" prompt *) Bash("/Applications/Openspot.app/Contents/Helpers/openspot" check spot *) Bash("/Applications/Openspot.app/Contents/Helpers/openspot" spot list) Bash("/Applications/Openspot.app/Contents/Helpers/openspot" spot log *) Bash("/Applications/Openspot.app/Contents/Helpers/openspot" spot new *) Bash("/Applications/Openspot.app/Contents/Helpers/openspot" panel top *) Bash("/Applications/Openspot.app/Contents/Helpers/openspot" spot open *)
---

# Openspot

A spot is a folder with a `spot.toml` and a program. Openspot runs the program and shows what it prints.

Type `"/Applications/Openspot.app/Contents/Helpers/openspot"` in place of `openspot` when it is not on the PATH.

Run each command on its own, and change files with your file tools, so that none of it needs an approval.

## Make a spot

Run `openspot prompt new "<what the person wants, in their words>"`, and follow what it prints.

## Change or fix a spot

1. Run `openspot spot list` to find its ID.
2. Run `openspot prompt change <id> "<the change, in their words>"`, and follow what it prints.

A spot that comes with Openspot takes no change. Offer to make one of the person's own.
