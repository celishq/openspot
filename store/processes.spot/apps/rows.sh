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
      printf "\nbox=%s-line\nparent=%s\nclass=flex-row items-center gap-inner pt-2\n", id, box
      printf "\nbox=%s-words\nparent=%s-line\nclass=flex-col\n", id, id
      printf "\ntext=%s-title\nparent=%s-words\nclass=font-detail text-secondary\nvalue=%s\n", id, id, title
      printf "\ntext=%s-now\nparent=%s-words\nclass=font-number tabular-nums\nvalue=%s\n", id, id, shown
      printf "\nnumber=%s\nparent=%s-line\nvariant=series\nkeep=60\ndisplay=\nclass=grow h-12 bg-transparent\n", id, id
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
          printf "\nnumber=%s-parts\nparent=%s-peek\nvariant=list\nclass=bg-transparent pt-2\ndisplay=\n", row, row
          for (shown = 1; shown <= 3 && shown <= count[key]; shown++) {
            best = 0
            for (i = 1; i <= count[key]; i++) if (!((key, i) in used) && (!best || part_cpu[key, i] + part_kb[key, i] / 1048576 > part_cpu[key, best] + part_kb[key, best] / 1048576)) best = i
            used[key, best] = 1
            printf "\nnumber=%s-part-%d\nparent=%s-parts\ntitle=%s\nvalue=%d\ndisplay=%s · %s\n", row, shown, row, text(program[key, best]), part_kb[key, best], share(part_cpu[key, best]), size(part_kb[key, best])
          }
        }
        if (mark[key] == "ticked") { picked++; freed += kb[key]; names[picked] = name[key]; given = given (picked > 1 ? "\\n" : "") text(key) }
      }
      printf "\nbutton=kill\nclass=card:hidden\ntitle=Kill\nicon=xmark.octagon\nscope=item\nshortcut=cmd+backspace\nconfirm=Killing the app. Unsaved work in it is lost.\nclose=false\n"
      if (picked) {
        all = picked > 3 ? picked " apps" : names[1] (picked == 3 ? ", " names[2] : "") (picked > 1 ? " and " names[picked] : "")
        printf "\nbox=foot\nclass=hidden sheet:flex gap-inner pt-4\n"
        printf "\nbutton=kill-ticked\nparent=foot\nclass=bg-accent\ntitle=Kill %d · about %s\nshortcut=cmd+return\nconfirm=Killing %s. Unsaved work is lost.\naction=kill\ndata.app=%s\nclose=false\n", picked, size(freed), text(all), given
        printf "\nbutton=untick\nparent=foot\ntitle=Untick all\nclose=false\n"
      }
    }' "$data/processes"
}
