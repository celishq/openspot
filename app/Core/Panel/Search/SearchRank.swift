import Foundation

struct SearchRank: Comparable {
    let list: Int
    let offset: Int
    let match: Int
    let weight: Double
    let place: Int

    init(list: Int, match: SearchQuery.Ranked, place: Int?) {
        self.list = list
        offset = match.offset
        self.match = match.rank
        weight = match.weight
        self.place = place ?? .max
    }

    private var order: (Int, Int, Int, Int, Double, Int) {
        (SearchQuery.tier(of: match), list, place, match, -weight, offset)
    }

    static func < (one: SearchRank, two: SearchRank) -> Bool {
        one.order < two.order
    }

    static func == (one: SearchRank, two: SearchRank) -> Bool {
        one.order == two.order
    }
}
