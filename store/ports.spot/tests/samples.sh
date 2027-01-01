#!/bin/sh
set -eu
spot=$(cd "$(dirname "$0")/.." && pwd)
root=$(cd "$spot/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/ports-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
home=$work/home
mkdir -p "$work/bin" "$work/data" "$home" "$out"
project() {
  mkdir -p "$home/$1/.git"
  printf 'ref: refs/heads/%s\n' "$2" > "$home/$1/.git/HEAD"
}
project Developer/bakery-site spring-menu
project Developer/orders-api main
project Developer/handbook main
tool() {
  printf '#!/bin/sh\n%s\n' "$2" > "$work/bin/$1"
  chmod +x "$work/bin/$1"
}
tool lsof "case \"\$*\" in *cwd*) cat '$work/folders' ;; *) cat '$work/listens' ;; esac"
tool ps "case \"\$*\" in -xo*) cat '$work/processes' ;; *) cat '$work/commands' ;; esac"
tool docker "cat '$work/containers'"
cat > "$work/listens" <<END
p101
n127.0.0.1:3000
p102
n*:5173
p201
n127.0.0.1:8080
p301
n127.0.0.1:4321
p401
n127.0.0.1:6379
p501
n*:5000
n*:7000
p601
n*:5432
n*:8025
END
cat > "$work/processes" <<END
100 90 0.0 20480 2:10:00 /bin/zsh
90 1 0.4 204800 1-02:00:00 /System/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal
101 100 2.1 184320 2:04:00 /opt/tools/bin/node
95 90 1.0 307200 3:00:00 /opt/tools/bin/claude
102 95 0.6 92160 12:00 /opt/tools/bin/node
201 100 0.3 41984 1-01:00:00 $home/Developer/orders-api/bin/orders
301 100 0.2 128000 5:20:00 /opt/tools/bin/node
401 1 0.1 8192 6-00:00:00 /opt/tools/bin/redis-server
501 1 0.1 51200 6-00:00:00 /System/Library/CoreServices/ControlCenter.app/Contents/MacOS/ControlCenter
601 1 1.2 614400 3-00:00:00 /Applications/Docker.app/Contents/MacOS/com.docker.backend
END
cat > "$work/commands" <<END
101 node $home/Developer/bakery-site/node_modules/.bin/next dev
102 node $home/Developer/bakery-site/node_modules/.bin/vite --host
201 $home/Developer/orders-api/bin/orders serve
301 node $home/Developer/handbook/node_modules/.bin/astro dev
401 /opt/tools/bin/redis-server 127.0.0.1:6379
501 /System/Library/CoreServices/ControlCenter.app/Contents/MacOS/ControlCenter
601 /Applications/Docker.app/Contents/MacOS/com.docker.backend
END
cat > "$work/folders" <<END
p101
n$home/Developer/bakery-site
p102
n$home/Developer/bakery-site
p201
n$home/Developer/orders-api
p301
n$home/Developer/handbook
p401
n/opt/tools/var
p501
n/
p601
n/
END
printf '%s\t%s\t%s\t%s\t%s\n' \
  4f1c2a orders-db postgres:17 'Up 3 days (healthy)' '0.0.0.0:5432->5432/tcp, [::]:5432->5432/tcp' \
  9b7e30 mailpit axllent/mailpit 'Up 3 days' '127.0.0.1:8025->8025/tcp' > "$work/containers"
draw() {
  printf '%s\n' "$3" |
    HOME="$home" PATH="$work/bin:/usr/bin:/bin:/usr/sbin:/sbin" OPENSPOT_SH="$root/app/Shell/openspot.sh" OPENSPOT_DATA="$work/data" \
      sh "$spot/ports.sh" "$2" | sed "s|$home|/Users/anna|g" > "$out/$1.frame"
}
draw 1-your-servers show ""
touch "$work/data/macos"
draw 2-with-macos show ""
rm "$work/data/macos"
: > "$work/listens"
: > "$work/containers"
draw 3-no-open-ports show ""
