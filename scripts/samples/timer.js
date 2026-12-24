var env = {
  locale: "en-GB",
  settings: { presets: "5m, 10m, 25m" },
  timer: { list: async () => "" },
  date: { read: async (_, { stdin }) => stdin.split("\n").map((line) => `words=${line}${/^\d+m$/.test(line) ? `\nseconds=${parseInt(line) * 60}` : ""}\n`).join("\n") },
}
var openspot = {
  blocks: (text) => text.split("\n\n").filter((b) => b.trim()).map((b) => Object.fromEntries(b.split("\n").filter((l) => l.includes("=")).map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]))),
}
