# The build of New spot: it runs an agent with no window and tells the sheet each step, hands the words to an agent in
# a terminal and shows it as working until its session ends, or hands them to an app. new.sh sources it.

# Prints the words of the prompt that name the draft folder $1 of a new build.
draft_words() {
  printf 'Build the spot in the folder %s. Its spot.toml says state = "draft", so the spot shows nowhere while you build it: keep that line, and New spot takes it off when you are done.' "$1"
}

# Reads the agent's stream on stdin with the definition $1 of agent-stream.jq, and prints a line for each line that has one.
stream() {
  /usr/bin/jq -Rr -L "${0%/*}" "include \"agent-stream\"; $1" 2>/dev/null
}

# Prints the step of the last action in the agent's log $1, or nothing. It reads only the log's end, and a line cut there is
# not JSON, so it shows nothing.
action() {
  tail -c 262144 "$1" 2>/dev/null | stream step | tail -n 1
}

# Prints the time since the build $1 began, such as 1:05.
elapsed() {
  since=$(get "$1" began)
  [ -n "$since" ] || return 0
  s=$(($(date +%s) - since))
  printf '%d:%02d' $((s / 60)) $((s % 60))
}

# Prints the step of the build $1 with its time, such as Writing view.html · 1:05.
step_line() {
  printf '%s · %s' "$(get "$1" step)" "$(elapsed "$1")"
}

# Says whether the sheet of New spot shows, by the state $panel of the panel that watch last read.
in_sight() {
  case "$nl$panel" in *"${nl}open=true$nl"*"${nl}sheet=$OPENSPOT_ID$nl"*) return 0 ;; esac
  return 1
}

# Runs the command word $1 with the words after it in the person's shell, so that their aliases and PATH work, in the
# same process group, so that Stop ends it.
in_shell() {
  line=$1
  shift
  "$(person_shell)" -ic "set +m; $line \"\$@\"" "$line" "$@"
}

# Tells the sheet that the build $1 changed, so that it shows its new step or state.
build_changed() {
  openspot emit build build="$1" > /dev/null 2>&1 || true
}

# Prints a frame with the run's title and its step, which the card of New spot shows with sparkles in place of its icon.
progress() {
  # The Edit sheet of a spot hears no step of New spot, so its own run draws it again at each step.
  if [ -n "${OPENSPOT_EDIT-}" ]; then
    sheet ''
    printf -- '---\n'
    return
  fi
  printf 'frame=\nicon=sparkles\n'
  openspot_kv title "$work"
  openspot_kv detail "$(step_line "$build")"
  printf '\n---\n'
}

# Shows the build's step in a toast of work while the sheet is out of sight, from a few seconds into the build, and else
# takes the toast away.
notice() {
  if [ "$(($(date +%s) - began))" -ge 5 ] && ! in_sight; then
    openspot notify --work --id "build-$build" --detail "$(step_line "$build")" "$work" > /dev/null 2>&1 || true
  else
    openspot notify --remove "build-$build" > /dev/null 2>&1 || true
  fi
}

# Says whether the folder of the spot $1 holds a script: a file that runs, or a .js file.
has_script() {
  find "$folder/$1.spot" -maxdepth 1 -type f \( -perm -u+x -o -name '*.js' \) 2>/dev/null | grep -q .
}

# Takes the draft off the spot of the new build $1, and puts the spot at the top of the panel.
publish() {
  made=$(get "$1" spot)
  is_draft "$made" || return 0
  sed -i '' -E "/$draft_line/d" "$folder/$made.spot/spot.toml"
  openspot panel top "$made" > /dev/null 2>&1 || true
}

# Starts the build $1 of the spot it names: it keeps the run's pid, its start and its first step $2, and shows them.
begin() {
  build=$1
  mkdir -p "$folder" "${builds:?}/$1"
  name=$(get "$1" spot)
  if is_draft "$name"; then work='Building a spot…'; else work="Changing $name…"; fi
  put "$1" pid "$$"
  began=$(date +%s)
  put "$1" began "$began"
  put "$1" state running
  put "$1" step "$2"
  put "$1" said ''
  agent_pid=
  trap '[ -z "$agent_pid" ] || { pkill -TERM -P "$agent_pid"; kill -TERM "$agent_pid"; } 2>/dev/null; openspot notify --remove "build-$build" > /dev/null 2>&1; put "$build" state stopped; build_changed "$build"; exit 0' TERM INT
  shown_panel=true
  progress
  build_changed "$1"
}

# Shows the build's step and time while the command $1 says the agent works: each second while the panel shows, and
# every few seconds while it is hidden. It notices the agent's end within a tenth of a second, so the build ends with it.
# With a log, the step is the last action of the agent's stream.
watch() {
  shown=$(get "$build" step)
  ticks=0
  polls=0
  while "$1"; do
    sleep 0.1
    polls=$((polls + 1))
    [ $((polls % 10)) -eq 0 ] || continue
    ticks=$((ticks + 1))
    now=
    [ -z "${log-}" ] || now=$(action "$log")
    if [ -n "$now" ] && [ "$now" != "$shown" ]; then
      shown=$now
      put "$build" step "$now"
    fi
    if [ $((ticks % 4)) -eq 0 ]; then
      panel=$(openspot panel state 2>/dev/null)
      case "$nl$panel" in *"${nl}open=true$nl"*) shown_panel=true ;; *) shown_panel=false ;; esac
      [ -n "${OPENSPOT_EDIT-}" ] || notice
    elif [ "$shown_panel" = false ]; then
      continue
    fi
    progress
    build_changed "$build"
  done
}

# Ends the build with the agent's exit code $1 and the words $2 of its failure: a build that failed or made no spot
# says so, and else its spot shows.
finish() {
  if [ "$1" -ne 0 ] || ! has_script "$name"; then
    if [ "$1" -ne 0 ]; then said=$2; else said='The agent is done, but made no spot.'; fi
    openspot notify --remove "build-$build" > /dev/null 2>&1 || true
    put "$build" state failed
    put "$build" said "${said:-The agent stopped and gave no answer.}"
    build_changed "$build"
    [ -z "${OPENSPOT_EDIT-}" ] || { sheet ''; printf -- '---\n'; }
    echo "The agent stopped: ${said:-it gave no answer}." >&2
    exit 1
  fi
  # The build is done before its spot shows, so that the spot never comes while New spot still shows it as build.
  put "$build" state ready
  build_changed "$build"
  publish "$build"
  openspot notify --remove "build-$build" > /dev/null 2>&1 || true
  openspot notify "$name is ready." > /dev/null 2>&1 || true
  [ -z "${OPENSPOT_EDIT-}" ] || sheet ''
}

# Says whether the agent that runs with no window still runs.
agent_runs() {
  kill -0 "$agent_pid" 2>/dev/null
}

# Says whether the agent's session in a terminal goes on: it writes its exit code to the build's file ended when it ends.
session_runs() {
  [ ! -e "$builds/$build/ended" ]
}

# Runs the agent $2 with no window for the build $1, with the prompt $3 on its stdin, and shows the step that its
# stream last showed.
run() {
  kind=$(way_of "$2" '' kind)
  line=$(way_of "$2" '' word) || { echo "Openspot cannot find $2." >&2; exit 1; }
  words=$3
  begin "$1" 'Starting the agent…'
  log="$builds/$1/log"
  session=$(get "$1" session)
  openspot_path=$(command -v openspot)
  cd "$folder" || exit 1
  case $kind in
    claude)
      if [ -n "$session" ]; then
        set -- --resume "$session"
      else
        session=$(uuidgen | tr 'A-Z' 'a-z')
        put "$build" session "$session"
        set -- --session-id "$session"
      fi
      set -- -p "$@" --output-format stream-json --verbose --permission-mode acceptEdits --add-dir "$folder" \
        --allowedTools Read Write Edit Glob Grep "Bash($openspot_path:*)" "Bash(\"$openspot_path\":*)" "Bash(openspot:*)" \
        "Bash(chmod:*)" "Bash(mkdir:*)" "Bash(ls:*)" "Bash(cat:*)" "Bash(swift:*)" "Bash(swiftc:*)"
      ;;
    codex) set -- exec --json --skip-git-repo-check -s workspace-write -c sandbox_workspace_write.network_access=true -C "$folder" - ;;
    *) echo "Openspot cannot run $2 with no window." >&2; exit 1 ;;
  esac
  printf '%s' "$words" | in_shell "$line" "$@" > "$log" 2>&1 &
  agent_pid=$!
  watch agent_runs
  wait "$agent_pid"
  code=$?
  agent_pid=
  finish "$code" "$(stream failure < "$log" | awk 'NF { last = $0 } END { print last }' | cut -c 1-160)"
}

# Hands the build $1 to the agent $2 in a new tab of the terminal $3 with the prompt $4, and shows it as working there
# until its session ends.
hand_off() {
  begin "$1" "Working in $3"
  rm -f "$builds/$1/ended"
  terminal "$2" "$3" "$4" "$builds/$1/ended"
  watch session_runs
  finish "$(cat "$builds/$1/ended")" ''
}

# Stops the run of the build $1: its group when the run leads one, or else the run and its children.
stop() {
  pid=$(get "$1" pid)
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    group=$(ps -o pgid= -p "$pid" | tr -d ' ')
    if [ "$group" = "$pid" ]; then
      kill -TERM -- "-$pid" 2>/dev/null
    else
      pkill -TERM -P "$pid" 2>/dev/null
      kill -TERM "$pid" 2>/dev/null
    fi
    tries=0
    while kill -0 "$pid" 2>/dev/null && [ "$tries" -lt 30 ]; do
      sleep 0.1
      tries=$((tries + 1))
    done
  fi
  settle "$1"
}

# Opens a new tab of the terminal $2 that runs the agent $1 in the person's shell in the spots folder, with the prompt
# $3 as its first message. When the session ends, its exit code goes to the file $4.
terminal() {
  line=$(way_of "$1" '' word) || { echo "Openspot cannot find $1." >&2; exit 1; }
  mkdir -p "$folder" "$OPENSPOT_DATA/terminal"
  stamp=$(date +%s)
  printf '%s' "$3" > "$OPENSPOT_DATA/terminal/$stamp.prompt"
  case $(way_of "$1" '' kind) in
    claude) [ -z "$build" ] || { session=$(get "$build" session) && [ -n "$session" ] && line="$line --resume $session"; } ;;
    codex) line="$line -c sandbox_workspace_write.network_access=true" ;;
  esac
  {
    printf '#!/bin/sh\ncd %s || exit 1\n' "$(quote "$folder")"
    printf '%s -ic %s %s\n' "$(person_shell)" "$(quote "$line \"\$(cat \"\$0\")\"")" "$(quote "$OPENSPOT_DATA/terminal/$stamp.prompt")"
    [ -z "${4-}" ] || printf 'printf %%s "$?" > %s\n' "$(quote "$4")"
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
  mkdir -p "$folder"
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
