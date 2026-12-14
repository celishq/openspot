#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/analytics-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
sed 's/export default/var handlers =/' "$root/admin/analytics.spot/analytics.js" > "$work/analytics.js"
cat > "$work/rows.js" <<'EOF'
var now = new Date(Date.UTC(2026, 11, 14, 15, 0))
var written = (blocks) => blocks.map((b) => Object.entries(b).flatMap(([k, v]) => (Array.isArray(v) ? v : [v]).map((x) => `${k}=${x}`)).join("\n")).join("\n\n")
var usage = (event, base, growth, spike, source) => days(now).map((day, index) => {
  var week = [0.66, 1, 1.05, 1.08, 1.04, 0.98, 0.72][new Date(day).getUTCDay()]
  var full = Math.round(base * week * (1 + growth * index / 29) * (index === 29 ? spike : 1))
  return { event, source, day: `${day} 00:00:00`, count: String(index === 29 ? Math.round(full * 0.6) : full), recent: String(index === 29 ? full : 0) }
})
var daily = (base, growth, spike) => users(usage("", base, growth, 1).map((row, index) => ({ day: row.day, count: String(index === 28 ? Math.round(row.count * spike) : row.count) })), now)
EOF
printf '%s\n' 'print(written(dashboard([].concat(usage("site.download", 118, 0.4, 1, "website"), usage("site.download", 640, 0.3, 1, "update"), daily(1980, 0.3, 1), usage("site.update.check", 2140, 0.3, 1), usage("relay.message", 860, 0.5, 1), usage("relay.connection.opened", 310, 0.4, 1), usage("relay.connection.closed", 305, 0.4, 1)), now)))' > "$work/steady.js"
/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$work/analytics.js" "$work/rows.js" "$work/steady.js" > "$out/1-a-steady-month.frame"
printf '%s\n' 'print(written(dashboard([].concat(usage("site.download", 90, 0.1, 6.5, "website"), usage("site.download", 520, 0.1, 3.2, "update"), daily(1760, 0.1, 1.2), usage("site.update.check", 1900, 0.1, 2.4), usage("relay.message", 700, 0.1, 0.8), usage("relay.connection.opened", 260, 0.1, 1.3), usage("relay.connection.closed", 255, 0.1, 1.3)), now)))' > "$work/release.js"
/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$work/analytics.js" "$work/rows.js" "$work/release.js" > "$out/2-a-release-day.frame"
