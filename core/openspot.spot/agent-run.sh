# A run of New spot: an agent at work in Openspot with no window, its step, its Stop and its row. new.sh sources it.

# Reads the agent's stream on stdin with the definition $1 of agent-stream.jq, and prints a line for each line that has one.
stream() {
  /usr/bin/jq -Rr -L "${0%/*}" "include \"agent-stream\"; $1" 2>/dev/null
}

# Prints the step of the last action in the agent's log $1, or nothing. It reads only the log's end, and a line cut there is
# not JSON, so it shows nothing.
action() {
  tail -c 262144 "$1" 2>/dev/null | stream step | tail -n 1
}

# Runs the command word $1 with the words after it in the person's shell, so that their aliases and PATH work, in the
# same process group, so that Stop ends it.
in_shell() {
  line=$1
  shift
  "$(person_shell)" -ic "set +m; $line \"\$@\"" "$line" "$@"
}

# Shows the step $1 of the run: on the card of New spot, with sparkles in place of its icon, and in each sheet that
# lists the run. The Edit sheet of a spot hears no event of New spot, so its own run draws it again.
show_step() {
  openspot_keep "$runs/$$/step" "$1"
  if [ -n "$spot" ]; then
    sheet ''
  else
    printf 'frame=\nicon=sparkles\n'
    openspot_kv title "$title"
    openspot_kv detail "$1"
    printf '\n'
  fi
  printf -- '---\n'
  openspot emit run id="$$" > /dev/null 2>&1 || true
}

# Ends what this call keeps of its run, and tells the sheets that list it.
end_run() {
  rm -rf "${runs:?}/$$"
  openspot emit run id="$$" > /dev/null 2>&1 || true
}

# Runs the agent $1 with no window, with the prompt $2 on its stdin, and shows each step of its stream until it ends. It
# shows the last step again every 20 seconds, since Openspot stops a call that prints nothing for a minute.
run() {
  kind=$(way_of "$1" '' kind)
  line=$(way_of "$1" '' word) || { echo "Openspot cannot find $1." >&2; exit 1; }
  words=$2
  openspot_path=$(command -v openspot)
  cd "$folder" || exit 1
  case $kind in
    claude)
      set -- -p --output-format stream-json --verbose --permission-mode acceptEdits --add-dir "$folder" \
        --allowedTools Read Write Edit Glob Grep "Bash($openspot_path:*)" "Bash(\"$openspot_path\":*)" "Bash(openspot:*)" \
        "Bash(chmod:*)" "Bash(mkdir:*)" "Bash(ls:*)" "Bash(cat:*)" "Bash(swift:*)" "Bash(swiftc:*)"
      ;;
    codex) set -- exec --json --skip-git-repo-check -s workspace-write -c sandbox_workspace_write.network_access=true -C "$folder" - ;;
    *) echo "Openspot cannot run $1 with no window." >&2; exit 1 ;;
  esac
  if [ -n "$spot" ]; then title="Changing $spot…"; else title='Building a spot…'; fi
  openspot_keep "$runs/$$/asked" "$(printf '%s' "$text" | tr '\n' ' ')"
  openspot_keep "$runs/$$/spot" "$spot"
  agent_pid=
  trap '[ -z "$agent_pid" ] || { pkill -TERM -P "$agent_pid"; kill -TERM "$agent_pid"; } 2>/dev/null; end_run; exit 0' TERM INT
  log="$runs/$$/log"
  shown='Starting the agent…'
  show_step "$shown"
  printf '%s' "$words" | in_shell "$line" "$@" > "$log" 2>&1 &
  agent_pid=$!
  polls=0
  while kill -0 "$agent_pid" 2>/dev/null; do
    sleep 0.1
    polls=$((polls + 1))
    [ $((polls % 10)) -eq 0 ] || continue
    now=$(action "$log")
    if [ -n "$now" ] && [ "$now" != "$shown" ]; then
      shown=$now
      show_step "$shown"
    elif [ $((polls % 200)) -eq 0 ]; then
      show_step "$shown"
    fi
  done
  wait "$agent_pid"
  code=$?
  agent_pid=
  said=$(stream failure < "$log" | awk 'NF { last = $0 } END { print last }' | cut -c 1-160)
  said=${said%.}
  end_run
  [ "$code" -eq 0 ] || { echo "The agent stopped: ${said:-it gave no answer}." >&2; exit 1; }
}

# Stops the run $1, which is a call of New spot: its group when it leads one, or else the call and its children.
stop_run() {
  is_live "$1" || return 0
  group=$(ps -o pgid= -p "$1" | tr -d ' ')
  if [ "$group" = "$1" ]; then
    kill -TERM -- "-$1" 2>/dev/null
  else
    pkill -TERM -P "$1" 2>/dev/null
    kill -TERM "$1" 2>/dev/null
  fi
}

# Says whether the process $1 is still a call of New spot, and not another that took its number since.
is_live() {
  case $(ps -o command= -p "$1" 2>/dev/null) in *new.sh*) return 0 ;; esac
  return 1
}

# Prints the id of each run for this sheet, the newest first: each of them on New spot, and those
# that change the spot on its Edit sheet. A run is an agent at work in Openspot, with no window: a folder in `runs`,
# named by the process of its call, which holds the words it was asked with and its step, and goes with it.
live_runs() {
  ls -1t "$runs" 2>/dev/null | while IFS= read -r id; do
    is_live "$id" || { rm -rf "${runs:?}/$id"; continue; }
    [ -z "$spot" ] || [ "$(cat "$runs/$id/spot" 2>/dev/null)" = "$spot" ] || continue
    printf '%s\n' "$id"
  done
}

# Prints the section of the runs in $live, a row for each: sparkles that grow star by star, its title over its step,
# and Stop. It gives up its height before the field does, and then its rows scroll under its head.
runs_section() {
  printf '\nbox=runs\nparent=form\nclass=flex-col gap-0\n'
  printf '\ntext=runs-head\nparent=runs\nclass=font-detail font-medium text-secondary shrink-0 pt-2 pb-1\nvalue=Building\n'
  printf '\nbox=runs-list\nparent=runs\nclass=flex-col gap-0 overflow-y-auto\n'
  printf '%s\n' "$live" | while IFS= read -r id; do
    printf '\nbox=run-%s\nparent=runs-list\nclass=flex-row items-center gap-2 py-1\n' "$id"
    printf '\npicture=run-%s-icon\nparent=run-%s\nvalue=sparkles\nclass=text-accent animate-pulse\n' "$id" "$id"
    printf '\nbox=run-%s-words\nparent=run-%s\nclass=grow\n' "$id" "$id"
    openspot_words "run-$id-title" "$(cut -c 1-60 "$runs/$id/asked")" "$(cat "$runs/$id/step")" "run-$id-words"
    printf '\nbutton=stop-%s\nparent=run-%s\ntitle=Stop\nicon=stop.fill\nclass=rounded-full sr-only\nclose=false\n' "$id" "$id"
  done
}
