import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class HubTileStudio {
    private static let pause = Duration.milliseconds(16)
    private static let rest = Duration.milliseconds(100)

    private let isStill: () -> Bool

    private var spare: NSWindow?
    private var sittings: [String: (window: NSWindow, loads: StillLoads, wait: Task<Void, Never>)] = [:]

    init(isStill: @escaping () -> Bool) {
        self.isStill = isStill
    }

    func isShooting(_ id: String) -> Bool {
        sittings[id] != nil
    }

    func shoot(_ id: String, _ view: some View, size: CGSize, beside shown: NSWindow, waits: Bool, take: @escaping (_ image: CGImage, _ isWhole: Bool) -> Void) -> Bool {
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
        let first = waits && !loads.isSettled ? nil : image(of: window)
        if let first { take(first, loads.isSettled) }
        guard !loads.isSettled else {
            put(away: window)
            return first != nil
        }
        let wait = Task { [weak self, isStill] in
            while !loads.isSettled || !isStill() {
                await loads.settled()
                try? await Task.sleep(for: isStill() ? Self.pause : Self.rest)
                guard !Task.isCancelled else { return }
                if isStill() { window.contentView?.layoutSubtreeIfNeeded() }
            }
            guard let self, !Task.isCancelled else { return }
            let last = image(of: window)
            end(id)
            if let last { take(last, true) }
        }
        sittings[id] = (window, loads, wait)
        return true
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
        return LayerPicture(size: host.bounds.size, in: window).image { bitmap.draw(in: host.bounds, from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil) }
    }
}
