@testable import OpenspotCore

@MainActor
final class FakeUpdateFeed: UpdateFeed {
    var isAutomatic = true
    var isBusy = false
    private(set) var checks = 0
    private(set) var downloads = 0
    var installs = 0
    private(set) var kept: [FoundUpdate?] = []
    var onDownload: (@MainActor () -> Void)?

    nonisolated init() {}

    func start() {}

    func check() {
        checks += 1
    }

    func download() {
        downloads += 1
        onDownload?()
    }

    func keep(_ found: FoundUpdate?) {
        kept.append(found)
    }
}
