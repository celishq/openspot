---
name: openspot
description: Builds, changes and fixes spots, the small tools on the panel of Openspot, a launcher for the Mac. Use it when the person asks for a spot, names a spot of theirs, or wants something to show or run in Openspot, such as "make a spot that shows my open pull requests". Do not use it for other code, scripts or Mac apps.
---

# Openspot

A spot is a folder with a `spot.toml` and a program. Openspot runs the program and shows what it prints.

Type `"/Applications/Openspot.app/Contents/Helpers/openspot"` in place of `openspot` when it is not on the PATH.

## Make a spot

Run `openspot prompt new "<what the person wants, in their words>"`, and follow what it prints.

## Change or fix a spot

1. Run `openspot spot list` to find its ID.
2. Run `openspot prompt change <id> "<the change, in their words>"`, and follow what it prints.

A spot that comes with Openspot takes no change. Offer to make one of the person's own.
