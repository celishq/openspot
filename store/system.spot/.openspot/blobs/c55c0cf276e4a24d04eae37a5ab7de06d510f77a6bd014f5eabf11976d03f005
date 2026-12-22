# Gives each app on stdin, one key a line, the mark $1 in place of the one it has: ticked, stopping, or running when it
# outlived a kill. An empty mark takes its mark off.
mark_apps() {
  touch "$data/marks"
  keys=$(/bin/cat) awk -F '\t' -v mark="$1" '
    BEGIN { n = split(ENVIRON["keys"], key, "\n"); for (i = 1; i <= n; i++) given[key[i]] = 1 }
    !($2 in given)
    END { if (mark != "") for (i = 1; i <= n; i++) if (key[i] != "") print mark "\t" key[i] }' "$data/marks" | openspot_keep "$data/marks"
}

# Ticks the app of the key $1, or unticks it. An app that is stopping stays as it is.
tick_app() {
  case $(kept marks | awk -F '\t' -v key="$(esc "$1")" '$2 == key { print $1 }') in
    stopping) ;;
    ticked) printf '%s\n' "$1" | mark_apps "" ;;
    *) printf '%s\n' "$1" | mark_apps ticked ;;
  esac
}
