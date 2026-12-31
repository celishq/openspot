const held = []

export default {
  put: ({ what }) => void held.push(what),
  clear: () => void held.splice(0),
  all: () => held.map((title, index) => ({ item: String(index), title })),
}
