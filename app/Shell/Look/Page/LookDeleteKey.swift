import AppKit
import SwiftUI

struct LookDeleteKey: View {
    let delete: () -> Void
    @State private var keys: Any?

    var body: some View {
        Color.clear
            .onAppear(perform: listen)
            .onDisappear(perform: stop)
    }

    private func listen() {
        guard keys == nil else { return }
        if let window = NSApp.keyWindow, window.firstResponder is NSText { window.makeFirstResponder(nil) }
        let delete = delete
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard [51, 117].contains(event.keyCode), !(event.window?.firstResponder is NSText) else { return event }
            delete()
            return nil
        }
    }

    private func stop() {
        if let keys { NSEvent.removeMonitor(keys) }
        keys = nil
    }
}
