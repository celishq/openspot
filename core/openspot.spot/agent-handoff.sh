# The hand-off of New spot: the prompt goes to an agent in a terminal or an app, where the person sees it work. new.sh
# sources it.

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
