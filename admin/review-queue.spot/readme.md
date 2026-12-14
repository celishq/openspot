Shows each release that waits for an admin of the Store, newest first, and how many wait on its card and in the menu bar.

- **Review a release.** To read its page in the Store before you decide, press Return.
- **Approve a release.** To list it in the Store, press `⌘` Return.
- **Reject a release.** To hold it back and tell its author why, press `⌘⌫` and type the reason.
- **See its files.** To open the folder of its files in Finder, press `⇧⌘R`.
- **Run its tests.** Each row says whether the release has tests. To run them, open its files, then run
  `openspot spot test` on its folder. You don't have to.

It reads the proposed releases from the Store's relay when the panel opens, and when Openspot sees a new one, which it
checks every 5 minutes. It signs in as your account with no Touch ID. Approve and Reject sign a label after Touch ID. Only an admin of the Store sees a release before it's approved.
