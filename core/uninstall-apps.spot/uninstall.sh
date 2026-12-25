# The uninstall of an app: the page that shows its files by kind, and the move of the ticked kinds to the Trash.

turned_kinds="$data/uninstall-kept"
inventory="$data/uninstall-files"

# Each kind of file that an app leaves, in the order of the page: its name, whether it goes unless the person unticks
# it, and its title. A kind found by a guess, such as by the app's name, may be another app's, so it waits for a tick.
kinds='app	yes	{name}
data	yes	Data
caches	yes	Caches
settings	yes	Settings
helpers	yes	Background items
logs	yes	Logs
named	no	Found by name
installer	no	Installer files'

# Each place where an app may leave a file: its kind, the value that fills its {}, and the place. A place with * stands
# for each file that matches it. id is each bundle id of the app's code, group each of its app groups, exe the name of
# its program, name its name, lower its name in lower case, and dot its name in lower case unless a folder of the
# system or the shell holds that name.
places='data	id	~/Library/Application Support/{}
data	id	~/Library/Containers/{}
data	id	~/Library/Application Scripts/{}
data	id	~/Library/WebKit/{}
data	id	~/Library/Saved Application State/{}.savedState
data	id	~/Library/HTTPStorages/{}
data	id	~/Library/HTTPStorages/{}.binarycookies
data	id	~/Library/Cookies/{}.binarycookies
data	id	/Library/Application Support/{}
caches	id	~/Library/Caches/{}
caches	id	/Library/Caches/{}
settings	id	~/Library/Preferences/{}.plist
settings	id	~/Library/Preferences/ByHost/{}.*.plist
settings	id	/Library/Preferences/{}.plist
helpers	id	~/Library/LaunchAgents/{}.plist
helpers	id	~/Library/LaunchAgents/{}.*.plist
helpers	id	/Library/LaunchAgents/{}.plist
helpers	id	/Library/LaunchAgents/{}.*.plist
helpers	id	/Library/LaunchDaemons/{}.plist
helpers	id	/Library/LaunchDaemons/{}.*.plist
helpers	id	/Library/PrivilegedHelperTools/{}
logs	id	~/Library/Logs/{}
data	group	~/Library/Group Containers/{}
data	group	~/Library/Application Scripts/{}
logs	exe	~/Library/Logs/DiagnosticReports/{}-[0-9]*.ips
logs	exe	~/Library/Logs/DiagnosticReports/{}-[0-9]*.crash
named	name	~/Library/Application Support/{}
named	name	~/Library/Caches/{}
named	name	~/Library/Logs/{}
named	name	/Library/Application Support/{}
named	lower	~/.config/{}
named	dot	~/.{}'

# Prints the path of each bundle of code in an app: the app, and each app, extension, service and system extension in it.
bundles() {
  printf '%s\n' "$1"
  /usr/bin/find "$1/Contents" -maxdepth 7 -type d \( -name '*.app' -o -name '*.appex' -o -name '*.xpc' -o -name '*.systemextension' \) 2>/dev/null
}

# Prints the bundle id of each bundle of an app's code, and the name of each helper tool it installs, which is its id.
ids() {
  bundles "$1" | while IFS= read -r bundle; do plist_value "$bundle/Contents/Info.plist" CFBundleIdentifier; done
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

# Whether a value may fill a place of this key. The app itself gives its ids, groups and names, so one that holds a
# folder, a pattern or only dots would name files that are not its own.
fits() {
  case "$2" in
    '' | */*) return 1 ;;
    *[!.]*) ;;
    *) return 1 ;;
  esac
  case "$1" in
    id | group) case "$2" in *[!A-Za-z0-9._-]* | *..*) return 1 ;; esac ;;
    exe) case "$2" in *[*?[\\]*) return 1 ;; esac ;;
  esac
}

# Prints each place of the table whose value is this key, as its kind and its path, with {} filled by this value.
fill_places() {
  fits "$1" "$2" || return 0
  printf '%s\n' "$places" | while IFS='	' read -r kind key place; do
    [ "$key" = "$1" ] || continue
    path=${place%%\{\}*}$2${place#*\{\}}
    case "$path" in "~/"*) path=$HOME/${path#"~/"} ;; esac
    case "$place" in
      *\**) (
        IFS='
'
        for each in $path; do printf '%s\t%s\n' "$kind" "$each"; done
      ) ;;
      *) printf '%s\t%s\n' "$kind" "$path" ;;
    esac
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

# Prints each place where an app may leave a file, as its kind and its path, split by a tab, the app first.
places_of() {
  printf 'app\t%s\n' "$1"
  name=$(basename "$1" .app)
  exe=$(plist_value "$1/Contents/Info.plist" CFBundleExecutable)
  lower=$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')
  case "$lower" in
    ssh | config | local | cache | gnupg | trash | zsh | bash) dot= ;;
    *) dot=$lower ;;
  esac
  ids "$1" | sort -u | while IFS= read -r id; do fill_places id "$id"; done
  app_groups "$1" | sort -u | while IFS= read -r group; do fill_places group "$group"; done
  fill_places exe "${exe:-$name}"
  fill_places name "$name"
  fill_places lower "$lower"
  fill_places dot "$dot"
  receipts "$1"
}

# Keeps each file of an app that exists as its kind, its size in KB and its path, split by tabs, the app first.
take_inventory() {
  places_of "$1" | awk -F'\t' '!seen[$2]++' | while IFS='	' read -r kind path; do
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

# Whether a kind of the app's files goes to the Trash: as the table of kinds says, unless the person turned it.
chosen() {
  goes=$(printf '%s\n' "$kinds" | awk -F'\t' -v kind="$1" '$1 == kind { print $2 }')
  if grep -Fxq "$1" "$turned_kinds" 2>/dev/null; then [ "$goes" = no ]; else [ "$goes" = yes ]; fi
}

# Prints the page that asks which kinds of an app's files go to the Trash.
uninstall_page() {
  inventory_of "$app"
  name=$(basename "$app" .app)
  note=
  if is_running "$app"; then note=" $name is open, so it quits first."; fi
  if grep -q '^named	' "$inventory"; then note="$note Files found only by the app's name wait for your tick."; fi
  printf 'frame=%s\nclass=gap-inner\ndetail=Move the app and its files to the Trash.%s\n\n' "$route" "$note"
  printf 'box=files\nrole=list\n\n'
  printf 'button=press\nparent=files\ntitle=Keep\nclose=false\n\n'
  printf 'button=reveal\nparent=files\ntitle=Show in Finder\nclose=false\n\n'
  summary=$(awk -F'\t' '{ kb[$1] += $2; n[$1]++; if (!($1 in first)) first[$1] = $3 }
    END { for (k in n) printf "%s\t%d\t%d\t%s\n", k, kb[k], n[k], first[k] }' "$inventory")
  count=0
  total=0
  while IFS='	' read -r kind goes title; do
    line=$(printf '%s\n' "$summary" | grep "^$kind	") || continue
    rest=${line#*	}
    kb=${rest%%	*}
    rest=${rest#*	}
    n=${rest%%	*}
    first=${rest#*	}
    if [ "$n" -gt 1 ]; then where="$n items"; else where=$(openspot_tilde "$(dirname "$first")"); fi
    if chosen "$kind"; then
      ticked=true press=Keep count=$((count + 1)) total=$((total + kb))
    else
      ticked=false press='Move to Trash'
    fi
    case "$title" in "{name}") title=$name ;; esac
    openspot_item "$kind" "$title" "$(openspot_size "$kb") · $where" "$first" "checked=$ticked" parent=files "press=$press"
  done <<EOF
$kinds
EOF
  act=
  [ "$count" -eq 0 ] || act="Move $count to Trash · $(openspot_size "$total")"
  openspot_foot remove "$act" keep "Keep $name"
}

start_uninstall() {
  if of_macos "$item"; then
    echo "$(basename "$item" .app) is part of macOS, so it cannot be uninstalled." >&2
    exit 1
  fi
  rm -f "$turned_kinds"
  take_inventory "$item"
  openspot route push "uninstall:$item" --title "Uninstall $(basename "$item" .app)"
}

reveal_kind() {
  inventory_of "$app"
  awk -F'\t' -v kind="$item" '$1 == kind { print $3 }' "$inventory" | tr '\n' '\0' | xargs -0 open -R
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
    label=$(plist_value "$path" Label)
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
      "$HOME/Library/Preferences/ByHost/"*) ;;
      "$HOME/Library/Preferences/"*.plist)
        domain=${path##*/}
        defaults delete "${domain%.plist}" >/dev/null 2>&1
        ;;
    esac
  done
}

# Moves each file to the Trash with Finder, which asks for the admin password when a file needs it, and keeps Put Back.
# It prints Finder's error when it fails.
trash_files() {
  osascript -e 'on run paths' -e 'set targets to {}' -e 'repeat with p in paths' \
    -e 'set end of targets to ((POSIX file (p as text)) as alias)' -e 'end repeat' \
    -e 'tell application "Finder" to delete targets' -e 'end run' "$@" 2>&1 >/dev/null
}

# Prints "1 file" or "<n> files".
files_text() {
  if [ "$1" -eq 1 ]; then echo "1 file"; else echo "$1 files"; fi
}

# Moves each file of the kinds that go to the Trash, after the app quits and its background items stop.
remove_chosen() {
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
  if is_running "$app" && ! quit_and_wait "$app"; then
    echo "$name is still open, so Openspot moved nothing to the Trash. Quit $name, then try again." >&2
    exit 1
  fi
  stop_helpers "$@"
  if ! said=$(trash_files "$@"); then
    case "$said" in
      *"(-128)"*) echo "You cancelled, so $name stays where it is." >&2 ;;
      *"(-1743)"*)
        echo "Openspot cannot move $name to the Trash. Allow Openspot to control Finder in Privacy & Security, then try again." >&2
        automation_link
        ;;
      *) echo "Finder did not move $name to the Trash: $(said_text "$said")" >&2 ;;
    esac
    exit 1
  fi
  clear_settings "$@"
  rm -f "$turned_kinds"
  if [ "$1" != "$app" ]; then
    openspot notify "Moved $(files_text $#) of $name to the Trash"
  elif [ $# -eq 1 ]; then
    openspot notify "Moved $name to the Trash"
  else
    openspot notify "Moved $name and $(($# - 1)) of its files to the Trash"
  fi
  openspot route back
}
