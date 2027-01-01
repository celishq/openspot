# The columns of a port, for awk. What holds a port is a server, by its pids, or a container, by its id. Its kind says
# where it belongs: `project`, `docker`, `other` or `macos`.
port_columns='
  BEGIN {
    FS = OFS = "\t"
    kind = 1; key = 2; port = 3; holder = 4; name = 5; project = 6; branch = 7; app = 8; stores = 9; network = 10
    age = 11; cpu = 12; memory = 13; command = 14; folder = 15; starter = 16
  }'

# Prints the lines of stdin that match the awk condition $1, which names the columns of a port. `typed` in it is $2.
ports_where() {
  LC_ALL=C awk -v typed="${2-}" "$port_columns $1"
}

# Reads each open port into `ports`, in the order of their numbers. A port of a container shows as the container, not as the
# server of Docker that holds it.
read_ports() {
  read_containers > "$work/containers" &
  read_servers > "$work/servers"
  wait
  { /bin/cat "$work/containers"; /bin/cat "$work/servers"; } |
    ports_where '$kind == "docker" { contained[$port] = 1 } $kind == "docker" || !($port in contained)' |
    sort -t '	' -k3,3n > "$work/ports"
}

# Stops what holds the port of the key $1, if the same server or container still does. Says so when that fails, or when
# something else took the port at once.
stop_port() {
  read_ports
  found=$(ports_where '$kind != "macos" && $key == typed { print $kind, $port, $holder, $name; exit }' "$1" < "$work/ports")
  [ -n "$found" ] || return 0
  IFS='	' read -r kind port holder name <<END
$found
END
  case $kind in docker) stop=stop_container ;; *) stop=stop_server ;; esac
  if ! fault=$($stop "$holder"); then
    openspot notify "$name still holds :$port. $fault"
    return 0
  fi
  read_ports
  again=$(ports_where '$port == typed { print $name; exit }' "$port" < "$work/ports")
  [ -z "$again" ] || openspot notify "$name stopped, but $again now holds :$port. Something may start it again each time."
}
