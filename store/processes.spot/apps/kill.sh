# Prints the pids of $1, split by spaces, that still run.
still_running() {
  [ -n "$1" ] || return 0
  ps -o pid=,stat= -p "$(printf '%s' "$1" | tr ' ' ',')" | awk '$2 !~ /^Z/ { printf "%s%s", (n++ ? " " : ""), $1 }'
}

# Asks each process of the apps on stdin, one key a line, to stop, gives them 3 seconds, then forces those that still run.
# An app that outlives that stays in the list and says so.
kill_apps() {
  k_keys=$(/bin/cat)
  [ -n "$k_keys" ] || return 0
  read_apps
  k_left=$(keys="$k_keys" awk -F '\t' 'BEGIN { n = split(ENVIRON["keys"], k, "\n"); for (i = 1; i <= n; i++) goes[k[i]] = 1 } $1 in goes { printf "%s%s", (c++ ? " " : ""), $4 }' "$data/processes")
  if [ -n "$k_left" ]; then
    printf '%s\n' "$k_keys" | mark_apps stopping
    date | openspot cache set change
    kill -TERM $k_left 2>/dev/null
    k_tries=0
    while k_left=$(still_running "$k_left"); [ -n "$k_left" ] && [ "$k_tries" -lt 15 ]; do
      sleep 0.2
      k_tries=$((k_tries + 1))
    done
    if [ -n "$k_left" ]; then
      kill -KILL $k_left 2>/dev/null
      sleep 0.3
      k_left=$(still_running "$k_left")
    fi
    read_apps
  fi
  printf '%s\n' "$k_keys" | mark_apps ""
  left="$k_left" awk -F '\t' 'BEGIN { n = split(ENVIRON["left"], p, " "); for (i = 1; i <= n; i++) runs[p[i]] = 1 } ($4 in runs) && !seen[$1]++ { print $1 }' "$data/processes" | mark_apps running
  read_order
  date | openspot cache set change
}
