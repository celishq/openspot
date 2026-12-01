import Foundation

extension ToastNote {
    struct Source: Equatable, Sendable {
        var words: String?
        var detail: String?
        var icon: String?
        var id: String?
        var action: String?
        var classes: String?
        var view: String?
        var isWork = false

        func hiding(_ values: FieldValues) -> Source {
            var hidden = self
            hidden.words = values.hiding(words)
            hidden.detail = values.hiding(detail)
            hidden.view = values.hiding(view)
            return hidden
        }
    }
}
