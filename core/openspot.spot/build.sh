# The agent of New spot: it runs one with no window and shows each step, or hands the words to one in a terminal or an
# app, where the person sees it work. new.sh sources it.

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

# Shows the step $1 of the agent: on the card of New spot, with sparkles in place of its icon, and in each sheet that
# lists the agent. The Edit sheet of a spot hears no event of New spot, so its own run draws it again.
show_step() {
  openspot_keep "$runs/$$/step" "$1"
  if [ -n "$spot" ]; then
    sheet "$(cat "$draft" 2>/dev/null)"
  else
    printf 'frame=\nicon=sparkles\n'
    openspot_kv title "$work"
    openspot_kv detail "$1"
    printf '\n'
  fi
  printf -- '---\n'
  openspot emit build run="$$" > /dev/null 2>&1 || true
}

# Ends what this call keeps of its agent, and tells the sheets that list it.
ended() {
  rm -rf "${runs:?}/$$"
  openspot emit build run="$$" > /dev/null 2>&1 || true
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
  if [ -n "$spot" ]; then work="Changing $spot…"; else work='Building a spot…'; fi
  openspot_keep "$runs/$$/title" "$(printf '%s' "$text" | tr '\n' ' ' | cut -c 1-60)"
  openspot_keep "$runs/$$/spot" "$spot"
  agent_pid=
  trap '[ -z "$agent_pid" ] || { pkill -TERM -P "$agent_pid"; kill -TERM "$agent_pid"; } 2>/dev/null; ended; exit 0' TERM INT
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
  ended
  [ "$code" -eq 0 ] || { echo "The agent stopped: ${said:-it gave no answer}." >&2; exit 1; }
}

# Stops the call $1 that runs an agent: its group when it leads one, or else the call and its children.
stop() {
  is_live "$1" || return 0
  group=$(ps -o pgid= -p "$1" | tr -d ' ')
  if [ "$group" = "$1" ]; then
    kill -TERM -- "-$1" 2>/dev/null
  else
    pkill -TERM -P "$1" 2>/dev/null
    kill -TERM "$1" 2>/dev/null
  fi
}

# Opens a new tab of the terminal $2 that runs the agent $1 in the person's shell in the spots folder, with the prompt
# $3 as its first message.
terminal() {
  line=$(way_of "$1" '' word) || { echo "Openspot cannot find $1." >&2; exit 1; }
  mkdir -p "$OPENSPOT_DATA/terminal"
  stamp=$(date +%s)
  printf '%s' "$3" > "$OPENSPOT_DATA/terminal/$stamp.prompt"
  [ "$(way_of "$1" '' kind)" != codex ] || line="$line -c sandbox_workspace_write.network_access=true"
  {
    printf '#!/bin/sh\ncd %s || exit 1\n' "$(quote "$folder")"
    printf '%s -ic %s %s\n' "$(person_shell)" "$(quote "$line \"\$(cat \"\$0\")\"")" "$(quote "$OPENSPOT_DATA/terminal/$stamp.prompt")"
  } > "$OPENSPOT_DATA/terminal/$stamp.command"
  chmod +x "$OPENSPOT_DATA/terminal/$stamp.command"
  case $2 in
    Ghostty) open -na Ghostty --args -e "$OPENSPOT_DATA/terminal/$stamp.command" ;;
    Rex) "$(rex_command)" run --cwd "$folder" -- "$OPENSPOT_DATA/terminal/$stamp.command" > /dev/null ;;
    *) open -a "$2" "$OPENSPOT_DATA/terminal/$stamp.command" ;;
  esac || { echo "Openspot cannot open $2." >&2; exit 1; }
}

# Prints the rex command: the one on the PATH, or else the one that Rex.app installs.
rex_command() {
  command -v rex || printf '%s' "$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
}

# Prints $1 with each byte as %XX, for a link.
encoded() {
  printf '%s' "$1" | LC_ALL=C od -An -tx1 -v | tr -d ' \n' | sed 's/../%&/g'
}

# Prints the bundle id of the app in front.
front() {
  lsappinfo info -only bundleid "$(lsappinfo front)" 2>/dev/null | sed -n 's/.*="\(.*\)"/\1/p'
}

# Waits until the app at $1 is in front, for ten seconds at most, then a moment more for its new session to show. Fails
# when another app is in front by then, so that no key lands in it.
await_front() {
  id=$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist" 2>/dev/null)
  tries=0
  while [ "$(front)" != "$id" ] && [ $tries -lt 50 ]; do
    sleep 0.2
    tries=$((tries + 1))
  done
  sleep 1.5
  [ "$(front)" = "$id" ]
}

# Starts a new session of the agent in the app at $2, the place $1, in the spots folder, and sends it the words $3. The
# Claude, Codex and an editor with Claude Code open the session by a link.
in_app() {
  name=$(basename "$2" .app)
  # Each app takes the prompt in a link, so nothing is pasted and no Accessibility is asked. A link only fills the box,
  # and the person presses Return. The link names no folder, as a launcher does: Claude and ChatGPT ask to trust the
  # folder of every link that names one, so the session opens in the folder the person last chose, and the prompt
  # names the spots folder by its whole path.
  prompt=$(encoded "$3")
  case $1 in
    app-claude) open "claude://code/new?q=$prompt" ;;
    app-codex) open "codex://new?prompt=$prompt" ;;
    app-*) open -a "$2" "$folder" && open "${1#app-}://anthropic.claude-code/open?prompt=$prompt" ;;
  esac || { echo "Openspot cannot open $name." >&2; exit 1; }
  openspot notify "Press Return in $name to start."
}

# Prints a word between single quotes for a shell script.
quote() {
  printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}
