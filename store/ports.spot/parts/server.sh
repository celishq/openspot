# What the name of a database or a queue holds, for awk. It has no page to open.
databases='[Pp]ostgres|[Pp]ostgis|[Mm]y[Ss][Qq][Ll]|[Mm]aria|[Rr]edis|[Vv]alkey|[Mm]ongo|[Mm]emcached|[Cc]assandra|[Rr]abbit[Mm][Qq]|[Kk]afka|[Nn]ats'

# Prints the folder of each process of $1, split by commas, with its project and the branch of it.
server_folders() {
  lsof -a -d cwd -p "$1" -Fpn 2>/dev/null | awk '/^p/ { pid = substr($0, 2) } /^n/ { print pid "\t" substr($0, 2) }' |
    while IFS='	' read -r pid folder; do
      root=$(project "$folder")
      printf '%s\t%s\t%s\t%s\n' "$pid" "$folder" "$root" "$([ -z "$root" ] || branch "$root")"
    done
}

# Prints each port that a process of yours holds. Workers that share the port of their parent are one server, whose CPU and
# memory sum up all that it started.
read_servers() {
  lsof -nP -a -u "$(id -u)" -iTCP -sTCP:LISTEN -Fpn 2>/dev/null > "$work/listens"
  pids=$(awk '/^p/ { printf "%s%s", (n++ ? "," : ""), substr($0, 2) }' "$work/listens")
  [ -n "$pids" ] || return 0
  ps -xo pid=,ppid=,pcpu=,rss=,etime=,comm= > "$work/processes"
  ps -ww -o pid=,command= -p "$pids" > "$work/commands"
  server_folders "$pids" > "$work/folders"
  LC_ALL=C awk -v work="$work" -v databases="$databases" "$port_columns"'
    function base(path) { sub(/.*\//, "", path); return path }
    function seconds(text,  days, part, count) {
      days = 0
      if (split(text, part, "-") == 2) { days = part[1]; text = part[2] }
      count = split(text, part, ":")
      return days * 86400 + (count == 3 ? part[1] * 3600 + part[2] * 60 + part[3] : part[1] * 60 + part[2])
    }
    function since(s) { return s < 60 ? "now" : s < 3600 ? int(s / 60) " min" : s < 86400 ? int(s / 3600) " h" : int(s / 86400) " d" }
    function app_of(path) { return match(path, /\/[^\/]+\.app\//) ? substr(path, 1, RSTART + RLENGTH - 2) : "" }
    function app_name(path) { path = base(app_of(path)); sub(/\.app$/, "", path); return path }
    function is_macos(path) { return path ~ /^\/(System\/|usr\/(libexec|sbin)\/|sbin\/|Library\/Apple\/)/ && path !~ /\/(Ruby|Python|Perl)[^\/]*\.framework\// || path ~ /\/Openspot( Nightly)?\.app\/Contents\/MacOS\// }
    function short_command(pid,  word, count, i, out, first) {
      count = split(line_of[pid], word, " "); first = 1
      if (path_of[pid] !~ / / && count > 1 && base(word[1]) ~ /^(node|bun|deno|[Pp]ython[0-9.]*|ruby|perl|php|sh|bash|zsh)$/ && word[2] ~ /\//) first = 2
      for (i = first; i <= count; i++) out = out (i > first ? " " : "") (word[i] ~ /^-*[^ ]*:\/\// ? word[i] : base(word[i]))
      sub(/^[^ ]+ -m /, "", out); sub(/ -.*/, "", out); sub(/ [0-9.*]+:[0-9]+$/, "", out)
      return out
    }
    function started_by(pid,  depth) {
      for (pid = parent[pid]; pid > 1 && depth++ < 40; pid = parent[pid]) {
        if (base(path_of[pid]) in agents) return agents[base(path_of[pid])]
        if (app_of(path_of[pid]) != "") return app_name(path_of[pid])
      }
      return ""
    }
    function is_under(pid, top) { for (; pid > 1; pid = parent[pid]) if (pid == top) return 1; return 0 }
    function lead_of(number, pid,  up, lead) {
      lead = pid
      for (up = parent[pid]; up > 1; up = parent[up]) if ((number, up) in listens) lead = up
      return lead
    }
    BEGIN {
      agents["claude"] = "Claude Code"; agents["codex"] = "Codex"; agents["gemini"] = "Gemini CLI"; agents["opencode"] = "OpenCode"; agents["cursor-agent"] = "Cursor Agent"
      while ((getline row < (work "/processes")) > 0) {
        split(row, f, " "); pid = f[1]; parent[pid] = f[2]; load[pid] = f[3]; rss[pid] = f[4]; runs[pid] = seconds(f[5])
        sub(/^ *[^ ]+ +[^ ]+ +[^ ]+ +[^ ]+ +[^ ]+ +/, "", row); sub(/ +$/, "", row); path_of[pid] = row
      }
      while ((getline row < (work "/commands")) > 0) { split(row, f, " "); sub(/^ *[0-9]+ +/, "", row); gsub(/\t/, " ", row); sub(/ +$/, "", row); line_of[f[1]] = row }
      while ((getline row < (work "/folders")) > 0) { split(row, f, "\t"); folder_of[f[1]] = f[2]; project_of[f[1]] = f[3]; branch_of[f[1]] = f[4] }
    }
    /^p/ { pid = substr($0, 2) }
    /^n/ {
      match($0, /:[0-9]+$/); number = substr($0, RSTART + 1); host = substr($0, 2, RSTART - 2)
      listens[number, pid] = 1
      if (host !~ /^(127\.|\[::1\])/) reached[number, pid] = 1
    }
    END {
      for (each in listens) {
        split(each, part, SUBSEP); lead = lead_of(part[1], part[2])
        team = workers[part[1], lead]; workers[part[1], lead] = team (team == "" ? "" : " ") part[2]
        if (each in reached) open[part[1], lead] = 1
      }
      for (each in workers) {
        split(each, part, SUBSEP); pid = part[2]; path = path_of[pid]; $0 = ""
        for (other in parent) if (is_under(other, pid)) { $cpu += load[other]; $memory += rss[other] }
        $kind = is_macos(path) ? "macos" : project_of[pid] != "" ? "project" : "other"
        $key = part[1] "-" pid; $port = part[1]; $holder = workers[each]
        $app = app_name(path) == "Python" ? "" : app_of(path); $name = $app == "" ? short_command(pid) : app_name(path)
        $project = project_of[pid]; $branch = branch_of[pid]; $stores = base(path) ~ databases; $network = (each in open)
        $age = since(runs[pid]); $command = line_of[pid]; $folder = folder_of[pid]; $starter = started_by(pid)
        print
      }
    }' "$work/listens"
}

# Prints the pids of $1, split by spaces, that still run.
still_running() {
  ps -o pid=,stat= -p "$(printf %s "$1" | tr ' ' ',')" | awk '$2 !~ /^Z/ { printf "%s%s", (n++ ? " " : ""), $1 }'
}

# Asks the server of the pids $1, split by spaces, to quit, and forces it after 3 seconds. Prints what to do when it still
# runs then.
stop_server() {
  kill -TERM $1 2>/dev/null
  tries=0
  left=$1
  while left=$(still_running "$left"); [ -n "$left" ] && [ "$tries" -lt 15 ]; do
    sleep 0.2
    tries=$((tries + 1))
  done
  [ -n "$left" ] || return 0
  kill -KILL $left 2>/dev/null
  sleep 0.3
  [ -n "$(still_running "$left")" ] || return 0
  printf 'Stop it in Activity Monitor.'
  return 1
}
