# Runs a docker command on the Docker at the address $1, or on the standard one when it is empty, for 3 seconds at most.
docker_at() {
  host=$1
  shift
  [ -z "$host" ] || export DOCKER_HOST="$host"
  DOCKER_CONFIG=$data perl -e 'alarm 3; exec @ARGV or exit 127' docker "$@"
}

# Prints each port of a container. The sandbox hides the config of docker, which names where it runs, so this asks the
# standard Docker, then each known one until one answers, and keeps its address for a stop.
read_containers() {
  for host in "" "unix://$HOME/.docker/run/docker.sock" "unix://$HOME/.orbstack/run/docker.sock" "unix://$HOME/.colima/default/docker.sock"; do
    (docker_at "$host" ps --format '{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}') > "$work/docker" 2>/dev/null || continue
    printf %s "$host" > "$work/docker-host"
    LC_ALL=C awk "$port_columns"'
      function up(status) {
        sub(/^Up /, "", status); sub(/ \(.*/, "", status); sub(/^About an? /, "1 ", status)
        if (status ~ /second/) return "now"
        sub(/ minutes?$/, " min", status); sub(/ hours?$/, " h", status); sub(/ days?$/, " d", status)
        sub(/ weeks?$/, " wk", status); sub(/ months?$/, " mo", status)
        return status
      }
      {
        id = $1; called = $2; image = $3; since = up($4); count = split($5, published, ", ")
        for (i = 1; i <= count; i++) {
          if (!match(published[i], /:[0-9]+(-[0-9]+)?->/)) continue
          split(substr(published[i], RSTART + 1, RLENGTH - 3), ends, "-")
          for (number = ends[1] + 0; number <= (ends[2] == "" ? ends[1] : ends[2]) + 0; number++) {
            if (!((number, id) in reach)) reach[number, id] = 0
            if (published[i] !~ /^(127\.|\[::1\])/) reach[number, id] = 1
            name_of[id] = called; image_of[id] = image; age_of[id] = since
          }
        }
      }
      END {
        for (each in reach) {
          split(each, part, SUBSEP); id = part[2]; $0 = ""
          $kind = "docker"; $key = part[1] "-" id; $port = part[1]; $holder = id; $name = name_of[id]
          $stores = image_of[id] ~ databases; $network = reach[each]; $age = age_of[id]; $command = image_of[id]; $starter = ""
          print
        }
      }' databases="$databases" "$work/docker"
    return
  done
}

# Stops the container $1, and prints why when it can't.
stop_container() {
  (docker_at "$(/bin/cat "$work/docker-host")" stop -t 2 "$1") 2>&1 > /dev/null | head -n 1 > "$work/fault"
  [ -s "$work/fault" ] || return 0
  /bin/cat "$work/fault"
  return 1
}
