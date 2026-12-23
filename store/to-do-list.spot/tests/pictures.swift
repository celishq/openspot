import SwiftUI

/// The pictures of each look for Settings: `pictures <light wallpaper> <dark wallpaper> <folder>` draws the same list on
/// every look, on a light and on a dark Mac, and saves `<folder>/<look>.jpg` and `<folder>/<look>.dark.jpg`.
@main @MainActor
enum Pictures {
    static func main() async throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let words = CommandLine.arguments
        let size = CGSize(width: 344, height: 387)
        for (look, isDark) in Look.allCases.flatMap({ [($0, false), ($0, true)] }) {
            let wall = NSImage(contentsOfFile: words[isDark ? 2 : 1]) ?? NSImage()
            let todos = [("Call the bank", true), ("Send Olia the mock-up", true), ("Buy coffee and milk", false), ("Gym at 19:00", false)]
            let state = SheetState(sheet: Sheet(made: Date(timeIntervalSince1970: 1_798_000_000), todos: todos.map { Todo(text: $0.0, done: $0.1) } + [Todo()]), look: look)
            let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: 200, y: 200), size: size), styleMask: .borderless, backing: .buffered, defer: false)
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            window.contentView = NSHostingView(rootView: SheetView(state: state).fixedSize().environment(\.colorScheme, isDark && !look.style(dark: true).isPaper ? .dark : .light)
                .frame(width: size.width, height: size.height)
                .background(Image(nsImage: wall).resizable().scaledToFill()).clipped())
            window.isReleasedWhenClosed = false
            window.orderFrontRegardless()
            try await Task.sleep(for: .seconds(0.8))
            let shot = Process()
            shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            shot.arguments = ["-x", "-o", "-t", "jpg", "-l", String(window.windowNumber), "\(words[3])/\(look.rawValue)\(isDark ? ".dark" : "").jpg"]
            try shot.run()
            shot.waitUntilExit()
            window.close()
        }
    }
}
