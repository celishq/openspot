#!/bin/sh
data=$OPENSPOT_DATA
app_list="$data/apps"
. "$OPENSPOT_SH"

# Prints the bundle of each running app, one a line.
running() {
  ps -axo comm= | awk '{ p = index($0, ".app/"); if (p && !seen[app = substr($0, 1, p + 3)]++) print app }'
}

# Runs find with these tests over the folders that hold apps.
in_app_folders() {
  find /Applications /System/Applications "$HOME/Applications" "$@" 2>/dev/null
}

# Keeps each app in the app list as its name, an empty field and its path, split by tabs and sorted by name. It looks
# for the apps again only when a folder that holds them changed since the last look started.
find_apps() {
  if [ ! -s "$app_list" ] || [ ! -f "$app_list.looked" ] || [ -n "$(in_app_folders -maxdepth 2 -name '*.app' -prune -o -type d -newer "$app_list.looked" -print -quit)" ]; then
    : >"$app_list.looked.$$"
    {
      in_app_folders -maxdepth 3 -name '*.app' -prune
      echo /System/Library/CoreServices/Finder.app
    } | awk -F/ '{ name = $NF; sub(/\.app$/, "", name); print name "\t\t" $0 }' \
      | sort -f -u > "$app_list.$$" && mv "$app_list.$$" "$app_list" && mv "$app_list.looked.$$" "$app_list.looked"
  fi
}

plist_value() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null
}

# Asks an app to quit by its bundle ID, as its own Quit does, so that it can save its work.
quit() {
  id=$(plist_value "$item/Contents/Info.plist" CFBundleIdentifier)
  openspot apps quit "${id:-$(basename "$item" .app)}"
}

apps() {
  printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+return\n\n'
  printf 'button=quit\ntitle=Quit\nshortcut=cmd+shift+q\nclose=false\n\n'
  live="$data/running"
  { echo; running; } > "$live"
  find_apps
  awk -F'\t' 'NR == FNR { live[$0] = 1; next }
      { printf "%s\t%s\t\t%s\tfile=%s\t%s\n", $3, $1, $3, $3, ($3 in live ? "checked=true" : "hides=quit") }' "$live" "$app_list" |
    openspot_items
}

item=$(value openspot.item)

case "$1" in
  show) apps ;;
  reveal) openspot file open --reveal "$item" ;;
  press) openspot file open "$item" ;;
  list)
    find_apps
    printf 'out=\n'
    awk -F'\t' '{ print "apps=" $3 }' "$app_list"
    ;;
  quit) quit ;;
esac
