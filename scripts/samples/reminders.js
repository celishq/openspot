var written = (blocks) => blocks.map((b) => Object.entries(b).map(([k, v]) => `${k}=${v}`).join("\n")).join("\n\n") + "\n"
var reads = {
  "in an hour": "2026-11-18T15:20:00", "later": "2026-11-18T17:20:00", "evening": "2026-11-18T19:00:00",
  "tomorrow": "2026-11-19T08:00:00", "weekend": "2026-11-21T08:00:00", "next week": "2026-11-23T08:00:00",
  "in a month": "2026-12-18T08:00:00", "2h": "2026-11-18T16:20:00", "tomorrow 9am": "2026-11-19T09:00:00",
  "monday": "2026-11-16T08:00:00",
}
var openspot = {
  call: (words, stdin) => {
    if (words[0] !== "date") return { stdout: "", stderr: "", code: 0 }
    const blocks = String(stdin || "").split("\n").filter(Boolean).map((line) => `words=${line}\n` + (reads[line] ? `item=x\ntime=true\nat=${reads[line]}\n` : ""))
    return { stdout: blocks.join("\n"), stderr: "", code: 0 }
  },
  blocks: (text) => text.split("\n\n").filter((b) => b.trim()).map((b) => Object.fromEntries(b.split("\n").filter((l) => l.includes("=")).map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]))),
}
