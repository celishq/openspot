#!/bin/sh
. "$OPENSPOT_SH"

# Backs up Openspot into the folder you pick, lists the backups there, newest first, and restores one behind a toast
# you can undo. Back up automatically runs at noon, and Weekly skips each day while a backup is under 6 days old.
# Backups to keep moves the oldest backups to the Trash after each backup.

folder=$(value setting.folder)

# Backs up into the folder, then moves all but the newest backups you keep to the Trash.
back_up() {
  keep=$(value setting.keep)
  case $keep in
    '' | All) openspot app backup "$folder" >/dev/null ;;
    *) openspot app backup "$folder" --keep "$keep" >/dev/null ;;
  esac
}

# Prints each backup in the folder, newest first, as when it was made, its path, its version and its Mac.
backups() {
  [ -d "$folder" ] || return 0
  for path in "$folder"/*.openspot-backup; do
    [ -f "$path/backup.json" ] || continue
    made=$(plutil -extract made raw -o - "$path/backup.json" 2>/dev/null) || continue
    mac=$(plutil -extract mac raw -o - "$path/backup.json" 2>/dev/null)
    version=$(plutil -extract version raw -o - "$path/backup.json" 2>/dev/null)
    printf '%s\t%s\t%s\t%s\n' "$made" "$path" "$version" "$mac"
  done | sort -r
}

# Prints the made time of a backup, such as 2026-12-10T12:30:00Z, in your time zone.
when() {
  date -j -f '%Y-%m-%dT%H:%M:%S%z' "${1%Z}+0000" '+%e %b %Y at %H:%M' 2>/dev/null | sed 's/^ //' || printf '%s' "$1"
}

# Prints the page: what a backup holds, Back Up Now and the folder, then each backup in it.
page() {
  printf 'frame=\nclass=gap-section\n'
  printf '\ntext=about\nclass=text-secondary px-1.5\nvalue=%s\n' "A backup keeps your settings, spots and what they keep. Your secrets and clipboard history stay on this Mac."
  printf '\nbox=bar\nclass=flex-row gap-inner\n'
  printf '\nbutton=backup\nparent=bar\ntitle=Back Up Now\nclass=grow bg-accent\nshortcut=cmd+return\nclose=false\nwait=Backing up…\n'
  printf '\nbutton=folder\nparent=bar\ntitle=%s\nclass=grow\nclose=false\n' "$([ -n "$folder" ] && printf 'Change Folder…' || printf 'Choose Folder…')"
  [ -n "$folder" ] || return 0
  printf '\ntext=where\nclass=text-secondary px-1.5\nvalue=%s\n' "Backups go to $(printf '%s' "$folder" | sed "s|^$HOME|~|")."
  list=$(backups)
  if [ -z "$list" ]; then
    printf '\ntext=none\nclass=text-secondary px-1.5\nvalue=No backups yet.\n'
    return 0
  fi
  printf '\nbox=list\nrole=list\nrecents=false\n'
  printf '%s\n' "$list" | while IFS="$(printf '\t')" read -r made path version mac; do
    printf '\n'
    openspot_kv item "${path##*/}"
    printf 'parent=list\naction=restore\nicon=externaldrive\n'
    openspot_kv title "$(when "$made")"
    openspot_kv detail "From ${mac:-a Mac} · Openspot $version"
    openspot_kv data.path "$path"
  done
}

# Asks for the folder of the backups, and keeps it. Cancel keeps the folder that was there.
pick() {
  picked=$(openspot folder pick) || exit 1
  [ -z "$picked" ] || openspot setting set folder "$picked" || exit 1
  [ -z "$picked" ] || folder=$picked
}

case "$1" in
  show) page ;;
  folder | openspot.setting.change)
    pick
    page
    ;;
  backup)
    [ -n "$folder" ] || pick
    [ -n "$folder" ] || exit 0
    back_up || exit 1
    page
    ;;
  restore) exec openspot app restore "$(value openspot.item.data.path)" ;;
  schedule)
    case $(value setting.auto) in
      Daily) ;;
      Weekly) [ -z "$(find "$folder" -maxdepth 1 -name '*.openspot-backup' -mtime -6 2>/dev/null)" ] || exit 0 ;;
      *) exit 0 ;;
    esac
    [ -d "$folder" ] || { echo "Openspot couldn't back up, because $folder isn't there. Choose another folder in Backup." >&2; exit 1; }
    back_up
    ;;
  *)
    echo 'Backup cannot do that.' >&2
    exit 1
    ;;
esac
