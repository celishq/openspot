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

# Reads your processes into the file `processes`. A load, or the first read of an open, adds a point to the graph of each
# app. After a pause of 15 seconds or more the graphs start again, since their points would no longer be 5 seconds apart.
read_processes() {
  own_processes | placed | openspot_keep "$data/processes"
  r_age=999
  [ ! -f "$data/history" ] || r_age=$(($(/bin/date +%s) - $(/usr/bin/stat -f %m "$data/history")))
  [ "$r_age" -lt 15 ] || : > "$data/history"
  if [ "$event" = openspot.system.load ] || [ ! -s "$data/history" ]; then
    LC_ALL=C awk -F '\t' -v kept="$data/history" '
      function last(text,  n, p, i, out) {
        n = split(text, p, " ")
        for (i = (n > 60 ? n - 59 : 1); i <= n; i++) out = out (out == "" ? "" : " ") p[i]
        return out
      }
      BEGIN { while ((getline line < kept) > 0) { split(line, f, "\t"); cpus[f[1]] = f[2]; sizes[f[1]] = f[3] } }
      $1 != "" { cpu[$1] += $5; size[$1] += $6 }
      END { for (key in cpu) printf "%s\t%s\t%s\n", key, last(cpus[key] " " cpu[key]), last(sizes[key] " " size[key]) }
    ' "$data/processes" | openspot_keep "$data/history"
  fi
}

# Prints what the list sorts by: cpu or memory.
sorted_by() {
  [ "$(kept sort)" = memory ] && echo memory || echo cpu
}

# Keeps the order of the apps. An open, with $1, or a new sort sorts them, and every other read keeps each app in its place
# and adds a new one at the end.
read_order() {
  [ -z "${1-}" ] || rm -f "$data/order"
  [ -f "$data/order" ] || : > "$data/order"
  [ "$(sorted_by)" = cpu ] && o_field=5 || o_field=6
  LC_ALL=C awk -F '\t' -v field="$o_field" '$1 != "" { sum[$1] += $field } END { for (key in sum) printf "%.1f\t%s\n", sum[key], key }' "$data/processes" |
    LC_ALL=C sort -t '	' -k1,1nr -k2,2 | cut -f2- |
    awk -v kept="$data/order" '
      { live[$0] = 1; line[++n] = $0 }
      END {
        while ((getline key < kept) > 0) if (key in live) { print key; delete live[key] }
        for (i = 1; i <= n; i++) if (line[i] in live) print line[i]
      }' | openspot_keep "$data/order"
}

# Prints a row for each app, with its peek and its own Kill, and the foot that kills the ticked ones.
app_rows() {
  touch "$data/ticks" "$data/stopping" "$data/alive"
  LC_ALL=C awk -F '\t' -v order="$data/order" -v history="$data/history" -v ticks="$data/ticks" -v stopping="$data/stopping" -v alive="$data/alive" '
    function text(value) { gsub(/\\/, "\\\\", value); return value }
    function size(kb) { return kb >= 1048576 ? sprintf("%.1f GB", kb / 1048576) : sprintf("%d MB", kb / 1024) }
    function share(cpu) { return sprintf("%d%%", cpu + 0.5) }
    function since(s) { return s < 60 ? "Just started" : s < 3600 ? sprintf("Running for %d min", s / 60) : s < 86400 ? sprintf("Running for %d h", s / 3600) : sprintf("Running for %d day%s", s / 86400, s < 172800 ? "" : "s") }
    function last(path,  n, p) { n = split(path, p, "/"); return n > 1 && p[n] != "" ? p[n] : path }
    function word(value) { gsub(/\\/, "\\\\", value); gsub(/"/, "\\\"", value); return "\"" value "\"" }
    function series(id, title, shown, points, box,  p, n, i) {
      printf "\nnumber=%s\nparent=%s\nvariant=series\ntitle=%s\nkeep=60\ndisplay=%s\nclass=h-28\n", id, box, title, shown
      n = split(points, p, " ")
      for (i = 1; i <= n; i++) print "value=" p[i]
    }
    function load(file, into,  line) { while ((getline line < file) > 0) into[line] = 1 }
    BEGIN {
      while ((getline line < history) > 0) { split(line, f, "\t"); cpus[f[1]] = f[2]; sizes[f[1]] = f[3] }
      load(ticks, ticked); load(stopping, stops); load(alive, lives)
    }
    $1 != "" {
      key = $1; name[key] = $2; icon[key] = $3; folder[key] = $9
      cpu[key] += $5; kb[key] += $6; if ($7 > age[key]) age[key] = $7
      n = ++count[key]; program[key, n] = $8; part_cpu[key, n] = $5; part_kb[key, n] = $6
    }
    END {
      while ((getline key < order) > 0) {
        if (!(key in name)) continue
        row = "app-" ++rows
        detail = key in stops ? "Stopping" : key in lives ? "Still running" : last(folder[key])
        if (!(key in stops) && count[key] > 1) detail = detail (detail == "" ? "" : " · ") count[key] " processes"
        printf "\nitem=%s\nparent=apps\ntitle=%s\ndetail=%s\nicon=%s\nchecked=%s\ndata.app=%s\nclose=false\n", row, text(name[key]), text(detail), text(icon[key]), (key in ticked ? "true" : "false"), text(key)
        printf "\nnumber=%s-use\nparent=%s\nvalue=%d\ndisplay=%s · %s\n", row, row, cpu[key], share(cpu[key]), size(kb[key])
        printf "\nbutton=press\nparent=%s\ntitle=%s\n", row, (key in ticked ? "Untick" : "Tick")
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
        if (key in ticked && !(key in stops)) { picked++; freed += kb[key]; names[picked] = name[key]; given = given " app=" word(key) }
      }
      printf "\nbutton=press\ntitle=Tick\nscope=item\n"
      printf "\nbutton=kill\ntitle=Kill\nicon=xmark.octagon\nscope=item\nshortcut=cmd+backspace\nconfirm=Killing the app. Unsaved work in it is lost.\nclose=false\n"
      if (picked) {
        all = picked > 3 ? picked " apps" : names[1] (picked == 3 ? ", " names[2] : "") (picked > 1 ? " and " names[picked] : "")
        printf "\nbox=foot\nclass=card:hidden gap-inner pt-4\n"
        printf "\nbutton=kill-ticked\nparent=foot\nclass=bg-accent\ntitle=Kill %d · about %s\nshortcut=cmd+return\nconfirm=Killing %s. Unsaved work is lost.\naction=%s\nclose=false\n", picked, size(freed), text(all), text("timer add 2026-01-01T00:00:00Z kill" given)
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
  own_processes | placed > "$data/killing.$$"
  k_pids=$(keys="$k_keys" awk -F '\t' 'BEGIN { n = split(ENVIRON["keys"], k, "\n"); for (i = 1; i <= n; i++) goes[k[i]] = 1 } $1 in goes { printf "%s%s", (c++ ? " " : ""), $4 }' "$data/killing.$$")
  if [ -n "$k_pids" ]; then
    printf '%s\n' "$k_keys" | openspot_keep "$data/stopping"
    date | openspot cache set change
    kill -TERM $k_pids 2>/dev/null
    k_tries=0
    k_left=$(still_running "$k_pids")
    while [ -n "$k_left" ] && [ "$k_tries" -lt 15 ]; do
      sleep 0.2
      k_tries=$((k_tries + 1))
      k_left=$(still_running "$k_pids")
    done
    if [ -n "$k_left" ]; then
      kill -KILL $k_left 2>/dev/null
      sleep 0.3
      k_left=$(still_running "$k_left")
    fi
    left="$k_left" awk -F '\t' 'BEGIN { n = split(ENVIRON["left"], p, " "); for (i = 1; i <= n; i++) runs[p[i]] = 1 } ($4 in runs) && !seen[$1]++ { print $1 }' "$data/killing.$$" | openspot_keep "$data/alive"
  fi
  rm -f "$data/killing.$$"
  keys="$k_keys" awk 'BEGIN { n = split(ENVIRON["keys"], k, "\n"); for (i = 1; i <= n; i++) gone[k[i]] = 1 } !($0 in gone)' "$data/ticks" | openspot_keep "$data/ticks"
  : > "$data/stopping"
  read_processes
  read_order
  date | openspot cache set change
}
