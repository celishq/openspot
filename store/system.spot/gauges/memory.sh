# Prints the memory in use, as a percent, with a tone when little is left, and else the swap in use. The load gives
# it, and a read with no load measures it now.
memory() {
  used=$(value openspot.memory)
  [ -n "$used" ] || used=$((100 - $(/usr/sbin/sysctl -n kern.memorystatus_level)))
  if [ "$used" -ge 95 ]; then detail="Almost full" tone=bad
  elif [ "$used" -ge 85 ]; then detail="Little left" tone=warn
  else detail="Swap $(swap)" tone=
  fi
  printf 'number=memory\ntitle=Memory\nvalue=%s\nmax=100\nunit=%%\ndetail=%s\ncolor=%s\n' "$used" "$detail" "$tone"
}

# Prints the swap in use.
swap() {
  openspot_size "$(sysctl -n vm.swapusage | awk '{ print int($6 * 1024) }')"
}
