# Prints one line for each of your processes that you can stop, with the app it belongs to: the app's key, its name, its
# icon, the pid, the CPU, the memory in KB, the seconds it runs, and the program's own name. The helpers of an app share
# its key. A program of no app is keyed later by its folder, so its key is empty here. The processes of macOS, of
# Openspot and of what Openspot started stay out, and so do the widgets of the apps of macOS.
own_processes() {
  ps -xo pid=,ppid=,pcpu=,rss=,etime=,comm= | LC_ALL=C awk '
    function seconds(text,  days, part, count) {
      days = 0
      if (split(text, part, "-") == 2) { days = part[1]; text = part[2] }
      count = split(text, part, ":")
      return days * 86400 + (count == 3 ? part[1] * 3600 + part[2] * 60 + part[3] : part[1] * 60 + part[2])
    }
    function ours(pid,  depth) {
      for (depth = 0; depth < 40 && pid > 1; depth++) { if (path[pid] ~ /\/Openspot( Nightly)?\.app\//) return 1; pid = parent[pid] }
      return 0
    }
    {
      pid = $1; parent[pid] = $2; cpu[pid] = $3; rss[pid] = $4; age[pid] = seconds($5)
      sub(/^ *[^ ]+ +[^ ]+ +[^ ]+ +[^ ]+ +[^ ]+ +/, ""); sub(/ +$/, "")
      path[pid] = $0; order[++count] = pid
    }
    END {
      for (i = 1; i <= count; i++) {
        pid = order[i]; file = path[pid]
        if (file == "" || file ~ /^\(/ || ours(pid)) continue
        key = ""; icon = "terminal"
        if (file ~ /\/com\.apple\.WebKit\./) { key = "web-pages"; name = "Web pages"; icon = "safari" }
        else {
          apps = file; sub(/^\/System\/Volumes\/Preboot\/Cryptexes\/App/, "", apps)
          if (apps ~ /^\/(System\/(Library|iOSSupport|Cryptexes|Volumes|DriverKit)|usr\/(libexec|sbin)|sbin|Library\/(Apple|Developer\/PrivateFrameworks))\//) continue
          if (apps ~ /^\/System\/Applications\/.*\.appex\//) continue
          if (match(file, /\/[^\/]+\.app\//)) {
            key = substr(file, 1, RSTART + RLENGTH - 2); icon = key
            name = substr(file, RSTART + 1, RLENGTH - 6)
          } else { name = file; sub(/^-/, "", name); sub(/.*\//, "", name); if (name == "login") continue }
        }
        program = file; sub(/^-/, "", program); sub(/.*\//, "", program)
        printf "%s\t%s\t%s\t%d\t%s\t%d\t%d\t%s\n", key, name, icon, pid, cpu[pid], rss[pid], age[pid], program
      }
    }'
}

# Adds the folder as the last field of each line of `own_processes` on stdin, and keys a program of no app by its name
# and its folder. It looks up the folder of a process once, and keeps it.
placed() {
  p_lines=$(/bin/cat)
  p_new=$(printf '%s\n' "$p_lines" | awk -F '\t' -v kept="$data/folders" '
    BEGIN { while ((getline line < kept) > 0) { split(line, f, "\t"); seen[f[1] "\t" f[2]] = 1 } }
    $1 == "" && $4 != "" && !(($4 "\t" $2) in seen) { printf "%s%s", (n++ ? "," : ""), $4 }')
  p_found=
  [ -z "$p_new" ] || p_found=$(lsof -a -d cwd -p "$p_new" -Fpn 2>/dev/null | awk '/^p/ { pid = substr($0, 2) } /^n/ { print pid "\t" substr($0, 2) }')
  p_lines=$(printf '%s\n' "$p_lines" | found="$p_found" awk -F '\t' -v kept="$data/folders" -v home="$HOME" '
    BEGIN {
      OFS = "\t"
      while ((getline line < kept) > 0) { split(line, f, "\t"); folder[f[1] "\t" f[2]] = f[3] }
      n = split(ENVIRON["found"], l, "\n")
      for (i = 1; i <= n; i++) { split(l[i], f, "\t"); fresh[f[1]] = f[2] }
    }
    $1 != "" { print $0, ""; next }
    $4 != "" {
      id = $4 "\t" $2
      where = (id in folder) ? folder[id] : fresh[$4]
      if (index(where, home) == 1) where = "~" substr(where, length(home) + 1)
      $1 = $2 "@" where
      print $0, where
    }')
  printf '%s\n' "$p_lines" | awk -F '\t' '$9 != "" || $1 ~ /@$/ { print $4 "\t" $2 "\t" $9 }' | openspot_keep "$data/folders"
  printf '%s\n' "$p_lines"
}

# Reads your processes into the file `processes`, and sums them into the file `apps`, one line for each app: its key, name,
# icon, folder, CPU, memory in KB, count of processes and age. A load, or the first read after a pause, adds a point to the
# graph of each app.
read_apps() {
  own_processes | placed | openspot_keep "$data/processes"
  LC_ALL=C awk -F '\t' '
    $1 != "" { name[$1] = $2; icon[$1] = $3; folder[$1] = $9; cpu[$1] += $5; kb[$1] += $6; count[$1]++; if ($7 > age[$1]) age[$1] = $7 }
    END { for (key in name) printf "%s\t%s\t%s\t%s\t%s\t%d\t%d\t%d\n", key, name[key], icon[key], folder[key], cpu[key], kb[key], count[key], age[key] }
  ' "$data/processes" | openspot_keep "$data/apps"
  [ "$event" = openspot.system.load ] || [ ! -s "$data/history" ] || return 0
  touch "$data/history"
  awk -F '\t' -v kept="$data/history" '
    function last(text,  n, p, i, out) {
      n = split(text, p, " ")
      for (i = (n > 60 ? n - 59 : 1); i <= n; i++) out = out (out == "" ? "" : " ") p[i]
      return out
    }
    BEGIN { while ((getline line < kept) > 0) { split(line, f, "\t"); cpus[f[1]] = f[2]; sizes[f[1]] = f[3] } }
    { printf "%s\t%s\t%s\n", $1, last(cpus[$1] " " $5), last(sizes[$1] " " $6) }
  ' "$data/apps" | openspot_keep "$data/history"
}

# Succeeds when no read came for 15 seconds, so that the points of the graphs would no longer be 5 seconds apart.
paused() {
  [ -f "$data/apps" ] && [ $(($(/bin/date +%s) - $(/usr/bin/stat -f %m "$data/apps"))) -lt 15 ] && return 1
  return 0
}
