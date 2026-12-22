import AppKit
import OpenspotCore
import SwiftUI

struct LookOutsideClick: View {
    let press: (_ point: CGPoint, _ room: CGRect) -> Bool
    @State private var clicks: Any?
    @State private var room = LookClickRoom()

    var body: some View {
        Color.clear
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [room] in room.rect = $0 }
            .onAppear(perform: listen)
            .onDisappear(perform: stop)
    }

    private func listen() {
        guard clicks == nil else { return }
        let press = press, room = room
        clicks = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
            guard let window = event.window, !(window is NSPanel), let content = window.contentView else { return event }
            let isTaken = press(CGPoint(x: event.locationInWindow.x, y: content.bounds.height - event.locationInWindow.y), room.rect)
            return isTaken ? nil : event
        }
    }

    private func stop() {
        if let clicks { NSEvent.removeMonitor(clicks) }
        clicks = nil
    }
}
