import Foundation

extension ToastNote {
    struct Source: Equatable, Sendable {
        var words: String?
        var detail: String?
        var icon: String?
        var id: String?
        var action: String?
        var frame: String?
        var kinds = BlockKind.all
        var isWork = false
        var lasts: TimeInterval?

        func hiding(_ values: FieldValues) -> Source {
            var hidden = self
            hidden.words = values.hiding(words)
            hidden.detail = values.hiding(detail)
            hidden.frame = values.hiding(frame)
            return hidden
        }
    }
}
