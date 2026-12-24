import Foundation

public struct AttachmentMotion: Equatable, Sendable {
    public private(set) var end: Date?

    public func isMoving(at now: Date) -> Bool {
        end.map { now < $0 } ?? false
    }

    mutating func start(lasting length: TimeInterval, at now: Date) {
        end = length > 0 ? now.addingTimeInterval(length) : nil
    }

    mutating func land() {
        end = nil
    }
}
