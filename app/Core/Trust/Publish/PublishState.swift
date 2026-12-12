import Foundation

public enum PublishState: Equatable, Sendable {
    case notPublished
    case changed(since: Int, next: Int)
    case waiting(Int)
    case approved(Int)
    case rejected(Int, reason: String)

    enum Group: CaseIterable {
        case changed, notPublished, waiting, approved, rejected

        var title: String {
            switch self {
            case .changed: "Changed"
            case .notPublished: "Not Published"
            case .waiting: "Waiting for Review"
            case .approved: "Published"
            case .rejected: "Rejected"
            }
        }
    }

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

    var group: Group {
        switch self {
        case .changed: .changed
        case .notPublished: .notPublished
        case .waiting: .waiting
        case .approved: .approved
        case .rejected: .rejected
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
