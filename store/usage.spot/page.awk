# Prints the page of the spot want: its acts of each day, what it costs, how fast it answers, how it failed, its uses, the
# change since its last version, and the spots it starts and is started by. An unused spot offers Move to Trash first.
function buttons(improve, unused) {
  if (unused) printf "button=delete\ntitle=Move to Trash\nshortcut=return\nconfirm=Press again to move it to the Trash\nscope=spot\nclose=false\n\nbutton=open-spot\ntitle=Open\nscope=spot\nclose=false\n\n"
  else printf "button=open-spot\ntitle=Open\nshortcut=return\nscope=spot\nclose=false\n\n"
  if (improve) printf "button=improve\ntitle=Improve\nshortcut=cmd+return\nscope=spot\nclose=false\n\n"
  printf "button=settings\ntitle=Settings\nscope=spot\nclose=false\n"
  if (!unused) printf "\nbutton=delete\ntitle=Move to Trash\nconfirm=Press again to move it to the Trash\nscope=spot\nclose=false\n"
}

# Prints words over a line of detail, as `openspot_words` does.
function pair(id, words, detail) {
  printf "text=%s\nvalue=%s\n\ntext=%s-detail\nclass=font-detail text-secondary\nvalue=%s\n\n", id, words, id, detail
}

END {
  for (r = 1; r <= n && ids[r] != want; r++) {}
  if (r > n) { buttons(0, 0); exit }
  load(r)
  for (i = 1; i <= nkeys; i++) {
    k = keys[i]; x = v[k]
    if (k ~ /^reads\./) reads = join(reads, x " at " substr(k, 7), " · ")
    else if (k ~ /^call\./) calls = join(calls, substr(k, 6) " " x, " · ")
    else if (k ~ /^failures\./) kinds = join(kinds, x " " words[substr(k, 10)], " · ")
    else if (k ~ /^runs\.by\./) by = join(by, name(substr(k, 9)) " " times(x), " · ")
    else if (k ~ /^ran\./) ran = join(ran, name(substr(k, 5)) " " times(x), " · ")
  }
  for (i = 1; i <= ndays; i++) graph = graph "value=" (days[i] == "-" ? 0 : days[i]) "\n"
  d = v["seen"] > 0 ? v["seen"] : 1
  day = v["cpu"] / d
  printf "frame=spot:%s\nclass=gap-inner\n\n", want
  printf "number=acts\nvariant=series\nclass=grow\ntitle=Acts, last 14 days\n%s\nbox=stats\nclass=grid grid-cols-2 gap-inner\n\n", graph
  printf "number=perday\nparent=stats\nvalue=%.1f\ntitle=acts a day\n\n", (counted ? v["acts"] / counted : 0)
  printf "number=cpu\nparent=stats\nvalue=%.3f\ndisplay=%s\ntitle=CPU a day\n\n", day, seconds(day)
  printf "number=answers\nparent=stats\nvalue=%s\ndisplay=%s\ntitle=Slow answers\n\n", v["p95"] + 0, (v["p95"] == "" ? "–" : seconds(v["p95"]))
  printf "number=memory\nparent=stats\nvalue=%s\ndisplay=%s\ntitle=Peak memory\n\n", v["memory"] + 0, (v["memory"] == "" ? "–" : bytes(v["memory"]))
  if (change != "") {
    split(change, part, "\t")
    pair("change", "Failed since " part[1], part[2])
    pair("changecpu", "CPU a call since", part[3])
  }
  if (by != "") pair("by", "Started by", by)
  if (ran != "") pair("ran", "Starts", ran)
  pair("hidden", "While hidden", sprintf("%s CPU a day · %d wakeups", seconds(v["hidden.cpu"] / d), v["hidden.wakeups"] / d))
  if (v["failures"] > 0) printf "text=failures\nvalue=Failures\n\ntext=failures-detail\nclass=font-detail\nvalue=%s of %s calls · %s\ncolor=bad\n\n", v["failures"], v["runs"], kinds
  else pair("failures", "Failures", "None of " (v["runs"] + 0) " calls")
  pair("reads", "Reads", reads == "" ? "None" : reads)
  pair("uses", "Uses", calls == "" ? "None" : calls)
  buttons(improves(), state() == "unused")
}
