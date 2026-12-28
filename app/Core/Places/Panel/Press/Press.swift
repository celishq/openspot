public struct Press: Equatable, Sendable {
    public static let stays = Press(after: .stay)

    let after: AfterPress
    let wait: String?

    init(after: AfterPress, wait: String? = nil) {
        self.after = after
        self.wait = wait
    }

    init(_ part: SpotPart) {
        self.init(after: part.after, wait: part.wait)
    }

    init(_ item: SpotItem, of spot: Spot) {
        self.init(after: spot.pick == .close ? item.after : .stay, wait: item.wait)
    }

    init(_ action: CommandAction) {
        self.init(after: action.after, wait: action.wait)
    }

    init(_ action: CommandAction, on item: SpotItem?) {
        self.init(after: action.after == .close && item?.after == .done ? .done : action.after, wait: action.wait)
    }

    init(_ action: Manifest.Action) {
        self.init(after: action.after, wait: action.wait)
    }

    var closes: Bool {
        after == .close
    }

    var closesWhenDone: Bool {
        after == .done
    }
}
