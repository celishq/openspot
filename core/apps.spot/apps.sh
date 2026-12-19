#!/bin/sh
data=$OPENSPOT_DATA
app_list="$data/apps"
. "$OPENSPOT_SH"
. "$(dirname "$0")/uninstall.sh"

# Prints the bundle of each running app, one a line.
running() {
  ps -axo comm= | awk '{ p = index($0, ".app/"); if (p && !seen[app = substr($0, 1, p + 3)]++) print app }'
}

is_running() {
  running | grep -Fxq "$1"
}

# Runs find with these tests over the folders that hold apps.
in_app_folders() {
  find /Applications /System/Applications "$HOME/Applications" "$@" 2>/dev/null
}

# Whether an app is part of macOS: its path, or the path its link leads to, is in /System.
of_macos() {
  case "$1" in /System/*) return 0 ;; esac
  [ -L "$1" ] || return 1
  case "$(cd -P "$1" 2>/dev/null && pwd -P)" in /System/*) return 0 ;; esac
  return 1
}

# Keeps each app in the app list as its name, macos when it is part of macOS, and its path, split by tabs and sorted by
# name. It looks for the apps again only when a folder that holds them changed since the last look started.
find_apps() {
  if [ ! -s "$app_list" ] || [ ! -f "$app_list.looked" ] || [ -n "$(in_app_folders -maxdepth 2 -name '*.app' -prune -o -type d -newer "$app_list.looked" -print -quit)" ]; then
    : >"$app_list.looked.$$"
    {
      in_app_folders -maxdepth 3 -name '*.app' -prune
      echo /System/Library/CoreServices/Finder.app
    } | awk -F/ '{ name = $NF; sub(/\.app$/, "", name); print name "\t" $0 }' \
      | sort -f -u | while IFS='	' read -r name path; do
        if of_macos "$path"; then printf '%s\tmacos\t%s\n' "$name" "$path"; else printf '%s\t\t%s\n' "$name" "$path"; fi
      done > "$app_list.$$" && mv "$app_list.$$" "$app_list" && mv "$app_list.looked.$$" "$app_list.looked"
  fi
}

plist_value() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null
}

# Prints what an error of osascript says, without its place in the script and its number.
said_text() {
  printf '%s' "$1" | sed -e 's/^.*execution error: //' -e 's/ *(-[0-9]*)$//'
}

automation_link() {
  echo "link=x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
}

# Asks an app to quit, as its own Quit does, so that it can save its work. It prints the error of osascript when it fails.
quit_app() {
  id=$(plist_value "$1/Contents/Info.plist" CFBundleIdentifier)
  if [ -n "$id" ]; then
    osascript -e "tell application id \"$id\" to quit" 2>&1 >/dev/null
  else
    osascript -e "tell application \"$1\" to quit" 2>&1 >/dev/null
  fi
}

# Asks an app to quit and waits up to 5 seconds for it to end. It fails when the app is still open.
quit_and_wait() {
  quit_app "$1" >/dev/null
  i=0
  while is_running "$1" && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
  ! is_running "$1"
}

apps() {
  printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+return\n\n'
  printf 'button=quit\ntitle=Quit\nshortcut=cmd+shift+q\nclose=false\n\n'
  printf 'button=uninstall\ntitle=Uninstall\nshortcut=cmd+backspace\nwait=Finding its files…\nclose=false\n\n'
  live="$data/running"
  { echo; running; } > "$live"
  find_apps
  awk -F'\t' 'NR == FNR { live[$0] = 1; next }
      { printf "%s\t%s\t\t%s\t%s\t%s\n", $3, $1, $3, ($3 in live ? "checked=true" : "hides=quit"), ($2 == "macos" ? "hides=uninstall" : "") }' "$live" "$app_list" |
    openspot_items
}

quit() {
  name=$(basename "$item" .app)
  if ! said=$(quit_app "$item"); then
    case "$said" in
      *"(-1743)"*)
        echo "Openspot cannot quit $name. Allow Openspot to control it in Privacy & Security, then try again." >&2
        automation_link
        ;;
      *"(-128)"*) echo "$name stayed open, since it cancelled the quit." >&2 ;;
      *) echo "$name did not quit: $(said_text "$said")" >&2 ;;
    esac
    exit 1
  fi
}

# The page of an uninstall is uninstall:<path of the app>, and the list of apps has no route.
route=$(value openspot.route)
app=
case "$route" in
  uninstall:*) app=${route#uninstall:} ;;
esac
item=$(value openspot.item)

case "${app:+uninstall}:$1" in
  :show) apps ;;
  uninstall:show) uninstall_page ;;
  :reveal) openspot file open --reveal "$item" ;;
  uninstall:reveal) reveal_kind ;;
  :press) openspot file open "$item" ;;
  uninstall:press) openspot_toggle "$turned_kinds" "$item" ;;
  *:quit) quit ;;
  *:uninstall) start_uninstall ;;
  *:keep) openspot route back ;;
  uninstall:remove) remove_chosen ;;
esac
