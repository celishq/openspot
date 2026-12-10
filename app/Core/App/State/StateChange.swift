import Foundation

public enum StateChange: Equatable, Sendable {
    case forget
    case restore(Backup)
}
