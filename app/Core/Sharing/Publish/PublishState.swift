import Foundation

public enum PublishState: Equatable, Sendable {
    case notPublished
    case changed(since: Int, next: Int)
    case released(Int, ReleaseStatus)

    public enum Group: CaseIterable, Sendable {
        case changed, notPublished, waiting, approved, rejected, removed

        public var title: String {
            switch self {
            case .changed: "Changed"
            case .notPublished: "Not Published"
            case .waiting: "Waiting for Review"
            case .approved: "Published"
            case .rejected: "Rejected"
            case .removed: "Removed"
            }
        }
    }

    public func local(version: Int?, isEdited: Bool) -> PublishState {
        guard case .released(let published, _) = self else { return self }
        let local = max(version ?? published, published)
        let next = isEdited ? local + 1 : local
        return next > published ? .changed(since: published, next: next) : self
    }

    public var title: String {
        switch self {
        case .notPublished: "Not published"
        case .changed(let since, _): "Changed since Version \(since)"
        case .released(let version, .waiting): "Version \(version) waiting for review"
        case .released(let version, .approved): "Version \(version) approved"
        case .released(let version, .rejected): "Version \(version) rejected"
        case .released(let version, .removed): "Version \(version) removed from the Store"
        }
    }

    public var reason: String? {
        if case .released(_, let status) = self { status.reason } else { nil }
    }

    var group: Group {
        switch self {
        case .changed: .changed
        case .notPublished: .notPublished
        case .released(_, .waiting): .waiting
        case .released(_, .approved): .approved
        case .released(_, .rejected): .rejected
        case .released(_, .removed): .removed
        }
    }

    var offer: HubOffer? {
        switch self {
        case .notPublished: .publish(nil)
        case .changed(_, let next): .publish(next)
        case .released: nil
        }
    }
}
