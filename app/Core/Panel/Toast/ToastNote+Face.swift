import Foundation

extension ToastNote {
    public enum Face: Equatable, Sendable {
        case message(ToastLines, icon: Icon?)
        case view(ViewTree)
    }
}
