#!/bin/sh
data=$OPENSPOT_DATA
. "$OPENSPOT_SH"
. "$(dirname "$0")/uninstall.sh"

# Prints the bundle of each running app, one a line.
running() {
  ps -axo comm= | awk '{ p = index($0, ".app/"); if (p && !seen[app = substr($0, 1, p + 3)]++) print app }'
}

is_running() {
  running | grep -Fxq "$1"
}

# Whether an app is part of macOS: its path, or the path its link leads to, is in /System.
of_macos() {
  case "$1" in /System/*) return 0 ;; esac
  [ -L "$1" ] || return 1
  case "$(cd -P "$1" 2>/dev/null && pwd -P)" in /System/*) return 0 ;; esac
  return 1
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

# Asks an app to quit, as its own Quit does, so that it can save its work. The id is an argument, since the app may write
# anything into it. It prints the error of osascript when it fails.
quit_app() {
  id=$(plist_value "$1/Contents/Info.plist" CFBundleIdentifier)
  if [ -n "$id" ]; then
    osascript -e 'on run argv' -e 'tell application id (item 1 of argv) to quit' -e 'end run' "$id" 2>&1 >/dev/null
  else
    osascript -e 'on run argv' -e 'tell application (item 1 of argv) to quit' -e 'end run' "$1" 2>&1 >/dev/null
  fi
}

# Asks an app to quit and waits up to 5 seconds for it to end. It fails when the app is still open.
quit_and_wait() {
  quit_app "$1" >/dev/null
  i=0
  while is_running "$1" && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
  ! is_running "$1"
}

# The page of an uninstall is uninstall:<path of the app>.
route=$(value openspot.route)
app=
case "$route" in
  uninstall:*) app=${route#uninstall:} ;;
esac
item=$(value openspot.item)

case "$1" in
  show) [ -z "$app" ] || uninstall_page ;;
  uninstall) item=$(value app) && start_uninstall ;;
  reveal) reveal_kind ;;
  press) openspot_toggle "$turned_kinds" "$item" ;;
  keep) openspot route back ;;
  remove) remove_chosen ;;
esac
