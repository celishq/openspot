# What the awk of a row, a card and a sheet shares: the columns of a port, and its text as a value of a block.
row_words=$port_columns'
  function text(value) { gsub(/\\/, "\\\\", value); return value }
  function base(path) { sub(/.*\//, "", path); return path }
  function heading() { return $kind == "project" ? base($project) : $kind == "docker" ? "Docker" : $kind == "macos" ? "macOS" : "Other" }'

# Prints the square card, the first four ports of stdin and how many more there are.
card_rows() {
  LC_ALL=C awk "$row_words"'
    seen[$port]++ { next }
    ++count == 1 { printf "\nbox=first\nclass=hidden square:flex flex-col gap-2\n" }
    count <= 4 {
      printf "\nbox=first-%d\nparent=first\nclass=flex-row items-center gap-1.5\n", count
      printf "\ntext=first-%d-port\nparent=first-%d\nclass=font-title tabular-nums shrink-0\nvalue=:%s\n", count, count, $port
      printf "\ntext=first-%d-name\nparent=first-%d\nclass=font-detail text-secondary truncate text-fit grow\nvalue=%s\n", count, count, text($name)
    }
    END { if (count > 4) printf "\ntext=first-more\nparent=first\nclass=font-detail text-secondary\nvalue=%d more\n", count - 4 }'
}

# Prints the ports of stdin under their projects, then those of Docker, others and macOS.
by_group() {
  LC_ALL=C awk "$row_words"'{ print ($kind == "project" ? 0 : $kind == "docker" ? 1 : $kind == "other" ? 2 : 3), heading(), $0 }' |
    sort -t '	' -k1,1n -k2,2f -k8,8 -k5,5n | cut -f 3-
}

# Prints an item for each port of stdin, with its peek and its actions. In the `list` $1 they sit under their groups. In the
# `search`, each names its group.
port_rows() {
  LC_ALL=C awk -v where="$1" -v home="$HOME" "$row_words"'
    function shell(value) { gsub(/\047/, "\047\\\047\047", value); return value ~ /[^A-Za-z0-9_.\/@%+=:,-]/ ? "\047" value "\047" : value }
    function tilde(words,  at, out) {
      while (at = index(words, home "/")) { out = out substr(words, 1, at - 1) "~"; words = substr(words, at + length(home)) }
      return out words
    }
    function size(kb) { return kb >= 1048576 ? sprintf("%.1f GB", kb / 1048576) : sprintf("%d MB", kb / 1024) }
    function icon() { return $kind == "docker" ? "shippingbox" : $kind == "macos" ? "gearshape" : $stores ? "cylinder" : $app != "" ? $app : "globe" }
    function fact(title, value) {
      if (value == "") return
      printf "\nbox=%s-%s\nparent=%s-peek\nclass=flex-row gap-inner\n", $key, title, $key
      printf "\ntext=%s-%s-name\nparent=%s-%s\nclass=font-detail text-secondary w-20 shrink-0\nvalue=%s\n", $key, title, $key, title, title
      printf "\ntext=%s-%s-value\nparent=%s-%s\nclass=font-detail grow line-clamp-2\nvalue=%s\n", $key, title, $key, title, text(value)
    }
    function act(id, title, symbol) { printf "\nbutton=%s\nclass=card:hidden\ntitle=%s\nicon=%s\nscope=item\n", id, title, symbol }
    {
      address = "localhost:" $port; copies = "clipboard copy --text " address
      opens = !$stores && $kind != "macos"; group = heading() ($branch == "" ? "" : " > " $branch)
      detail = $name ($network && $kind != "macos" ? ", Network" : "")
      if (where == "list" && $kind $project != last) {
        last = $kind $project; box = "group-" ++groups
        printf "\ntext=%s-head\nparent=list\nclass=font-section\nvalue=%s\n\nbox=%s\nparent=list\n", box, text(group), box
      }
      printf "\nitem=%s\n", $key
      if (where == "list") printf "parent=%s\ntitle=:%s\ndetail=%s\nkeywords=%s\n", box, $port, text(detail), text($kind == "docker" ? $command : group)
      else printf "title=:%s%s\ndetail=%s\n", $port, ($kind == "other" ? "" : " > " text(heading())), text(detail)
      printf "icon=%s\ndata.key=%s\n", text(icon()), $key
      if ($kind == "macos") print "hides=stop"
      runs = $command != "" && ($kind == "project" || $kind == "other") ? ($folder == "" ? "" : "cd " shell($folder) " && ") $command : ""
      if (opens) { addresses = 1; print "data.address=" address } else print "hides=copy-address"
      if (runs != "") { commands = 1; print "data.command=" text(runs) } else print "hides=copy-command"
      if ($kind == "project") { folders = 1; print "data.folder=" text($folder) } else print "hides=folder"
      print "action=" (opens ? "open http://" address : copies)
      if (where == "list") printf "\nnumber=%s-use\nparent=%s\nvalue=%d\ndisplay=%s%s\n", $key, $key, $memory, $age, ($memory == "" ? "" : ", " size($memory))
      printf "\nbutton=press\nparent=%s\ntitle=%s\n", $key, (opens ? "Open" : "Copy Address")
      printf "\nbox=%s-peek\nrole=peek\nparent=%s\nclass=gap-inner\n", $key, $key
      fact($kind == "docker" ? "Image" : "Command", tilde($command))
      fact("Folder", tilde($folder))
      fact("Started by", $starter)
      fact("Running", $age)
      if ($memory != "") fact("Uses", sprintf("%d%% CPU, %s", $cpu + 0.5, size($memory)))
      fact("Reach", $network ? "Open to your network" : "Only this Mac")
    }
    END {
      if (addresses) act("copy-address", "Copy Address", "doc.on.doc")
      if (commands) act("copy-command", "Copy Command with Folder", "terminal")
      if (folders) act("folder", "Open Folder", "folder")
      if (NR) printf "\nbutton=stop\nclass=card:hidden\ntitle=Stop\nicon=xmark.octagon\nscope=item\nshortcut=cmd+backspace\nconfirm=Stopping the server.\nclose=false\n"
    }'
}
