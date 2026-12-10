#!/bin/sh
. "$OPENSPOT_SH"

# Backs up Openspot into the folder you pick, lists the backups there, newest first, and restores one behind a toast
# you can undo. Back up automatically runs at noon, and Weekly skips each day while a backup is under 6 days old.

folder=$(value setting.folder)

# Prints each backup in the folder, newest first, as its path, when it was made, its Mac and its version.
backups() {
  [ -d "$folder" ] || return 0
  for path in "$folder"/*.openspot-backup; do
    [ -f "$path/backup.json" ] || continue
    made=$(plutil -extract made raw -o - "$path/backup.json" 2>/dev/null) || continue
    mac=$(plutil -extract mac raw -o - "$path/backup.json" 2>/dev/null)
    version=$(plutil -extract version raw -o - "$path/backup.json" 2>/dev/null)
    printf '%s\t%s\t%s\t%s\n' "$made" "$path" "$mac" "$version"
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
  printf '%s\n' "$list" | while IFS="$(printf '\t')" read -r made path mac version; do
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
    openspot app backup "$folder" >/dev/null || exit 1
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
    exec openspot app backup "$folder" >/dev/null
    ;;
  *)
    echo 'Backup cannot do that.' >&2
    exit 1
    ;;
esac
