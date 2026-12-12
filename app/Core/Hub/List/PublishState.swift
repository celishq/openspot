import Foundation

public enum PublishState: Equatable, Sendable {
    case notPublished
    case changed(since: Int, next: Int)
    case published(PublishedRelease)

    public init(published: PublishedRelease?, version: Int?, isEdited: Bool) {
        guard let published else {
            self = .notPublished
            return
        }
        let local = max(version ?? published.version, published.version)
        let next = isEdited ? local + 1 : local
        self = next > published.version ? .changed(since: published.version, next: next) : .published(published)
    }

    public var title: String {
        switch self {
        case .notPublished: "Not published"
        case .changed(let since, _): "Changed since Version \(since)"
        case .published(let release):
            switch release.standing {
            case .waiting: "Version \(release.version) waiting for review"
            case .approved: "Version \(release.version) approved"
            case .rejected: "Version \(release.version) rejected"
            }
        }
    }

    public var reason: String? {
        if case .published(let release) = self { release.standing.reason } else { nil }
    }

    var standing: ReleaseStanding? {
        if case .published(let release) = self { release.standing } else { nil }
    }

    var offer: HubOffer? {
        switch self {
        case .notPublished: .publish(nil)
        case .changed(_, let next): .publish(next)
        case .published: nil
        }
    }
}
