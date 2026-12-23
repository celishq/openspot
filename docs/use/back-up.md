# Back up Openspot and move it to another Mac

A backup is a copy of your settings, your spots and what they keep. Keep one to fall back on, or restore it on another
Mac.

A backup leaves out your secrets, your clipboard history, the logs and your account.

Your account reaches your other Macs through iCloud Keychain, but only while Keep in iCloud Keychain is on in Settings ›
Account.

> **Important**
> If that switch is off, your account doesn't come along. Before you leave this Mac, turn the switch on, or write down your
> 12 words from Settings › Account. On the other Mac, open Settings › Account and click Sign in with your recovery words.

## Back up now

1. Search for Backup and press Return.
2. Click Choose Folder…, and pick the folder that keeps your backups.
3. Click Back Up Now (`⌘⏎`).

Openspot writes a file such as `Openspot 2026-12-10 at 14.30.openspot-backup` into the folder, and lists it on the sheet.

In Terminal, `openspot state backup <folder>` does the same and prints the path of the backup. To keep only the newest
backups there, add `--keep <count>`.

## Back up on a schedule

1. Open the Backup sheet and press `⌘,`.
2. Under Back up automatically, choose Daily or Weekly.
3. Under Folder, click Choose…, and pick the folder that keeps your backups.

Openspot backs up at noon. Weekly skips each day while the newest backup in the folder is under 6 days old. If your Mac
sleeps at noon, it backs up when it wakes. To stop, choose Never.

## Keep only the newest backups

Openspot keeps your 10 newest backups in the folder. After each backup, it moves older ones to the Trash.

To keep a different number, open the Backup sheet, press `⌘,`, and choose one under Backups to keep. To keep every
backup, choose All.

## Restore a backup

A restore replaces your settings, your spots and what they keep with those of the backup. What it replaces goes to the
Trash.

1. Copy the backup to the Mac, such as by AirDrop or a shared folder.
2. Open Openspot, search for Backup and press Return.
3. Click Choose Folder…, and pick the folder that holds the backup. The sheet lists each backup with its date, its Mac
   and its version.
4. Press Return on the backup. It waits behind a toast that you can undo.
5. Use Touch ID or enter your password.

Openspot quits, puts the backup in place and opens again.

In Terminal, `openspot state restore <backup>` does the same.

A backup from a newer version of Openspot doesn't restore. Update Openspot first.
