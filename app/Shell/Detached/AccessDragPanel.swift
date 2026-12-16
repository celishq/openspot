import AppKit
import OpenspotCore
import SwiftUI

final class AccessDragPanel: NSPanel {
    private(set) var access: MacAccess?
    private var following: Task<Void, Never>?
    private static let pause: Duration = .milliseconds(300)
    private static let tolerance: Duration = .milliseconds(100)

    static func make(for access: MacAccess) -> AccessDragPanel {
        let panel = AccessDragPanel(
            contentRect: NSRect(origin: .zero, size: SpotTokens.accessDragSize),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.access = access
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let app = Bundle.main.bundleURL
        let name = FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: "")
        let view = NSHostingView(rootView: AccessDragView(app: app, name: name, icon: NSWorkspace.shared.icon(forFile: app.path), place: access.title))
        view.sizingOptions = []
        panel.contentView = view
        panel.take(SurfaceEdge(toast: SpotTokens.accessDragSize).inner(by: SpotTokens.accessDragPadding))
        return panel
    }

    func follow(_ bundle: String) {
        following?.cancel()
        following = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if let window = Self.window(of: bundle) {
                    place(under: window)
                    if !isVisible { orderFrontRegardless() }
                } else if isVisible {
                    orderOut(nil)
                }
                try? await Task.sleep(for: Self.pause, tolerance: Self.tolerance)
            }
        }
    }

    func putAway() {
        following?.cancel()
        following = nil
        orderOut(nil)
    }

    private func place(under window: CGRect) {
        let area = NSScreen.screens.first { $0.frame.intersects(window) }?.visibleFrame ?? window
        let size = SpotTokens.accessDragSize
        let x = min(max(window.midX - size.width / 2, area.minX), area.maxX - size.width)
        let y = max(window.minY - size.height - SpotTokens.accessDragGap, area.minY + SpotTokens.accessDragGap)
        let origin = CGPoint(x: x.rounded(), y: y.rounded())
        if origin != frame.origin { setFrameOrigin(origin) }
    }

    private static func window(of bundle: String) -> CGRect? {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first,
              let height = NSScreen.screens.first?.frame.height,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] else { return nil }
        let rects = list.filter { ($0[kCGWindowOwnerPID] as? pid_t) == app.processIdentifier && ($0[kCGWindowLayer] as? Int) == 0 }
            .compactMap { ($0[kCGWindowBounds] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
        guard let rect = rects.max(by: { $0.width * $0.height < $1.width * $1.height }) else { return nil }
        return CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }
}
