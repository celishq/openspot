# Prints the use of all cores. The load that Openspot measures every 5 seconds gives it, and a read with no load
# measures it now.
cpu() {
  now=$(value openspot.cpu)
  [ -n "$now" ] || now=$(ps -A -o %cpu= | LC_ALL=C awk -v cores="$(/usr/sbin/sysctl -n hw.ncpu)" '{ sum += $1 } END { print int(sum / cores) }')
  printf 'number=cpu\ntitle=CPU\nmax=100\nunit=%%\nvalue=%s\n' "$now"
}
