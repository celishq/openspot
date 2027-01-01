import OpenspotCore
import SwiftUI

@MainActor
protocol ItemsHost {
    var list: ItemList { get }
    var recordingRow: RowRecording? { get }
    var tips: SpotsModel? { get }
    var tableScroll: TableScroll? { get }
    func selectedRow() -> Int
    func run(_ item: SpotItem)
    func point(at item: SpotItem?, moved: Bool)
    func dragOut(_ items: [SpotItem])
    func move(_ move: RowMove)
    func nearsEnd()
    func sort(by key: String)
    func scrolled(toTop: Bool, toEnd: Bool)
    func failure(of run: String) -> String?
    func refusals(of run: String) -> Int
}

extension ItemsHost {
    var recordingRow: RowRecording? { nil }
    var tips: SpotsModel? { nil }
    var tableScroll: TableScroll? { nil }
    func dragOut(_ items: [SpotItem]) {}
    func move(_ move: RowMove) {}
    func nearsEnd() {}
    func sort(by key: String) {}
    func scrolled(toTop: Bool, toEnd: Bool) {}
    func failure(of run: String) -> String? { nil }
    func refusals(of run: String) -> Int { 0 }
}
