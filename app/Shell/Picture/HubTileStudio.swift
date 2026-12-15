import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class HubTileStudio {
    private static let pause = Duration.milliseconds(16)

    private var spare: NSWindow?
    private var sittings: [String: (window: NSWindow, loads: StillLoads, wait: Task<Void, Never>)] = [:]

    func shoot(_ id: String, _ view: some View, size: CGSize, beside shown: NSWindow, take: @escaping (CGImage) -> Void) {
        end(id)
        let loads = StillLoads()
        let window = spare ?? makeWindow()
        spare = nil
        window.setFrame(CGRect(x: shown.frame.midX, y: shown.frame.midY, width: size.width.rounded(.up), height: size.height.rounded(.up)), display: false)
        window.appearance = shown.effectiveAppearance
        show(
            view
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .environment(\.spotMoves, false)
                .environment(\.spotDrawsGlass, false)
                .environment(\.spotLoads, loads)
                .id(UUID()),
            in: window
        )
        if let image = image(of: window) { take(image) }
        guard !loads.isSettled else { return put(away: window) }
        let wait = Task { [weak self] in
            while !loads.isSettled {
                await loads.settled()
                try? await Task.sleep(for: Self.pause)
                guard !Task.isCancelled else { return }
                window.contentView?.layoutSubtreeIfNeeded()
            }
            guard let self, !Task.isCancelled else { return }
            if let image = image(of: window) { take(image) }
            end(id)
        }
        sittings[id] = (window, loads, wait)
    }

    func end() {
        for id in Array(sittings.keys) { end(id) }
        spare = nil
    }

    private func end(_ id: String) {
        guard let sitting = sittings.removeValue(forKey: id) else { return }
        sitting.wait.cancel()
        sitting.loads.end()
        put(away: sitting.window)
    }

    private func put(away window: NSWindow) {
        show(EmptyView(), in: window)
        spare = window
    }

    private func show(_ view: some View, in window: NSWindow) {
        guard let host = window.contentView as? NSHostingView<AnyView> else { return }
        host.rootView = AnyView(view)
        host.layoutSubtreeIfNeeded()
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.isExcludedFromWindowsMenu = true
        let host = NSHostingView(rootView: AnyView(EmptyView()))
        host.sizingOptions = []
        host.safeAreaRegions = []
        window.contentView = host
        return window
    }

    private func image(of window: NSWindow) -> CGImage? {
        guard let host = window.contentView, let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap.cgImage
    }
}
