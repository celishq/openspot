import AppKit
import OpenspotCore
import QuickLookUI
import SwiftUI

final class SpotFilePreview: NSViewController, QLPreviewingController {
    private static let size = CGSize(width: 640, height: 760)
    private let place = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-look-\(UUID().uuidString)", isDirectory: true)

    override func loadView() {
        view = NSView(frame: NSRect(origin: .zero, size: Self.size))
        preferredContentSize = Self.size
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let place = place
        let page = await Task.detached { Result { try StorePage(reading: url, stagedIn: place) } }.value
        switch page {
        case .success(let page):
            show(SpotFilePage(page: page))
        case .failure(let error):
            show(SpotFileFault(name: url.deletingPathExtension().lastPathComponent, reason: (error as? SpotError)?.reason ?? error.localizedDescription))
        }
    }

    private func show(_ content: some View) {
        let host = NSHostingView(rootView: content)
        host.sizingOptions = []
        host.frame = view.bounds
        host.autoresizingMask = [.width, .height]
        view.subviews = [host]
    }

    deinit {
        try? FileManager.default.removeItem(at: place)
    }
}
