import Foundation

public struct UseRefusal: Error, Equatable, Sendable {
    public let spot: String
    public let title: String
    public let use: SpotUse
    public let call: String
    let words: String
    private let isAdded: Bool

    init(spot: Spot, call: SpotUseCall) {
        self.spot = spot.id
        title = spot.name
        use = call.use
        self.call = call.name
        words = call.words
        isAdded = spot.isAdded
    }

    public var lines: String {
        """
        Openspot stopped \(title), because it \(words) without `\(use.rawValue)` in the `uses` of its spot.toml.
        Add it there, or run `openspot spot allow \(spot) \(use.rawValue)`.

        """
    }

    public var toast: String {
        guard isAdded else { return "Openspot stopped \(title) from using `\(use.rawValue)`, which its spot.toml does not name." }
        return use == .open ? "\(title) wants to open links. Click to allow it." : "\(title) wants to use \(use.title). Click to allow it."
    }

    var fix: Fix? {
        isAdded ? .allow(spot, use) : nil
    }
}
