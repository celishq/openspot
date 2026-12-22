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
