# The agents of New spot: the ones this Mac can run, where each works, and the chosen one. new.sh sources it.

# The apps that New spot knows, each a bundle id, a name, and for an editor where Claude Code works through its
# extension, its link scheme and its folder of extensions; a link opens a new Claude Code session there with the prompt.
# Codex ships as ChatGPT.app, so New spot shows the name of the app on the Mac, the one people know.
known_apps='com.anthropic.claudefordesktop|Claude||
com.openai.codex|Codex||
com.todesktop.230313mzl4w4u92|Cursor|cursor|.cursor
com.exafunction.windsurf|Windsurf|windsurf|.windsurf
com.microsoft.VSCode|VS Code|vscode|.vscode'

# The agents that New spot knows, each a key, the name people know it by, its command, the app it ships as, and the
# agent it runs as: claude or codex, which Openspot can run with no window.
known_agents='claude|Claude Code|claude|Claude|claude
codex|Codex|codex|Codex|codex
pi|Pi|pi||
gemini|Gemini CLI|gemini||
agy|Antigravity|agy||
kimi|Kimi|kimi||
opencode|opencode|opencode||
amp|Amp|amp||
cursor|Cursor|cursor-agent||
qwen|Qwen Code|qwen||
droid|Droid|droid||
copilot|Copilot|copilot||
goose|Goose|goose||
crush|Crush|crush||
aider|Aider|aider||'

# Prints the shell of the person when Openspot can run a line in it, or else zsh.
person_shell() {
  case ${SHELL-} in */zsh | */bash) printf '%s' "$SHELL" ;; *) printf /bin/zsh ;; esac
}

# Prints what the person's shell knows, as a terminal of theirs does: each of its aliases, and has <command> for each
# command of known_agents that it runs.
shell_look() {
  commands=$(printf '%s\n' "$known_agents" | cut -d '|' -f 3 | tr '\n' ' ')
  "$(person_shell)" -ic "alias; for c in $commands; do command -v \"\$c\" > /dev/null 2>&1 && echo \"has \$c\"; done" < /dev/null 2> /dev/null
}

# Prints an agent, in the form of known_agents and then its alias, for each alias in the look $1 that runs Claude Code
# or Codex, such as claude-personal for another account.
aliased() {
  printf '%s\n' "$1" | sed 's/^alias //' | while IFS='=' read -r word line; do
    case $word in '' | claude | codex | *[!A-Za-z0-9_.-]*) continue ;; esac
    kind=$(kind_of "$line")
    [ -z "$kind" ] || printf '%s|%s|%s||%s|%s\n' "$word" "$word" "$word" "$kind" "$word"
  done
}

# Prints claude or codex when the command line $1 runs Claude Code or Codex.
kind_of() {
  for each in claude codex; do
    printf ' %s ' "$1" | tr "'\"" '  ' | grep -q "[ /]$each " && { printf '%s' "$each"; return; }
  done
}

# Prints the terminals on this Mac, each followed by a space.
terminals() {
  for term in Ghostty iTerm Warp Terminal Rex; do
    app_path "$term" > /dev/null && printf '%s ' "$term"
  done
}

# Prints the ways of the agent $1, named $2, that runs as $3 by the word $4: Openspot when it runs as Claude Code or
# Codex, then the way $5 when there is one, then each terminal of $terms.
agent_ways() {
  [ -z "$3" ] || printf '%s|%s|openspot|Openspot||%s|%s\n' "$1" "$2" "$3" "$4"
  [ -z "${5-}" ] || printf '%s\n' "$5"
  for term in $terms; do
    printf '%s|%s|term-%s|%s|%s|%s|%s\n' "$1" "$2" "$(slug "$term")" "$term" "$term" "$3" "$4"
  done
}

# Prints each known app on this Mac as its name and its path, found by its bundle id wherever it is, or else by its
# name in an Applications folder.
installed_apps() {
  query=$(printf '%s\n' "$known_apps" | awk -F '|' '{ printf "%s kMDItemCFBundleIdentifier == \"%s\"", (NR > 1 ? " ||" : ""), $1 }')
  found=$(mdfind "$query" 2>/dev/null | grep '\.app$' | grep -v '/Library/')
  printf '%s\n' "$known_apps" | while IFS='|' read -r id name scheme extensions; do
    path=$(printf '%s\n' "$found" | while IFS= read -r app; do
      [ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist" 2>/dev/null)" = "$id" ] && { printf '%s' "$app"; break; }
    done)
    [ -n "$path" ] || path=$(app_path "$name") || path=$(app_path "$name (Beta)") || continue
    printf '%s|%s|%s|%s\n' "$name" "$path" "$scheme" "$extensions"
  done
}

app_path() {
  for path in "/Applications/$1.app" "$HOME/Applications/$1.app" "/System/Applications/Utilities/$1.app"; do
    [ -d "$path" ] && { printf '%s' "$path"; return; }
  done
  return 1
}

# Prints the path of the known app $1 among the apps that ways found, or fails.
app_of() {
  printf '%s\n' "$apps" | awk -F '|' -v name="$1" '$1 == name { print $2; found = 1; exit } END { exit !found }'
}

# Prints the word that runs the command $1 of an agent in the person's shell, as the look $2 found it: the command
# itself, or the path of the one inside the app that ships it, as Codex does. Fails when there is none.
agent_word() {
  printf '%s\n' "$2" | grep -qxF "has $1" && { printf '%s' "$1"; return; }
  [ "$1" = codex ] && ships=$(app_of Codex) && [ -x "$ships/Contents/Resources/codex-cli/bin/codex" ] &&
    { quote "$ships/Contents/Resources/codex-cli/bin/codex"; return; }
  return 1
}

slug() {
  printf '%s' "$1" | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9'
}

# Prints each way this Mac can run an agent, one line each, which way_of reads: the agent, its name, the place, the
# place's name, what opens it, the agent it runs as and the word that runs it. A place is Openspot, a terminal, or an app that takes the prompt in a link: the agent's own, or an editor
# with Claude Code. An app that takes no prompt adds nothing to Copy prompt, so New spot leaves it out.
ways() {
  apps=$(installed_apps)
  look=$(shell_look)
  terms=$(terminals)
  printf '%s\n%s\n' "$known_agents" "$(aliased "$look")" | while IFS='|' read -r key name bin app kind word; do
    [ -n "$key" ] || continue
    [ -n "$word" ] || [ -z "$bin" ] || word=$(agent_word "$bin" "$look") || word=
    ships=
    [ -z "$app" ] || ships=$(app_of "$app") || ships=
    shipped=
    [ -z "$ships" ] || shipped=$(printf '%s|%s|app-%s|%s|%s' "$key" "$name" "$(slug "$app")" "$(basename "$ships" .app)" "$ships")
    if [ -n "$word" ]; then
      agent_ways "$key" "$name" "$kind" "$word" "$shipped"
    elif [ -n "$shipped" ]; then
      printf '%s\n' "$shipped"
    else
      continue
    fi
    [ "$key" = claude ] || continue
    printf '%s\n' "$apps" | while IFS='|' read -r editor path scheme extensions; do
      [ -n "$extensions" ] && ls -d "$HOME/$extensions/extensions"/anthropic.claude-code-* > /dev/null 2>&1 &&
        printf '%s|%s|app-%s|%s|%s\n' "$key" "$name" "$scheme" "$editor" "$path"
    done
  done
}

# The ways of this Mac, kept from the last look, since finding them takes a second. Only an open of the sheet looks, after
# the sheet shows. Until the first look ends, the choices show that it goes on.
kept_ways="$OPENSPOT_DATA/ways"
all_ways=$(cat "$kept_ways" 2>/dev/null)
looking=
[ -f "$kept_ways" ] || looking=1

# Looks for the ways of this Mac and keeps them. A look that finds none leaves the last ones.
look() {
  found=$(ways)
  [ -n "$found" ] || found=$all_ways
  all_ways=$found
  looking=
  openspot_keep "$kept_ways" "$found"
}

# Prints the ways of the command of the person's own from Settings, in the form of ways: each terminal, and Openspot
# when the command runs Claude Code or Codex. No look keeps them, so a change in Settings shows at once.
own_ways() {
  line=$(value setting.custom)
  [ -n "$line" ] || return 0
  name=$(printf '%s' "$line" | awk '{ print $1 }')
  terms=$(terminals)
  agent_ways custom "${name##*/}" "$(kind_of "$line")" "$line"
}
own=$(own_ways)

# Prints each way: the kept ways of this Mac, then those of the person's own command.
ways_here() {
  printf '%s\n' "$all_ways"
  [ -z "$own" ] || printf '%s\n' "$own"
}

# The chosen agent and place: the ones in the form, or else, before it shows any, those of the settings.
agent=$(value input.agent)
[ -n "$agent" ] || agent=$(value setting.agent)
place=$(value input.place)
[ -n "$place" ] || place=$(value setting.place)

# Prints the chosen agent: the setting when this Mac still has it, or else the first.
chosen_agent() {
  ways_here | awk -F '|' -v want="$agent" 'NR == 1 { first = $1 } $1 == want { print $1; found = 1; exit } END { if (!found && first != "") print first }'
}

# Prints the chosen place of the agent $1: the setting when the agent has it, or else its first.
chosen_place() {
  ways_here | awk -F '|' -v a="$1" -v want="$place" '$1 != a { next } first == "" { first = $3 } $3 == want { print $3; found = 1; exit } END { if (!found && first != "") print first }'
}

# Prints the fact $3 of the way of the agent $1 at the place $2, or at any place that has it when $2 is empty: opens,
# kind (claude, codex or nothing) or word, the word that runs the agent in the person's shell.
way_of() {
  case $3 in opens) c=5 ;; kind) c=6 ;; word) c=7 ;; *) return 1 ;; esac
  ways_here | awk -F '|' -v a="$1" -v p="$2" -v c="$c" '$1 == a && (p == "" ? $c != "" : $3 == p) { print $c; found = 1; exit } END { exit !found }'
}

# Prints a word between single quotes for a shell script.
quote() {
  printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}
