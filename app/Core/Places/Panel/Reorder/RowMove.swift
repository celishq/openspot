public struct RowMove: Equatable, Sendable {
    enum Place: Equatable, Sendable {
        case before(String)
        case after(String)
    }

    public let item: String
    let place: Place

    var neighbour: String {
        switch place {
        case .before(let run), .after(let run): run
        }
    }

    var inputs: [TextBlock.Field] {
        let side = switch place {
        case .before: "openspot.before"
        case .after: "openspot.after"
        }
        return [TextBlock.Field(key: SpotRun.itemInput, value: item), TextBlock.Field(key: side, value: neighbour)]
    }
}
