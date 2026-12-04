#!/bin/sh
data=$OPENSPOT_DATA
kept="$data/uninstall-kept"
found="$data/app-list"
lib="$HOME/Library"
. "$OPENSPOT_SH"

# Prints the bundle of each running app, one a line.
running() {
  ps -axo comm= | awk '{ p = index($0, ".app/"); if (p && !seen[app = substr($0, 1, p + 3)]++) print app }'
}

# Runs find with these tests over the folders that hold apps.
in_app_folders() {
  find /Applications /System/Applications "$HOME/Applications" "$@" 2>/dev/null
}

# Keeps each app in the file of found apps as its name, a tab and its path, sorted by name. It looks for the apps again
# only when a folder that holds them changed since the last look started.
find_apps() {
  if [ ! -s "$found" ] || [ ! -f "$found.looked" ] || [ -n "$(in_app_folders -maxdepth 2 -name '*.app' -prune -o -type d -newer "$found.looked" -print -quit)" ]; then
    : >"$found.looked.$$"
    {
      in_app_folders -maxdepth 3 -name '*.app' -prune
      echo /System/Library/CoreServices/Finder.app
    } | awk -F/ '{ name = $NF; sub(/\.app$/, "", name); print name "\t" $0 }' \
      | sort -f -u > "$found.$$" && mv "$found.$$" "$found" && mv "$found.looked.$$" "$found.looked"
  fi
}

bundle_id() {
  /usr/bin/defaults read "$1/Contents/Info" CFBundleIdentifier 2>/dev/null
}

# Prints each file that an app leaves in the Library under its exact name. Another app of the same maker can share such a
# folder, such as Google, so a delete leaves them unless the person ticks them.
by_name() {
  name=$(basename "$1" .app)
  for path in "$lib/Application Support/$name" "$lib/Caches/$name" "$lib/Logs/$name"; do
    [ -e "$path" ] && printf '%s\n' "$path"
  done
}

# Prints each file that an app leaves in the Library: by its exact name, and by its bundle id.
leftovers() {
  by_name "$1"
  id=$(bundle_id "$1")
  [ -n "$id" ] || return 0
  for path in "$lib/Application Support/$id" "$lib/Caches/$id" "$lib/Preferences/$id.plist" "$lib/Containers/$id" \
    "$lib/Saved Application State/$id.savedState" "$lib/HTTPStorages/$id" "$lib/HTTPStorages/$id.binarycookies" \
    "$lib/WebKit/$id" "$lib/Logs/$id" "$lib/Cookies/$id.binarycookies" \
    "$lib/Group Containers/"*".$id" "$lib/Preferences/ByHost/$id."*.plist "$lib/LaunchAgents/$id"*.plist; do
    [ -e "$path" ] && printf '%s\n' "$path"
  done
}

# Whether a file of the app goes to the Trash: the app and each file of its bundle id unless the person unticked it, and
# a file of its name only when the person ticked it. The kept file holds each path that the person turned.
chosen() {
  turned=false
  grep -Fxq "$1" "$kept" 2>/dev/null && turned=true
  if printf '%s\n' "$names" | grep -Fxq "$1"; then [ "$turned" = true ]; else [ "$turned" = false ]; fi
}

# Asks an app to quit, as its own Quit does, so that it can save its work.
quit_app() {
  id=$(bundle_id "$1")
  if [ -n "$id" ]; then
    osascript -e "tell application id \"$id\" to quit" >/dev/null 2>&1 && return 0
  fi
  osascript -e "tell application \"$1\" to quit" >/dev/null 2>&1
}

apps() {
  printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+return\n\n'
  printf 'button=quit\ntitle=Quit\nshortcut=cmd+shift+q\nclose=false\n\n'
  printf 'button=uninstall\ntitle=Uninstall\nshortcut=cmd+backspace\nclose=false\n\n'
  live="$data/running"
  { echo; running; } > "$live"
  find_apps
  awk -F'\t' 'NR == FNR { live[$0] = 1; next }
      { printf "%s\t%s\t\t%s\t%s\t%s\n", $2, $1, $2, ($2 in live ? "value=true" : "hides=quit"), ($2 ~ /^\/System\// ? "hides=uninstall" : "") }' "$live" "$found" |
    openspot_items
}

# Prints the page that asks which files of an app go to the Trash.
uninstall_page() {
  app=$1
  files=$( { printf '%s\n' "$app"; leftovers "$app"; } )
  names=$(by_name "$app")
  note=
  [ -z "$names" ] || note=" A folder found only by the app's name waits for your tick."
  printf 'frame=%s\nclass=gap-part\ndetail=Move the app and its files to the Trash.%s\n\n' "$route" "$note"
  printf 'items=files\n\n'
  printf 'button=press\nparent=files\ntitle=Keep\nclose=false\n\n'
  marked=$(printf '%s\n' "$files" | while IFS= read -r path; do
    if chosen "$path"; then printf 'true\t%s\n' "$path"; else printf 'false\t%s\n' "$path"; fi
  done)
  count=$(printf '%s\n' "$marked" | grep -c '^true')
  printf '%s\n' "$marked" | while IFS='	' read -r ticked path; do
    where=$(dirname "$path" | sed "s#^$HOME#~#")
    openspot_item "$path" "$(basename "$path")" "$where" "$path"
    if [ "$ticked" = true ]; then printf 'value=true\nopen.title=Keep\n'; else printf 'value=false\nopen.title=Move to Trash\n'; fi
    openspot_kv parent files
  done
  printf '\nbox=end\nclass=gap-part pt-4\n'
  [ "$count" -eq 0 ] || printf '\nbutton=remove\nparent=end\nclass=bg-accent\ntitle=Move %s to Trash\nshortcut=cmd+return\nclose=false\n' "$count"
  printf '\nbutton=keep\nparent=end\ntitle=Keep %s\nclose=false\n' "$(basename "$app" .app)"
}

# Moves each file to the Trash with Finder, which asks for the admin password when a file needs it, and keeps Put Back.
# It prints Finder's error when it fails.
trash_files() {
  osascript -e 'on run paths' -e 'set targets to {}' -e 'repeat with p in paths' \
    -e 'set end of targets to ((POSIX file (p as text)) as alias)' -e 'end repeat' \
    -e 'tell application "Finder" to delete targets' -e 'end run' "$@" 2>&1 >/dev/null
}

# The page of an uninstall is uninstall:<path of the app>.
route=$(value route)
app=
case "$route" in
  uninstall:*) app=${route#uninstall:} ;;
esac

case "$1" in
  show)
    if [ -n "$app" ]; then uninstall_page "$app"; else apps; fi
    ;;
  reveal)
    open -R "$(value item)"
    ;;
  press)
    item=$(value item)
    if [ -n "$app" ]; then
      if grep -Fxq "$item" "$kept" 2>/dev/null; then grep -Fxv "$item" "$kept" > "$kept.$$"; else { cat "$kept" 2>/dev/null; printf '%s\n' "$item"; } > "$kept.$$"; fi
      mv "$kept.$$" "$kept"
    else
      open "$item"
    fi
    ;;
  quit)
    item=$(value item)
    if ! quit_app "$item"; then
      echo "Openspot cannot quit $(basename "$item" .app). Allow Openspot to control it in Privacy & Security, then try again." >&2
      echo "link=x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
      exit 1
    fi
    ;;
  uninstall)
    item=$(value item)
    case "$item" in
      /System/*) echo "$(basename "$item" .app) is part of macOS, so it cannot be uninstalled." >&2; exit 1 ;;
    esac
    rm -f "$kept"
    openspot route push "uninstall:$item" --title "Uninstall $(basename "$item" .app)"
    ;;
  keep)
    openspot route back
    ;;
  remove)
    [ -n "$app" ] || exit 0
    name=$(basename "$app" .app)
    if [ ! -e "$app" ]; then
      echo "$name is no longer in $(dirname "$app"), so there is nothing to move to the Trash." >&2
      exit 1
    fi
    names=$(by_name "$app")
    set --
    while IFS= read -r path; do
      chosen "$path" && set -- "$@" "$path"
    done <<EOF
$( { printf '%s\n' "$app"; leftovers "$app"; } )
EOF
    if [ $# -eq 0 ]; then
      echo "Nothing is ticked, so $name and its files stay where they are. Tick what goes to the Trash, then try again." >&2
      exit 1
    fi
    if [ "$1" = "$app" ] && running | grep -Fxq "$app"; then
      quit_app "$app"
      i=0
      while running | grep -Fxq "$app" && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
      if running | grep -Fxq "$app"; then
        echo "$name is still open, so Openspot did not move it to the Trash. Quit $name, then try again." >&2
        exit 1
      fi
    fi
    if ! said=$(trash_files "$@"); then
      case "$said" in
        *"(-128)"*) echo "You cancelled, so $name stays where it is." >&2 ;;
        *"(-1743)"*)
          echo "Openspot cannot move $name to the Trash. Allow Openspot to control Finder in Privacy & Security, then try again." >&2
          echo "link=x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
          ;;
        *) echo "Finder did not move $name to the Trash: $(printf '%s' "$said" | sed -e 's/^.*execution error: //' -e 's/ *(-[0-9]*)$//')" >&2 ;;
      esac
      exit 1
    fi
    rm -f "$kept"
    if [ "$1" != "$app" ]; then
      files="$# files"
      [ $# -gt 1 ] || files="1 file"
      openspot toast "Moved $files of $name to the Trash"
    else
      case $# in
        1) openspot toast "Moved $name to the Trash" ;;
        2) openspot toast "Moved $name and 1 of its files to the Trash" ;;
        *) openspot toast "Moved $name and $(($# - 1)) of its files to the Trash" ;;
      esac
    fi
    openspot route back
    ;;
esac
