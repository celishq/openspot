import Observation

@MainActor
@Observable
public final class ChopDraft {
    public private(set) var chop: Chop?

    public init() {}

    public func take(_ chop: Chop) {
        if chop != self.chop { self.chop = chop }
    }

    public func end() {
        if chop != nil { chop = nil }
    }
}
