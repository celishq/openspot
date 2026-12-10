#!/bin/sh
data=$OPENSPOT_DATA
kept="$data/uninstall-kept"
found="$data/apps"
inventory="$data/uninstall-files"
lib="$HOME/Library"
sys=/Library
. "$OPENSPOT_SH"

# Prints the bundle of each running app, one a line.
running() {
  ps -axo comm= | awk '{ p = index($0, ".app/"); if (p && !seen[app = substr($0, 1, p + 3)]++) print app }'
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

# Keeps each app in the file of found apps as its name, macos when it is part of macOS, and its path, split by tabs and
# sorted by name. It looks for the apps again
# only when a folder that holds them changed since the last look started.
find_apps() {
  if [ ! -s "$found" ] || [ ! -f "$found.looked" ] || [ -n "$(in_app_folders -maxdepth 2 -name '*.app' -prune -o -type d -newer "$found.looked" -print -quit)" ]; then
    : >"$found.looked.$$"
    {
      in_app_folders -maxdepth 3 -name '*.app' -prune
      echo /System/Library/CoreServices/Finder.app
    } | awk -F/ '{ name = $NF; sub(/\.app$/, "", name); print name "\t" $0 }' \
      | sort -f -u | while IFS='	' read -r name path; do
        if of_macos "$path"; then printf '%s\tmacos\t%s\n' "$name" "$path"; else printf '%s\t\t%s\n' "$name" "$path"; fi
      done > "$found.$$" && mv "$found.$$" "$found" && mv "$found.looked.$$" "$found.looked"
  fi
}

bundle_id() {
  /usr/bin/defaults read "$1/Contents/Info" CFBundleIdentifier 2>/dev/null
}

# Prints the path of each bundle of code in an app: the app, and each app, extension, service and system extension in it.
bundles() {
  printf '%s\n' "$1"
  /usr/bin/find "$1/Contents" -maxdepth 7 -type d \( -name '*.app' -o -name '*.appex' -o -name '*.xpc' -o -name '*.systemextension' \) 2>/dev/null
}

plist_value() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null
}

# Prints the bundle id of each bundle of an app's code, and the name of each helper tool it installs, which is its id.
ids() {
  bundles "$1" | while IFS= read -r bundle; do plist_value "$bundle" CFBundleIdentifier; done
  for tool in "$1/Contents/Library/LaunchServices/"*; do
    [ -f "$tool" ] && basename "$tool"
  done
}

# Prints each app group that the signature of a bundle of an app's code names, which is the name of its group container.
app_groups() {
  bundles "$1" | while IFS= read -r bundle; do
    codesign -d --entitlements - --xml "$bundle" 2>/dev/null |
      plutil -extract 'com\.apple\.security\.application-groups' xml1 -o - - 2>/dev/null |
      sed -n 's|.*<string>\(.*\)</string>.*|\1|p'
  done
}

# Prints each file that an installer package of the app put outside the app, and the package's receipt.
receipts() {
  pkgutil --file-info "$1" 2>/dev/null | sed -n 's/^pkgid: //p' | sort -u | while IFS= read -r pkg; do
    root=$(pkgutil --pkg-info "$pkg" 2>/dev/null |
      awk -F': ' '$1 == "volume" { v = $2 } $1 == "location" { l = $2; sub(/^\.?\/?/, "", l) } END { print v l }')
    pkgutil --only-files --files "$pkg" 2>/dev/null |
      awk -v root="${root%/}" -v app="$1/" '{ path = root "/" $0; if (index(path, app) != 1) print "installer\t" path }'
    printf 'installer\t%s\n' "/var/db/receipts/$pkg.bom" "/var/db/receipts/$pkg.plist"
  done
}

# Prints each place where an app may leave a file, as its kind and its path, split by a tab. A file of the app's bundle
# ids, its groups and its crash reports is its own. A file found by its name may be another's, such as a maker's folder,
# and so may a file that its installer put outside it.
candidates() {
  printf 'app\t%s\n' "$1"
  name=$(basename "$1" .app)
  exe=$(plist_value "$1" CFBundleExecutable)
  [ -n "$exe" ] || exe=$name
  lower=$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')
  ids "$1" | sort -u | while IFS= read -r id; do
    [ -n "$id" ] || continue
    printf 'data\t%s\n' "$lib/Application Support/$id" "$lib/Containers/$id" "$lib/Application Scripts/$id" "$lib/WebKit/$id" \
      "$lib/Saved Application State/$id.savedState" "$lib/HTTPStorages/$id" "$lib/HTTPStorages/$id.binarycookies" \
      "$lib/Cookies/$id.binarycookies" "$sys/Application Support/$id"
    printf 'caches\t%s\n' "$lib/Caches/$id" "$sys/Caches/$id"
    printf 'settings\t%s\n' "$lib/Preferences/$id.plist" "$lib/Preferences/ByHost/$id."*.plist "$sys/Preferences/$id.plist"
    printf 'helpers\t%s\n' "$lib/LaunchAgents/$id.plist" "$lib/LaunchAgents/$id."*.plist "$sys/LaunchAgents/$id.plist" \
      "$sys/LaunchAgents/$id."*.plist "$sys/LaunchDaemons/$id.plist" "$sys/LaunchDaemons/$id."*.plist "$sys/PrivilegedHelperTools/$id"
    printf 'logs\t%s\n' "$lib/Logs/$id"
  done
  app_groups "$1" | sort -u | while IFS= read -r group; do
    [ -n "$group" ] && printf 'data\t%s\n' "$lib/Group Containers/$group" "$lib/Application Scripts/$group"
  done
  printf 'logs\t%s\n' "$lib/Logs/DiagnosticReports/$exe-"[0-9]*.ips "$lib/Logs/DiagnosticReports/$exe-"[0-9]*.crash
  printf 'named\t%s\n' "$lib/Application Support/$name" "$lib/Caches/$name" "$lib/Logs/$name" "$sys/Application Support/$name" \
    "$HOME/.config/$lower"
  case "$lower" in
    ssh | config | local | cache | gnupg | trash | zsh | bash) ;;
    *) printf 'named\t%s\n' "$HOME/.$lower" ;;
  esac
  receipts "$1"
}

# Keeps each file of an app that exists as its kind, its size in KB and its path, split by tabs, the app first.
take_inventory() {
  candidates "$1" | awk -F'\t' '!seen[$2]++' | while IFS='	' read -r kind path; do
    if [ -e "$path" ] || [ -L "$path" ]; then printf '%s\t%s\n' "$kind" "$path"; fi
  done > "$inventory.$$.found"
  cut -f2- "$inventory.$$.found" | tr '\n' '\0' | xargs -0 du -sk 2>/dev/null > "$inventory.$$.sizes"
  awk -F'\t' 'NR == FNR { kb[$2] = $1; next } { printf "%s\t%d\t%s\n", $1, kb[$2], $2 }' "$inventory.$$.sizes" "$inventory.$$.found" \
    > "$inventory.$$" && mv "$inventory.$$" "$inventory"
  rm -f "$inventory.$$.found" "$inventory.$$.sizes"
}

inventory_of() {
  [ "$(head -n 1 "$inventory" 2>/dev/null | cut -f3-)" = "$1" ] || take_inventory "$1"
}

size_text() {
  awk -v kb="$1" 'BEGIN { if (kb >= 1048576) printf "%.1f GB", kb / 1048576; else if (kb >= 1024) printf "%d MB", kb / 1024; else printf "%d KB", kb }'
}

title_of() {
  case "$1" in
    app) basename "$app" .app ;;
    data) echo Data ;;
    caches) echo Caches ;;
    settings) echo Settings ;;
    helpers) echo "Background items" ;;
    logs) echo Logs ;;
    named) echo "Found by name" ;;
    installer) echo "Installer files" ;;
  esac
}

# Whether a kind of the app's files goes to the Trash: each kind of its own unless the person unticked it, and a kind
# that may be another's only when the person ticked it. The kept file holds each kind that the person turned.
chosen() {
  turned=false
  grep -Fxq "$1" "$kept" 2>/dev/null && turned=true
  case "$1" in
    named | installer) [ "$turned" = true ] ;;
    *) [ "$turned" = false ] ;;
  esac
}

# Stops each background item among these files, so that it does not run on from the Trash. A daemon of the system stops
# after the admin password.
stop_helpers() {
  daemons=
  for path; do
    case "$path" in
      */LaunchAgents/*.plist | */LaunchDaemons/*.plist) ;;
      *) continue ;;
    esac
    label=$(/usr/libexec/PlistBuddy -c 'Print :Label' "$path" 2>/dev/null)
    case "$label" in
      '' | *[!A-Za-z0-9._-]*) continue ;;
    esac
    case "$path" in
      */LaunchAgents/*) launchctl bootout "gui/$(id -u)/$label" >/dev/null 2>&1 ;;
      *) daemons="$daemons launchctl bootout system/$label;" ;;
    esac
  done
  [ -z "$daemons" ] || osascript -e "do shell script \"$daemons true\" with administrator privileges" >/dev/null 2>&1
}

# Drops the settings that macOS keeps in memory for each settings file among these files, so that the app does not find
# them again.
clear_settings() {
  for path; do
    case "$path" in
      "$lib/Preferences/ByHost/"*) ;;
      "$lib/Preferences/"*.plist)
        domain=${path##*/}
        defaults delete "${domain%.plist}" >/dev/null 2>&1
        ;;
    esac
  done
}

# Asks an app to quit, as its own Quit does, so that it can save its work. It prints the error of osascript when it fails.
quit_app() {
  id=$(bundle_id "$1")
  if [ -n "$id" ]; then
    osascript -e "tell application id \"$id\" to quit" 2>&1 >/dev/null
  else
    osascript -e "tell application \"$1\" to quit" 2>&1 >/dev/null
  fi
}

apps() {
  printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+return\n\n'
  printf 'button=quit\ntitle=Quit\nshortcut=cmd+shift+q\nclose=false\n\n'
  printf 'button=uninstall\ntitle=Uninstall\nshortcut=cmd+backspace\nwait=Finding its files…\nclose=false\n\n'
  live="$data/running"
  { echo; running; } > "$live"
  find_apps
  awk -F'\t' 'NR == FNR { live[$0] = 1; next }
      { printf "%s\t%s\t\t%s\t%s\t%s\n", $3, $1, $3, ($3 in live ? "checked=true" : "hides=quit"), ($2 == "macos" ? "hides=uninstall" : "") }' "$live" "$found" |
    openspot_items
}

# Prints the page that asks which kinds of an app's files go to the Trash.
uninstall_page() {
  inventory_of "$app"
  name=$(basename "$app" .app)
  note=
  if running | grep -Fxq "$app"; then note=" $name is open, so it quits first."; fi
  if grep -q '^named	' "$inventory"; then note="$note Files found only by the app's name wait for your tick."; fi
  printf 'frame=%s\nclass=gap-inner\ndetail=Move the app and its files to the Trash.%s\n\n' "$route" "$note"
  printf 'box=files\nrole=list\n\n'
  printf 'button=press\nparent=files\ntitle=Keep\nclose=false\n\n'
  printf 'button=reveal\nparent=files\ntitle=Show in Finder\nclose=false\n\n'
  summary=$(awk -F'\t' '{ kb[$1] += $2; n[$1]++; if (!($1 in first)) first[$1] = $3 }
    END { for (k in n) printf "%s\t%d\t%d\t%s\n", k, kb[k], n[k], first[k] }' "$inventory")
  count=0
  total=0
  for kind in app data caches settings helpers logs named installer; do
    line=$(printf '%s\n' "$summary" | grep "^$kind	") || continue
    rest=${line#*	}
    kb=${rest%%	*}
    rest=${rest#*	}
    n=${rest%%	*}
    first=${rest#*	}
    if [ "$n" -gt 1 ]; then where="$n items"; else where=$(dirname "$first" | sed "s#^$HOME#~#"); fi
    if chosen "$kind"; then
      ticked=true press=Keep count=$((count + 1)) total=$((total + kb))
    else
      ticked=false press='Move to Trash'
    fi
    openspot_item "$kind" "$(title_of "$kind")" "$(size_text "$kb") · $where" "$first" "checked=$ticked" parent=files "press=$press"
  done
  act=
  [ "$count" -eq 0 ] || act="Move $count to Trash · $(size_text "$total")"
  openspot_foot remove "$act" keep "Keep $name"
}

# Moves each file to the Trash with Finder, which asks for the admin password when a file needs it, and keeps Put Back.
# It prints Finder's error when it fails.
trash_files() {
  osascript -e 'on run paths' -e 'set targets to {}' -e 'repeat with p in paths' \
    -e 'set end of targets to ((POSIX file (p as text)) as alias)' -e 'end repeat' \
    -e 'tell application "Finder" to delete targets' -e 'end run' "$@" 2>&1 >/dev/null
}

# The page of an uninstall is uninstall:<path of the app>.
route=$(value openspot.route)
app=
case "$route" in
  uninstall:*) app=${route#uninstall:} ;;
esac

case "$1" in
  show)
    if [ -n "$app" ]; then uninstall_page "$app"; else apps; fi
    ;;
  reveal)
    item=$(value openspot.item)
    if [ -n "$app" ]; then
      inventory_of "$app"
      awk -F'\t' -v kind="$item" '$1 == kind { print $3 }' "$inventory" | tr '\n' '\0' | xargs -0 open -R
    else
      open -R "$item"
    fi
    ;;
  press)
    item=$(value openspot.item)
    if [ -n "$app" ]; then
      openspot_toggle "$kept" "$item"
    else
      open "$item"
    fi
    ;;
  quit)
    item=$(value openspot.item)
    name=$(basename "$item" .app)
    if ! said=$(quit_app "$item"); then
      case "$said" in
        *"(-1743)"*)
          echo "Openspot cannot quit $name. Allow Openspot to control it in Privacy & Security, then try again." >&2
          echo "link=x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
          ;;
        *"(-128)"*) echo "$name stayed open, since it cancelled the quit." >&2 ;;
        *) echo "$name did not quit: $(printf '%s' "$said" | sed -e 's/^.*execution error: //' -e 's/ *(-[0-9]*)$//')" >&2 ;;
      esac
      exit 1
    fi
    ;;
  uninstall)
    item=$(value openspot.item)
    if of_macos "$item"; then
      echo "$(basename "$item" .app) is part of macOS, so it cannot be uninstalled." >&2
      exit 1
    fi
    rm -f "$kept"
    take_inventory "$item"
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
    inventory_of "$app"
    set --
    while IFS='	' read -r kind kb path; do
      if chosen "$kind" && { [ -e "$path" ] || [ -L "$path" ]; }; then set -- "$@" "$path"; fi
    done < "$inventory"
    if [ $# -eq 0 ]; then
      echo "Nothing is ticked, so $name and its files stay where they are. Tick what goes to the Trash, then try again." >&2
      exit 1
    fi
    if running | grep -Fxq "$app"; then
      quit_app "$app" >/dev/null
      i=0
      while running | grep -Fxq "$app" && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
      if running | grep -Fxq "$app"; then
        echo "$name is still open, so Openspot moved nothing to the Trash. Quit $name, then try again." >&2
        exit 1
      fi
    fi
    stop_helpers "$@"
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
    clear_settings "$@"
    rm -f "$kept"
    if [ "$1" != "$app" ]; then
      files="$# files"
      [ $# -gt 1 ] || files="1 file"
      openspot notify "Moved $files of $name to the Trash"
    else
      case $# in
        1) openspot notify "Moved $name to the Trash" ;;
        2) openspot notify "Moved $name and 1 of its files to the Trash" ;;
        *) openspot notify "Moved $name and $(($# - 1)) of its files to the Trash" ;;
      esac
    fi
    openspot route back
    ;;
esac
