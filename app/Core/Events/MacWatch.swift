import Foundation

public struct MacWatch: Equatable, Sendable {
    public let names: Set<String>
    public let days: [String: Int]

    public init(listedBy triggers: [Manifest.Triggers]) {
        names = Set(triggers.flatMap(\.events))
        var days: [String: Int] = [:]
        for on in triggers {
            for event in on.events {
                guard let reach = SpotEvent.named(event)?.days else { continue }
                days[event] = max(days[event] ?? 0, on.days[event] ?? reach)
            }
        }
        self.days = days
    }

    public func watches(_ name: String) -> Bool {
        names.contains(name)
    }
}
