var env = {
  locale: "en-GB",
  settings: { presets: "5m, 10m, 25m" },
  timer: { list: async () => "" },
  date: { read: async () => "" },
}
var openspot = {
  blocks: (text) => text.split("\n\n").filter((b) => b.trim()).map((b) => Object.fromEntries(b.split("\n").filter((l) => l.includes("=")).map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]))),
}
