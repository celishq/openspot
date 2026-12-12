import Foundation

public enum PublishState: Equatable, Sendable {
    case notPublished
    case changed(since: Int, next: Int)
    case waiting(Int)
    case approved(Int)
    case rejected(Int, reason: String)

    static let groups = ["Changed", "Not Published", "Waiting for Review", "Published", "Rejected"]

    public func local(version: Int?, isEdited: Bool) -> PublishState {
        guard let published else { return self }
        let local = max(version ?? published, published)
        let next = isEdited ? local + 1 : local
        return next > published ? .changed(since: published, next: next) : self
    }

    public var title: String {
        switch self {
        case .notPublished: "Not published"
        case .changed(let since, _): "Changed since Version \(since)"
        case .waiting(let version): "Version \(version) waiting for review"
        case .approved(let version): "Version \(version) approved"
        case .rejected(let version, _): "Version \(version) rejected"
        }
    }

    public var reason: String? {
        if case .rejected(_, let reason) = self { reason } else { nil }
    }

    var group: String {
        switch self {
        case .changed: Self.groups[0]
        case .notPublished: Self.groups[1]
        case .waiting: Self.groups[2]
        case .approved: Self.groups[3]
        case .rejected: Self.groups[4]
        }
    }

    var offer: HubOffer? {
        switch self {
        case .notPublished: .publish(nil)
        case .changed(_, let next): .publish(next)
        case .waiting, .approved, .rejected: nil
        }
    }

    private var published: Int? {
        switch self {
        case .notPublished, .changed: nil
        case .waiting(let version), .approved(let version), .rejected(let version, _): version
        }
    }
}
