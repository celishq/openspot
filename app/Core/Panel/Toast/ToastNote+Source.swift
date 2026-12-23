import Foundation

extension ToastNote {
    struct Source: Equatable, Sendable {
        var notice = Notice()
        var action: String?
        var item: String?
        var kinds = BlockKind.all
        var pictures = PictureReach.anySite
        var isWork = false

        func hiding(_ values: FieldValues) -> Source {
            var hidden = self
            hidden.notice = notice.hiding(values)
            return hidden
        }
    }
}
