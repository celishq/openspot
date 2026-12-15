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

# Prints what the list sorts by: cpu or memory.
sorted_by() {
  [ "$(kept sort)" = memory ] && echo memory || echo cpu
}

# Keeps the order of the apps. With no order kept it sorts them, and else it keeps each app in its place and adds a new one
# at the end.
read_order() {
  [ -f "$data/order" ] || : > "$data/order"
  [ "$(sorted_by)" = cpu ] && o_field=5 || o_field=6
  LC_ALL=C sort -t '	' -k$o_field,${o_field}nr -k1,1 "$data/apps" | awk -F '\t' -v kept="$data/order" '
    { live[$1] = 1; line[++n] = $1 }
    END {
      while ((getline key < kept) > 0) if (key in live) { print key; delete live[key] }
      for (i = 1; i <= n; i++) if (line[i] in live) print line[i]
    }' | openspot_keep "$data/order"
}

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

# Prints a row for each app, with its peek and its own Kill, and the foot that kills the ticked ones.
app_rows() {
  touch "$data/marks"
  LC_ALL=C awk -F '\t' -v order="$data/order" -v history="$data/history" -v marks="$data/marks" -v apps="$data/apps" '
    function text(value) { gsub(/\\/, "\\\\", value); return value }
    function size(kb) { return kb >= 1048576 ? sprintf("%.1f GB", kb / 1048576) : sprintf("%d MB", kb / 1024) }
    function share(cpu) { return sprintf("%d%%", cpu + 0.5) }
    function since(s) { return s < 60 ? "Just started" : s < 3600 ? sprintf("Running for %d min", s / 60) : s < 86400 ? sprintf("Running for %d h", s / 3600) : sprintf("Running for %d day%s", s / 86400, s < 172800 ? "" : "s") }
    function last(path,  n, p) { n = split(path, p, "/"); return n > 1 && p[n] != "" ? p[n] : path }
    function series(id, title, shown, points, box,  p, n, i) {
      printf "\nnumber=%s\nparent=%s\nvariant=series\ntitle=%s\nkeep=60\ndisplay=%s\nclass=h-28\n", id, box, title, shown
      n = split(points, p, " ")
      for (i = 1; i <= n; i++) print "value=" p[i]
    }
    BEGIN {
      while ((getline line < history) > 0) { split(line, f, "\t"); cpus[f[1]] = f[2]; sizes[f[1]] = f[3] }
      while ((getline line < marks) > 0) { split(line, f, "\t"); mark[f[2]] = f[1] }
      while ((getline line < apps) > 0) {
        split(line, f, "\t"); key = f[1]
        name[key] = f[2]; icon[key] = f[3]; folder[key] = f[4]; cpu[key] = f[5]; kb[key] = f[6]; count[key] = f[7]; age[key] = f[8]
      }
    }
    { n = ++read[$1]; program[$1, n] = $8; part_cpu[$1, n] = $5; part_kb[$1, n] = $6 }
    END {
      while ((getline key < order) > 0) {
        if (!(key in name)) continue
        row = "app-" ++rows
        detail = mark[key] == "stopping" ? "Stopping" : mark[key] == "running" ? "Still running" : last(folder[key])
        if (mark[key] != "stopping" && count[key] > 1) detail = detail (detail == "" ? "" : " · ") count[key] " processes"
        printf "\nitem=%s\nparent=apps\ntitle=%s\ndetail=%s\nicon=%s\nchecked=%s\ndata.app=%s\nclose=false\n", row, text(name[key]), text(detail), text(icon[key]), (mark[key] == "ticked" ? "true" : "false"), text(key)
        printf "\nnumber=%s-use\nparent=%s\nvalue=%d\ndisplay=%s · %s\n", row, row, cpu[key], share(cpu[key]), size(kb[key])
        printf "\nbutton=press\nparent=%s\ntitle=%s\n", row, (mark[key] == "ticked" ? "Untick" : "Tick")
        printf "\nbox=%s-peek\nrole=peek\nparent=%s\nclass=flex-col gap-inner\n", row, row
        printf "\ntext=%s-name\nparent=%s-peek\nclass=font-title truncate\nvalue=%s\n", row, row, text(name[key])
        printf "\ntext=%s-since\nparent=%s-peek\nclass=font-detail text-secondary truncate\nvalue=%s\n", row, row, text(since(age[key]) (count[key] > 1 ? " · " count[key] " processes" : "") (folder[key] == "" ? "" : " · " folder[key]))
        series(row "-cpu", "CPU", share(cpu[key]), cpus[key], row "-peek")
        series(row "-memory", "Memory", size(kb[key]), sizes[key], row "-peek")
        if (count[key] > 1) {
          printf "\nnumber=%s-parts\nparent=%s-peek\nvariant=list\ndisplay=\n", row, row
          for (shown = 1; shown <= 3 && shown <= count[key]; shown++) {
            best = 0
            for (i = 1; i <= count[key]; i++) if (!((key, i) in used) && (!best || part_cpu[key, i] + part_kb[key, i] / 1048576 > part_cpu[key, best] + part_kb[key, best] / 1048576)) best = i
            used[key, best] = 1
            printf "\nnumber=%s-part-%d\nparent=%s-parts\ntitle=%s\nvalue=%d\ndisplay=%s · %s\n", row, shown, row, text(program[key, best]), part_kb[key, best], share(part_cpu[key, best]), size(part_kb[key, best])
          }
        }
        if (mark[key] == "ticked") { picked++; freed += kb[key]; names[picked] = name[key]; given = given "data.app=" text(key) "\n" }
      }
      printf "\nbutton=kill\ntitle=Kill\nicon=xmark.octagon\nscope=item\nshortcut=cmd+backspace\nconfirm=Killing the app. Unsaved work in it is lost.\nclose=false\n"
      if (picked) {
        all = picked > 3 ? picked " apps" : names[1] (picked == 3 ? ", " names[2] : "") (picked > 1 ? " and " names[picked] : "")
        printf "\nbox=foot\nclass=card:hidden gap-inner pt-4\n"
        printf "\nbutton=kill-ticked\nparent=foot\nclass=bg-accent\ntitle=Kill %d · about %s\nshortcut=cmd+return\nconfirm=Killing %s. Unsaved work is lost.\naction=kill\n%sclose=false\n", picked, size(freed), text(all), given
        printf "\nbutton=untick\nparent=foot\ntitle=Untick all\nclose=false\n"
      }
    }' "$data/processes"
}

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
