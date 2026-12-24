var now = new Date(2026, 11, 24, 12)
var card = (box, due) => ({ box, due, answers: [{ at: "2026-12-20T12:00:00Z", knew: true }] })
var word = (id, front, back, cards = {}, example = "") => ({ id, deck: "Spanish", front, back, example, cards })
var words = [
  word("w1", "la cuchara", "the spoon", { front: card(1, "2026-12-24") }, "Necesito una cuchara."),
  word("w2", "el cuchillo", "the knife", { front: card(2, "2026-12-24") }),
  word("w3", "la cuenta", "the bill", { front: card(2, "2026-12-24") }),
  word("w4", "el vaso", "the glass", { front: card(3, "2026-12-28") }),
  word("w5", "el agua", "the water", { front: { box: 5, isLearned: true, answers: [] }, back: { box: 5, isLearned: true, answers: [] } }),
  word("w6", "el tenedor", "the fork"),
  word("w7", "la servilleta", "the napkin"),
]
var cards = ["w1.front", "w2.front", "w3.front", "w6.front", "w7.front"]
var openspot = {}
