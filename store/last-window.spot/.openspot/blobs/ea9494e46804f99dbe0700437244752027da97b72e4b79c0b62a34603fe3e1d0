#!/bin/sh
. "$OPENSPOT_SH"

# Whether an app stays open: Finder, or one in the list by its path, its bundle ID, its name or the name of its file.
stays() {
  [ "$1" = com.apple.finder ] && return 0
  facts=$(lsappinfo info "$1")
  {
    echo "$1"
    printf '%s\n' "$facts" | sed -n '1s/^"\(.*\)" ASN.*/\1/p'
    printf '%s\n' "$facts" | sed -n 's|.*bundle path=".*/\(.*\)\.app".*|\1|p'
    printf '%s\n' "$facts" | sed -n 's|.*bundle path="\(.*\)".*|\1|p'
  } | grep -Fxiq -e "$(value setting.keep)"
}

# Waits, since an app may open its next window, then quits the app when no window is left. A list that fails says
# nothing about the windows, so the app stays open.
quit_when_empty() {
  sleep 2
  windows=$(openspot window list "$1" 2>/dev/null) || return 0
  [ -n "$windows" ] || openspot app quit "$1"
}

case "$1" in
  openspot.spot.install) openspot setting set keep "$(printf '/System/Applications/Music.app\n/System/Applications/Mail.app\n/System/Applications/Messages.app')" ;;
  openspot.window.close)
    app=$(value openspot.value)
    stays "$app" || quit_when_empty "$app"
    ;;
esac
